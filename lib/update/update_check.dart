import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../me/settings_page.dart' show appVersion;
import '../state/settings.dart';
import '../widgets/toast.dart';
import 'update_sheet.dart';

/// A published PixNote release on GitHub.
class Release {
  const Release({
    required this.version,
    required this.notes,
    required this.pageUrl,
    required this.assets,
    this.publishedAt,
  });

  /// `0.3.0`, from the tag `v0.3.0`.
  final String version;

  /// The release body (Markdown).
  final String notes;

  /// The release's page on GitHub.
  final String pageUrl;

  /// File name → the file.
  final Map<String, ReleaseAsset> assets;
  final DateTime? publishedAt;

  /// Parses GitHub's `releases/latest` JSON; null when it is not a release
  /// this app can compare against.
  static Release? fromJson(Object? json) {
    if (json is! Map) return null;
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = json['tag_name'];
    final page = json['html_url'];
    if (tag is! String || page is! String) return null;
    final version = tag.startsWith('v') ? tag.substring(1) : tag;
    if (parseVersion(version) == null) return null;
    final assets = <String, ReleaseAsset>{};
    final list = json['assets'];
    if (list is List) {
      for (final a in list) {
        final asset = ReleaseAsset.fromJson(a);
        if (asset != null) assets[asset.name] = asset;
      }
    }
    final body = json['body'];
    final published = json['published_at'];
    return Release(
      version: version,
      notes: body is String ? body : '',
      pageUrl: page,
      assets: assets,
      publishedAt: published is String
          ? DateTime.tryParse(published)?.toLocal()
          : null,
    );
  }

  /// The file to download on [platform]: the APK on Android, the zip on
  /// macOS. Null elsewhere (iOS needs signing, so it goes to the page).
  ReleaseAsset? assetFor(TargetPlatform platform) {
    final suffix = switch (platform) {
      TargetPlatform.android => '-android.apk',
      TargetPlatform.macOS => '-macos.zip',
      _ => null,
    };
    if (suffix == null) return null;
    for (final a in assets.values) {
      if (a.name.endsWith(suffix)) return a;
    }
    return null;
  }

  /// [assetFor]'s download URL.
  String? downloadFor(TargetPlatform platform) => assetFor(platform)?.url;
}

/// One file attached to a release.
@immutable
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.url,
    this.size,
    this.sha256,
  });

  final String name;
  final String url;

  /// In bytes, when GitHub says.
  final int? size;

  /// Lower-case hex, from GitHub's `digest` (`sha256:…`), when it gives one.
  final String? sha256;

  static ReleaseAsset? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'], url = json['browser_download_url'];
    if (name is! String || url is! String) return null;
    final size = json['size'], digest = json['digest'];
    String? sha;
    if (digest is String && digest.startsWith('sha256:')) {
      final hex = digest.substring(7).toLowerCase();
      if (RegExp(r'^[0-9a-f]{64}$').hasMatch(hex)) sha = hex;
    }
    return ReleaseAsset(
      name: name,
      url: url,
      size: size is int && size > 0 ? size : null,
      sha256: sha,
    );
  }
}

/// `0.3.0` → [0, 3, 0]; anything after `-` or `+` is ignored. Null when it is
/// not a dotted version.
List<int>? parseVersion(String v) {
  final core = v.trim().split(RegExp(r'[-+]')).first;
  final parts = core.split('.');
  if (parts.isEmpty || parts.length > 4) return null;
  final out = <int>[];
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || n < 0) return null;
    out.add(n);
  }
  return out;
}

/// Whether [candidate] is a later version than [current].
bool isNewer(String candidate, String current) {
  final a = parseVersion(candidate), b = parseVersion(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 4; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

enum UpdateStatus { idle, checking, upToDate, available, failed }

/// Checks GitHub Releases for a newer PixNote.
///
/// At start-up [autoCheck] looks at most once a day (Settings → 关于 →
/// 自动检查更新) and offers the update in a sheet, unless the user skipped
/// that version. Settings → 检查更新 always looks and always offers.
class UpdateChecker extends ChangeNotifier {
  UpdateChecker._();
  static final instance = UpdateChecker._();

  static const repo = 'lemonteaau/PixNote';
  static const _latestUrl =
      'https://api.github.com/repos/$repo/releases/latest';
  static const releasesPage = 'https://github.com/$repo/releases';

  static const _lastCheckKey = 'update.lastCheck';
  static const _skippedKey = 'update.skipped';
  static const _autoInterval = Duration(hours: 20);

  UpdateStatus status = UpdateStatus.idle;

  /// The newer release found by the last check, if any.
  Release? available;

  /// Replaced in tests.
  @visibleForTesting
  Future<Object?> Function() fetchLatest = _fetch;

  static Future<Object?> _fetch() async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
        },
      ),
    );
    try {
      return (await dio.get<Object?>(_latestUrl)).data;
    } finally {
      dio.close();
    }
  }

  Future<Release?>? _running;

  /// Asks GitHub for the latest release. Returns it when it is newer than
  /// this build; throws when GitHub could not be reached.
  Future<Release?> check() => _running ??= _check().whenComplete(() {
    _running = null;
  });

  Future<Release?> _check() async {
    status = UpdateStatus.checking;
    notifyListeners();
    try {
      final release = Release.fromJson(await fetchLatest());
      available = release != null && isNewer(release.version, appVersion)
          ? release
          : null;
      status = available != null
          ? UpdateStatus.available
          : UpdateStatus.upToDate;
      unawaited(_remember(_lastCheckKey, DateTime.now().toIso8601String()));
      return available;
    } catch (e) {
      status = UpdateStatus.failed;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  /// Start-up check: quiet on failure, at most once per [_autoInterval],
  /// and only offers a version the user has not skipped. The sheet waits
  /// for the home screen: it is not pushed over a page the user is in.
  Future<void> autoCheck() async {
    if (!Settings.instance.autoCheckUpdates.value) return;
    final prefs = SharedPreferencesAsync();
    try {
      final last = DateTime.tryParse(
        await prefs.getString(_lastCheckKey) ?? '',
      );
      if (last != null && DateTime.now().difference(last) < _autoInterval) {
        return;
      }
    } catch (_) {}
    final Release? release;
    try {
      release = await check();
    } catch (_) {
      return;
    }
    if (release == null) return;
    try {
      if (await prefs.getString(_skippedKey) == release.version) return;
    } catch (_) {}
    final nav = appNavigatorKey.currentState;
    if (nav == null || !nav.mounted || nav.canPop()) return;
    await showUpdateSheet(nav.context, release);
  }

  /// "跳过这个版本": the start-up check stays quiet until a later one.
  Future<void> skip(Release release) => _remember(_skippedKey, release.version);

  Future<void> _remember(String key, String value) async {
    try {
      await SharedPreferencesAsync().setString(key, value);
    } catch (_) {}
  }

  @visibleForTesting
  void reset() {
    status = UpdateStatus.idle;
    available = null;
    _running = null;
    fetchLatest = _fetch;
  }
}
