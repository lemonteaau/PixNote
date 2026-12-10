import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/me/settings_page.dart' show appVersion;
import 'package:pixnote/update/apk_updater.dart';
import 'package:pixnote/update/update_check.dart';
import 'package:pixnote/update/update_sheet.dart';

const _bytes = [1, 2, 3, 4, 5, 6, 7, 8];

Release _release({String? sha, int? size}) => Release(
  version: '9.9.9',
  notes: '',
  pageUrl: 'https://github.com/lemonteaau/PixNote/releases/tag/v9.9.9',
  assets: {
    'PixNote-9.9.9-android.apk': ReleaseAsset(
      name: 'PixNote-9.9.9-android.apk',
      url: 'https://dl/apk',
      size: size ?? _bytes.length,
      sha256: sha ?? sha256.convert(_bytes).toString(),
    ),
  },
);

void main() {
  late Directory dir;
  late List<String> toasts;
  late List<String> installed;
  late int downloads;
  final u = ApkUpdater.instance;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('pixnote_update');
    toasts = [];
    installed = [];
    downloads = 0;
    u.directory = () async => dir;
    u.toast = toasts.add;
    u.install = (path) async => installed.add(path);
    u.download = (url, path, onProgress, cancel) async {
      downloads++;
      onProgress(4, _bytes.length);
      onProgress(8, _bytes.length);
      await File(path).writeAsBytes(_bytes);
    };
  });

  tearDown(() {
    u.reset();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  List<String> files() =>
      dir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort();

  test('downloads, checks the hash and opens the installer', () async {
    File('${dir.path}/PixNote-0.0.1-android.apk').writeAsStringSync('old');
    final r = _release();
    await u.start(r, r.assetFor(TargetPlatform.android)!);
    expect(u.phase, ApkPhase.ready);
    expect(u.progress, 1);
    expect(files(), ['PixNote-9.9.9-android.apk']);
    expect(installed, ['${dir.path}/PixNote-9.9.9-android.apk']);
    expect(toasts, isEmpty);

    // Tapping 安装 again reuses the file.
    await u.start(r, r.assetFor(TargetPlatform.android)!);
    expect(downloads, 1);
    expect(installed, hasLength(2));
  });

  test('a file that does not match is thrown away', () async {
    final r = _release(sha: 'ab' * 32);
    await u.start(r, r.assetFor(TargetPlatform.android)!);
    expect(u.phase, ApkPhase.failed);
    expect(files(), isEmpty);
    expect(installed, isEmpty);
    expect(toasts, hasLength(1));

    final short = _release(size: 99);
    await u.start(short, short.assetFor(TargetPlatform.android)!);
    expect(u.phase, ApkPhase.failed);
    expect(files(), isEmpty);
  });

  test('a network failure ends in a toast, not an exception', () async {
    u.download = (url, path, onProgress, cancel) async =>
        throw const SocketException('offline');
    final r = _release();
    await u.start(r, r.assetFor(TargetPlatform.android)!);
    expect(u.phase, ApkPhase.failed);
    expect(toasts, hasLength(1));
  });

  test('an intact copy from before is installed without downloading', () async {
    File('${dir.path}/PixNote-9.9.9-android.apk').writeAsBytesSync(_bytes);
    final r = _release();
    await u.start(r, r.assetFor(TargetPlatform.android)!);
    expect(downloads, 0);
    expect(u.phase, ApkPhase.ready);
    expect(installed, hasLength(1));
  });

  test('clean-up keeps only an APK newer than this build', () async {
    for (final name in [
      'PixNote-$appVersion-android.apk',
      'PixNote-0.0.1-android.apk',
      'PixNote-9.9.9-android.apk.123.part',
      'PixNote-9.9.9-android.apk',
    ]) {
      File('${dir.path}/$name').writeAsStringSync('x');
    }
    await u.cleanUp();
    expect(files(), ['PixNote-9.9.9-android.apk']);
  });

  test('versionOf reads only update file names', () {
    expect(
      ApkUpdater.versionOf('/c/update/PixNote-1.2.3-android.apk'),
      '1.2.3',
    );
    expect(
      ApkUpdater.versionOf('/c/update/PixNote-1.2.3-android.apk.1.part'),
      isNull,
    );
    expect(ApkUpdater.versionOf('/c/update/other.apk'), isNull);
  });

  testWidgets('the sheet shows the download on its button', (t) async {
    final r = _release();
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(body: UpdateSheetBody(release: r)),
      ),
    );
    expect(find.text('下载新版本'), findsOneWidget);
    expect(find.text('跳过这个版本'), findsOneWidget);

    u
      ..version = '9.9.9'
      ..phase = ApkPhase.downloading
      ..received = 42
      ..total = 100
      ..notifyListeners();
    await t.pump();
    expect(find.text('下载中 42%'), findsOneWidget);
    expect(find.text('取消下载'), findsOneWidget);
    expect(find.text('跳过这个版本'), findsNothing);

    await t.tap(find.text('取消下载'));
    await t.pump();
    expect(u.phase, ApkPhase.idle);
    expect(find.text('下载新版本'), findsOneWidget);

    u
      ..version = '9.9.9'
      ..phase = ApkPhase.failed
      ..notifyListeners();
    await t.pump();
    expect(find.text('重新下载'), findsOneWidget);
    expect(find.text('去 GitHub 下载'), findsOneWidget);

    u
      ..phase = ApkPhase.ready
      ..notifyListeners();
    await t.pump();
    expect(find.text('安装'), findsOneWidget);
    await t.pumpAndSettle();
  });
}
