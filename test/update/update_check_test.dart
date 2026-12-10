import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/me/settings_page.dart';
import 'package:pixnote/update/update_check.dart';
import 'package:pixnote/update/update_sheet.dart';
import 'package:pixnote/widgets/toast.dart';

Map<String, Object?> _json(String tag, {bool prerelease = false}) => {
  'tag_name': tag,
  'html_url': 'https://github.com/lemonteaau/PixNote/releases/tag/$tag',
  'draft': false,
  'prerelease': prerelease,
  'published_at': '2026-12-20T03:00:00Z',
  'body':
      'PixNote 9.9.9：说明。\n\n### 新功能\n- **多语言**：英文、[日文](https://x)\n'
      '- `代码`\n\n### 下载\n| 文件 | 说明 |\n|---|---|\n',
  'assets': [
    {
      'name': 'PixNote-9.9.9-android.apk',
      'browser_download_url': 'https://dl/apk',
      'size': 1234,
      'digest': 'sha256:${'AB' * 32}',
    },
    {
      'name': 'PixNote-9.9.9-macos.zip',
      'browser_download_url': 'https://dl/zip',
    },
    {'name': 'SHA256SUMS.txt', 'browser_download_url': 'https://dl/sums'},
  ],
};

void main() {
  tearDown(UpdateChecker.instance.reset);

  test('versions compare by number, not text', () {
    expect(parseVersion('0.10.2'), [0, 10, 2]);
    expect(parseVersion('1.2.3+4'), [1, 2, 3]);
    expect(parseVersion('v1'), isNull);
    expect(isNewer('0.10.0', '0.9.0'), isTrue);
    expect(isNewer('0.3.0', '0.3.0'), isFalse);
    expect(isNewer('0.3', '0.3.0'), isFalse);
    expect(isNewer('0.3.1', '0.3'), isTrue);
    expect(isNewer('0.2.0', '0.3.0'), isFalse);
    expect(isNewer('junk', '0.1.0'), isFalse);
  });

  test('reads a release and picks the file for each platform', () {
    final r = Release.fromJson(_json('v9.9.9'))!;
    expect(r.version, '9.9.9');
    expect(r.publishedAt!.isUtc, isFalse);
    expect(r.downloadFor(TargetPlatform.android), 'https://dl/apk');
    final apk = r.assetFor(TargetPlatform.android)!;
    expect(apk.size, 1234);
    expect(apk.sha256, 'ab' * 32);
    expect(r.assetFor(TargetPlatform.macOS)!.sha256, isNull);
    expect(r.downloadFor(TargetPlatform.macOS), 'https://dl/zip');
    expect(r.downloadFor(TargetPlatform.iOS), isNull);
    expect(r.downloadFor(TargetPlatform.windows), isNull);
    expect(Release.fromJson(_json('v9.9.9', prerelease: true)), isNull);
    expect(Release.fromJson(_json('nightly')), isNull);
    expect(Release.fromJson('oops'), isNull);
  });

  test('notes stop at the download section and lose links and code', () {
    expect(releaseNoteBlocks(_json('v9.9.9')['body']! as String), const [
      NoteBlock(NoteKind.paragraph, 'PixNote 9.9.9：说明。'),
      NoteBlock(NoteKind.heading, '新功能'),
      NoteBlock(NoteKind.bullet, '**多语言**：英文、日文'),
      NoteBlock(NoteKind.bullet, '代码'),
    ]);
  });

  test('check: newer, same, unreachable', () async {
    final u = UpdateChecker.instance;
    u.fetchLatest = () async => _json('v9.9.9');
    expect((await u.check())!.version, '9.9.9');
    expect(u.status, UpdateStatus.available);

    u.fetchLatest = () async => _json('v$appVersion');
    expect(await u.check(), isNull);
    expect(u.status, UpdateStatus.upToDate);
    expect(u.available, isNull);

    u.fetchLatest = () async => throw Exception('offline');
    await expectLater(u.check(), throwsException);
    expect(u.status, UpdateStatus.failed);
  });

  testWidgets('settings: 检查更新 opens the sheet with the notes', (t) async {
    UpdateChecker.instance.fetchLatest = () async => _json('v9.9.9');
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        navigatorKey: appNavigatorKey,
        home: const SettingsPage(),
      ),
    );
    await t.pump();
    final list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    await t.scrollUntilVisible(find.text('自动检查更新'), 200, scrollable: list);
    await t.pumpAndSettle();
    expect(find.text('自动检查更新'), findsOneWidget);
    await t.tap(find.text('检查更新'));
    await t.pumpAndSettle();
    expect(find.text('PixNote 9.9.9'), findsOneWidget);
    expect(find.text('发现新版本'), findsOneWidget);
    // Widget tests run as Android: the APK downloads directly.
    expect(find.text('下载新版本'), findsOneWidget);
    expect(find.textContaining('当前 $appVersion'), findsOneWidget);
    expect(find.text('跳过这个版本'), findsOneWidget);
    expect(find.text('| 文件 | 说明 |'), findsNothing);

    await t.tap(find.text('以后再说'));
    await t.pumpAndSettle();
    expect(find.text('PixNote 9.9.9'), findsNothing);
    expect(find.text('新版本 9.9.9'), findsOneWidget);
  });
}
