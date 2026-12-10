import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/l10n.dart';
import '../me/settings_page.dart' show appVersion;
import '../widgets/toast.dart';
import 'update_check.dart';

enum ApkPhase { idle, downloading, verifying, ready, failed }

/// Android's in-app update: downloads a release's APK into the cache,
/// checks its size and SHA-256 against what GitHub lists, and hands it to
/// the system installer.
///
/// The download keeps going when the sheet closes. Once the new version
/// runs, [cleanUp] deletes the APK, so it never sits in storage.
class ApkUpdater extends ChangeNotifier {
  ApkUpdater._();
  static final instance = ApkUpdater._();

  static const _channel = MethodChannel('pixnote/update');

  ApkPhase phase = ApkPhase.idle;

  /// The version being downloaded, checked or ready to install.
  String? version;

  int received = 0;
  int total = 0;

  /// 0–1, or null while the size is unknown.
  double? get progress =>
      total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;

  File? _file;
  CancelToken? _cancel;
  bool _installPending = false;

  /// Replaced in tests.
  @visibleForTesting
  Future<Directory> Function() directory = _directory;
  @visibleForTesting
  Future<void> Function(
    String url,
    String path,
    ProgressCallback onProgress,
    CancelToken cancel,
  )
  download = _download;
  @visibleForTesting
  Future<void> Function(String path) install = _install;
  @visibleForTesting
  void Function(String message) toast = showToast;

  static Future<Directory> _directory() async =>
      Directory('${(await getTemporaryDirectory()).path}/update');

  static Future<void> _download(
    String url,
    String path,
    ProgressCallback onProgress,
    CancelToken cancel,
  ) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    try {
      await dio.download(
        url,
        path,
        onReceiveProgress: onProgress,
        cancelToken: cancel,
        deleteOnError: true,
      );
    } finally {
      dio.close();
    }
  }

  static Future<void> _install(String path) =>
      _channel.invokeMethod<void>('installApk', {'path': path});

  /// The phase as seen by the sheet for [release].
  ApkPhase phaseFor(Release release) =>
      version == release.version ? phase : ApkPhase.idle;

  bool get busy => phase == ApkPhase.downloading || phase == ApkPhase.verifying;

  static String fileName(String version) => 'PixNote-$version-android.apk';

  /// The version an update file is for; null for anything else.
  @visibleForTesting
  static String? versionOf(String path) =>
      RegExp(r'PixNote-([^/\\]+)-android\.apk$').firstMatch(path)?.group(1);

  /// Downloads [asset] of [release] (or reuses an intact copy from before),
  /// then opens the installer. Failures end in a toast and [ApkPhase.failed].
  Future<void> start(Release release, ReleaseAsset asset) async {
    if (version == release.version) {
      if (busy) return;
      if (phase == ApkPhase.ready && _file != null && _file!.existsSync()) {
        return _openInstaller();
      }
    }
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    version = release.version;
    received = 0;
    total = asset.size ?? 0;
    phase = ApkPhase.downloading;
    _file = null;
    notifyListeners();

    var broken = false;
    try {
      final dir = await directory();
      await dir.create(recursive: true);
      final file = File('${dir.path}/${fileName(release.version)}');
      if (await file.exists() && await _intact(file, asset)) {
        await _clear(dir, keep: file);
        received = total = await file.length();
      } else {
        await _clear(dir);
        // A name of its own, so a stopped download that is still cleaning
        // up can't delete this one.
        final part = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.part',
        );
        var shown = -1;
        await download(asset.url, part.path, (r, t) {
          if (cancel.isCancelled) return;
          received = r;
          if (t > 0) total = t;
          final step = total > 0 ? (received * 100 ~/ total) : received >> 20;
          if (step != shown) {
            shown = step;
            notifyListeners();
          }
        }, cancel);
        if (cancel.isCancelled) return;
        phase = ApkPhase.verifying;
        notifyListeners();
        if (!await _intact(part, asset)) {
          broken = true;
          await _delete(part);
          throw const FileSystemException('The download does not match');
        }
        await part.rename(file.path);
      }
      if (cancel.isCancelled) return;
      _file = file;
      phase = ApkPhase.ready;
      notifyListeners();
      await _openInstaller();
    } catch (e) {
      if (cancel.isCancelled) return;
      phase = ApkPhase.failed;
      notifyListeners();
      toast(broken ? l10n.updateFileBroken : l10n.updateDownloadFailed);
    } finally {
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  /// Stops the download; the partial file is deleted.
  void cancel() {
    _cancel?.cancel();
    _cancel = null;
    phase = ApkPhase.idle;
    version = null;
    received = total = 0;
    _file = null;
    notifyListeners();
  }

  /// At start-up: deletes downloaded updates this version already replaces,
  /// and anything a stopped download left behind.
  Future<void> cleanUp() async {
    if (busy) return;
    try {
      final dir = await directory();
      if (!await dir.exists()) return;
      await for (final e in dir.list()) {
        final v = versionOf(e.path);
        if (v == null || !isNewer(v, appVersion)) {
          await _delete(e);
        }
      }
    } catch (_) {}
  }

  Future<void> _openInstaller() async {
    final file = _file;
    if (file == null || _installPending) return;
    // An activity can't be started from the background: wait until the
    // user comes back.
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) {
      _installPending = true;
      final back = Completer<void>();
      final listener = AppLifecycleListener(onResume: back.complete);
      await back.future;
      listener.dispose();
      _installPending = false;
      if (!identical(_file, file)) return;
    }
    try {
      await install(file.path);
    } catch (_) {
      toast(l10n.updateInstallFailed);
    }
  }

  /// Whether [file] is the asset GitHub lists: same size, same SHA-256.
  static Future<bool> _intact(File file, ReleaseAsset asset) async {
    final length = await file.length();
    if (length == 0) return false;
    if (asset.size != null && length != asset.size) return false;
    final expected = asset.sha256;
    if (expected == null) return true;
    final path = file.path;
    final actual = await Isolate.run(
      () async => (await sha256.bind(File(path).openRead()).first).toString(),
    );
    return actual == expected;
  }

  /// Empties the update folder, all but [keep].
  static Future<void> _clear(Directory dir, {File? keep}) async {
    await for (final e in dir.list()) {
      if (keep != null && e.path == keep.path) continue;
      await _delete(e);
    }
  }

  static Future<void> _delete(FileSystemEntity e) async {
    try {
      await e.delete(recursive: true);
    } catch (_) {}
  }

  @visibleForTesting
  void reset() {
    _cancel?.cancel();
    _cancel = null;
    phase = ApkPhase.idle;
    version = null;
    received = total = 0;
    _file = null;
    _installPending = false;
    directory = _directory;
    download = _download;
    install = _install;
    toast = showToast;
  }
}
