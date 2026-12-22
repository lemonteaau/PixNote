import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/me/login_page.dart';
import 'package:pixnote/me/me_page.dart';
import 'package:pixnote/me/settings_page.dart';
import 'package:pixnote/state/history.dart';
import 'package:pixnote/state/settings.dart';

Widget _app(Widget home) =>
    MaterialApp(theme: buildTheme(Brightness.light), home: home);

Novel _novel(int id) => Novel(
  id: id,
  title: '小说 $id',
  author: const Author(id: 8, name: '写手'),
  createDate: DateTime.utc(2024, 1, 2),
  textLength: 1200,
);

void main() {
  group('parseLoginCode', () {
    test('reads the code from the callback URL', () {
      expect(
        parseLoginCode('pixiv://account/login?code=abcDEF123_-xyz&via=login'),
        'abcDEF123_-xyz',
      );
      expect(parseLoginCode('  pixiv://account/login?code=QQQ  '), 'QQQ');
    });
    test('accepts a bare code, rejects other text', () {
      expect(
        parseLoginCode('aVeryLongCodeValue_123'),
        'aVeryLongCodeValue_123',
      );
      expect(parseLoginCode(''), isNull);
      expect(parseLoginCode('https://www.pixiv.net/'), isNull);
      expect(parseLoginCode('short'), isNull);
    });
  });

  testWidgets('signed out: sign-in card, history section, settings', (t) async {
    // Set directly: addNovel would start the save timer.
    History.instance.items.value = [NovelWork(_novel(1)), NovelWork(_novel(2))];
    await t.pumpWidget(_app(const MePage()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('登录 Pixiv'), findsOneWidget);
    expect(find.text('插画记录'), findsOneWidget);
    expect(find.text('小说记录'), findsOneWidget);
    expect(find.text('插画收藏'), findsNothing);
    // Illustrations come first; the novels are under their own section.
    expect(find.text('这里还没有内容'), findsOneWidget);
    await t.tap(find.text('小说记录'));
    await t.pumpAndSettle();
    expect(find.text('小说 1'), findsWidgets);

    await t.tap(find.bySemanticsLabel('设置'));
    await t.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
    final list = find.byType(Scrollable).last;

    await t.tap(find.text('深色'));
    await t.pumpAndSettle();
    expect(Settings.instance.themeMode.value, ThemeMode.dark);
    Settings.instance.themeMode.value = ThemeMode.system;

    // 外观 → 滚动时收起顶栏和底栏.
    expect(Settings.instance.hideBarsOnScroll.value, isFalse);
    await t.scrollUntilVisible(
      find.text('滚动时收起顶栏和底栏'),
      200,
      scrollable: list,
    );
    await t.tap(find.text('滚动时收起顶栏和底栏'));
    await t.pump();
    expect(Settings.instance.hideBarsOnScroll.value, isTrue);
    Settings.instance.hideBarsOnScroll.value = false;
    await t.pumpAndSettle();

    // 浏览 → 隐藏 AI 生成的作品: tapping the row flips the switch.
    await t.scrollUntilVisible(find.text('隐藏 AI 生成的作品'), 200, scrollable: list);
    expect(Settings.instance.hideAi.value, isFalse);
    await t.tap(find.text('隐藏 AI 生成的作品'));
    await t.pump();
    expect(Settings.instance.hideAi.value, isTrue);
    Settings.instance.hideAi.value = false;
    await t.pumpAndSettle();

    // 浏览 → 隐藏失效作品.
    await t.scrollUntilVisible(find.text('隐藏失效作品'), 200, scrollable: list);
    expect(Settings.instance.hideUnavailable.value, isFalse);
    await t.tap(find.text('隐藏失效作品'));
    await t.pump();
    expect(Settings.instance.hideUnavailable.value, isTrue);
    Settings.instance.hideUnavailable.value = false;
    await t.pumpAndSettle();

    // 插画卡片 → 纯图片.
    await t.scrollUntilVisible(find.text('纯图片'), 200, scrollable: list);
    await t.tap(find.text('纯图片'));
    await t.pumpAndSettle();
    expect(Settings.instance.illustCardText.value, CardText.none);
    expect(
      t
          .widget<CupertinoSlidingSegmentedControl<CardText>>(
            find.byType(CupertinoSlidingSegmentedControl<CardText>),
          )
          .groupValue,
      CardText.none,
      reason: 'the picker shows the new choice at once',
    );
    Settings.instance.illustCardText.value = CardText.all;
    await t.pumpAndSettle();

    // Rating pills: the illustration row's 仅 R-18G.
    await t.scrollUntilVisible(
      find.text('仅 R-18G').first,
      200,
      scrollable: list,
    );
    await t.tap(find.text('仅 R-18G').first);
    await t.pumpAndSettle();
    expect(Settings.instance.illustR18Badge.value, R18Badge.r18gOnly);
    expect(Settings.instance.novelR18Badge.value, R18Badge.all);
    Settings.instance.illustR18Badge.value = R18Badge.all;

    await t.scrollUntilVisible(find.text('清除浏览记录'), 200, scrollable: list);
    expect(find.text('2 条'), findsOneWidget);
    expect(find.text('缓存上限'), findsOneWidget);
    expect(find.text('1 GB'), findsOneWidget);

    await t.scrollUntilVisible(find.text('版本 0.6.0'), 200, scrollable: list);
    expect(find.text('版本 0.6.0'), findsOneWidget);
    expect(find.text('退出登录'), findsNothing);
    History.instance.items.value = const [];
    await t.pumpAndSettle();
  });

  testWidgets('drags on the header scroll the list; its button still taps', (
    t,
  ) async {
    History.instance.items.value = [
      for (var i = 0; i < 40; i++) NovelWork(_novel(i)),
    ];
    await t.pumpWidget(_app(const MePage()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('小说记录'));
    await t.pumpAndSettle();
    final card = find.text('登录 Pixiv');
    final before = t.getTopLeft(card).dy;
    final tabsBefore = t.getTopLeft(find.text('小说记录')).dy;

    await t.dragFrom(t.getCenter(card), const Offset(0, -300));
    await t.pumpAndSettle();
    final tabsAfter = t.getTopLeft(find.text('小说记录')).dy;
    // The header slid up under the bar, the tabs stuck below the bar.
    expect(t.getTopLeft(card).dy, lessThan(before - 50));
    expect(tabsAfter, lessThan(tabsBefore));
    expect(tabsAfter, greaterThanOrEqualTo(44 - 0.5));

    // Back to the top, then the 登录 button opens the login page.
    await t.dragFrom(const Offset(200, 400), const Offset(0, 800));
    await t.pumpAndSettle();
    expect(t.getTopLeft(card).dy, closeTo(before, 0.5));
    await t.tap(find.text('登录'));
    await t.pumpAndSettle();
    expect(find.text('用 Pixiv 账号登录'), findsOneWidget);
    History.instance.items.value = const [];
    await t.pumpAndSettle();
  });

  testWidgets('login page: other ways expand, buttons wait for input', (
    t,
  ) async {
    await t.pumpWidget(_app(const LoginPage()));
    expect(find.text('用 Pixiv 账号登录'), findsOneWidget);
    expect(find.text('粘贴回调链接'), findsNothing);
    await t.tap(find.text('其他方式'));
    await t.pumpAndSettle();
    expect(find.text('粘贴回调链接'), findsOneWidget);
    expect(find.text('打开登录网页'), findsOneWidget);
    expect(find.text('用 refresh token 登录'), findsOneWidget);

    // A callback without a pending login attempt is refused politely.
    await t.enterText(
      find.byType(TextField).first,
      'pixiv://account/login?code=abcdefghijklmnop',
    );
    await t.pump();
    await t.tap(find.text('继续'));
    await t.pump();
    expect(find.text('请先点「打开登录网页」并在网页里登录'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 300));
  });

  test('formatBytes', () {
    expect(formatBytes(512), '1 KB');
    expect(formatBytes(5 * 1024 * 1024), '5.0 MB');
    expect(formatBytes(300 * 1024 * 1024), '300 MB');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3.0 GB');
  });
}
