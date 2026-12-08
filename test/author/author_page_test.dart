import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/author/author_page.dart';
import 'package:pixnote/author/seen_marker.dart';
import 'package:pixnote/feed/cards.dart';

import '../search/fake_source.dart';

Widget _app(Widget home) =>
    MaterialApp(theme: buildTheme(Brightness.light), home: home);

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('header shows the card author at once, then the profile', (
    tester,
  ) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1), testIllust(2)];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );

    expect(find.text('画师小明'), findsWidgets);
    expect(find.text('@xiaoming'), findsOneWidget);
    // Every tab until the counts are known.
    for (final t in ['插画', '漫画', '小说', '收藏']) {
      expect(find.text(t), findsOneWidget);
    }

    src.user$!.complete(
      const UserDetail(
        author: Author(id: 7, name: '画师小明', account: 'xiaoming'),
        comment: '你好<br>欢迎',
        totalFollowUsers: 12,
        totalIllusts: 2,
        totalNovels: 1,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('你好'), findsOneWidget);
    expect(find.text('插画'), findsOneWidget);
    expect(find.text('小说'), findsOneWidget);
    expect(find.text('漫画'), findsNothing);
    expect(find.text('收藏'), findsNothing);
    expect(find.byType(IllustCard), findsNWidgets(2));
    await _finish(tester);
  });

  testWidgets('profile error offers a retry', (tester) async {
    final src = FakeSource();
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );
    src.user$!.completeError(Exception('offline'));
    await tester.pump();
    expect(find.text('资料没加载出来，点这里重试'), findsOneWidget);

    src.user$ = null;
    await tester.tap(find.text('资料没加载出来，点这里重试'));
    await tester.pump();
    src.user$!.complete(const UserDetail(author: testAuthor, totalIllusts: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('资料没加载出来，点这里重试'), findsNothing);
    expect(find.text('还没有简介'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('marks the work the user came from', (tester) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1), testIllust(2), testIllust(3)];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, fromIllustId: 2, debugSource: src)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SeenMarker), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('tapping a tab switches the list', (tester) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1)];
    src.works[WorkType.manga] = [
      testIllust(10, type: WorkType.manga),
      testIllust(11, type: WorkType.manga),
    ];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );
    await tester.pump();
    expect(find.byType(IllustCard), findsOneWidget);

    await tester.tap(find.text('漫画'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(IllustCard), findsNWidgets(2));
    await _finish(tester);
  });

  testWidgets('lists scroll the header away, each tab on its own', (
    tester,
  ) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [for (var i = 1; i <= 30; i++) testIllust(i)];
    src.works[WorkType.manga] = [
      for (var i = 100; i <= 130; i++) testIllust(i, type: WorkType.manga),
    ];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );
    await tester.pump();
    final account = find.text('@xiaoming');
    final y0 = tester.getTopLeft(account).dy;

    await tester.drag(find.byType(IllustCard).first, const Offset(0, -150));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(account).dy, lessThan(y0 - 100));

    // Collapse fully, then scroll the illust list further.
    await tester.drag(find.byType(IllustCard).first, const Offset(0, -900));
    await tester.pump(const Duration(seconds: 2));
    final firstIllust = find.byKey(const ValueKey('i1'));
    expect(firstIllust, findsNothing);

    // The manga list starts at its own top.
    await tester.tap(find.text('漫画'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byKey(const ValueKey('i100')), findsOneWidget);

    // Back on illust: still scrolled.
    await tester.tap(find.text('插画'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(firstIllust, findsNothing);
    await _finish(tester);
  });

  testWidgets('a sideways swipe changes tab', (tester) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1)];
    src.works[WorkType.manga] = [testIllust(10, type: WorkType.manga)];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('i1')), findsOneWidget);

    // Rightward on the first tab is left for swipe-back: nothing moves.
    await tester.drag(find.byKey(const ValueKey('i1')), const Offset(300, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('i1')), findsOneWidget);

    await tester.fling(
      find.byKey(const ValueKey('i1')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('i10')), findsOneWidget);
    expect(find.byKey(const ValueKey('i1')), findsNothing);
    await _finish(tester);
  });

  testWidgets('scrolls the work the user came from into view', (tester) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [for (var i = 1; i <= 30; i++) testIllust(i)];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, fromIllustId: 25, debugSource: src)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('i25')), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final card = find.byKey(const ValueKey('i25'));
    expect(card, findsOneWidget);
    final r = tester.getRect(card);
    expect(r.top, greaterThanOrEqualTo(0));
    expect(r.bottom, lessThanOrEqualTo(600));
    // Seen: the chip stays hidden.
    final chip = tester.widget<AnimatedOpacity>(
      find
          .ancestor(
            of: find.text('找到它'),
            matching: find.byType(AnimatedOpacity),
          )
          .first,
    );
    expect(chip.opacity, 0);
    await _finish(tester);
  });

  testWidgets('a chip leads to the work when it is in another tab', (
    tester,
  ) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1)];
    src.works[WorkType.manga] = [
      for (var i = 100; i <= 130; i++) testIllust(i, type: WorkType.manga),
    ];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, fromIllustId: 125, debugSource: src)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('在漫画里'), findsOneWidget);

    await tester.tap(find.text('在漫画里'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final card = find.byKey(const ValueKey('i125'));
    expect(card, findsOneWidget);
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(600));
    await _finish(tester);
  });

  testWidgets('pulling down at the top stretches the header', (tester) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(1), testIllust(2)];
    await tester.pumpWidget(
      _app(AuthorPage(author: testAuthor, debugSource: src)),
    );
    await tester.pump();
    final account = find.text('@xiaoming');
    final y0 = tester.getTopLeft(account).dy;

    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('i1'))),
    );
    await g.moveBy(const Offset(0, 20));
    await g.moveBy(const Offset(0, 120));
    await tester.pump();
    expect(tester.getTopLeft(account).dy, greaterThan(y0 + 20));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(account).dy, moreOrLessEquals(y0, epsilon: 0.5));
    await _finish(tester);
  });
}
