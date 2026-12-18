import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/author/author_page.dart';
import 'package:pixnote/feed/cards.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/feed/waterfall.dart';
import 'package:pixnote/home/home_page.dart';
import 'package:pixnote/player/play_button.dart';
import 'package:pixnote/player/player_page.dart';

import '../search/fake_source.dart';
import 'player_page_test.dart' show ReadyLoad;

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Scaffold(body: home),
);

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // History saves a moment later.
  await tester.pump(const Duration(seconds: 3));
}

Novel _novel(int id) => Novel(
  id: id,
  title: '小说 $id',
  author: testAuthor,
  createDate: DateTime.utc(2025),
);

PlayerPageState _player(WidgetTester tester) =>
    tester.state<PlayerPageState>(find.byType(PlayerPage));

double _buttonOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find
          .ancestor(
            of: find.byKey(PlayFeedButton.buttonKey),
            matching: find.byType(AnimatedOpacity),
          )
          .first,
    )
    .opacity;

void main() {
  setUp(() => debugPlayerLoad = ReadyLoad.new);
  tearDown(() => debugPlayerLoad = null);

  testWidgets('a card\'s menu plays the list from that work', (tester) async {
    final feed = illustFeed(
      (next) async => PageOf([testIllust(501), testIllust(502), testIllust(503)]),
    );
    addTearDown(feed.dispose);
    await tester.pumpWidget(_app(Waterfall(feed: feed, heroPrefix: 't')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(IllustCard), findsNWidgets(3));

    await tester.longPress(find.byType(IllustCard).at(1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('从这里播放'), findsOneWidget);
    await tester.tap(find.text('从这里播放'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PlayerPage), findsOneWidget);
    expect(_player(tester).controller.current!.illust.id, 502);
    await _finish(tester);
  });

  testWidgets('▶ plays the list, and fades out when it has nothing to play', (
    tester,
  ) async {
    final page = Completer<PageOf<Work>>();
    final novels = Feed<Work>((next) => page.future);
    addTearDown(novels.dispose);
    unawaited(novels.refresh());
    await tester.pumpWidget(_app(Center(child: PlayFeedButton(feed: novels))));
    // Not loaded yet: it may well have illustrations.
    expect(_buttonOpacity(tester), 1);
    page.complete(PageOf([NovelWork(_novel(1))]));
    await tester.pump();
    expect(_buttonOpacity(tester), 0);

    final illusts = illustFeed(
      (next) async => PageOf([testIllust(601), testIllust(602)]),
    );
    addTearDown(illusts.dispose);
    await illusts.refresh();
    await tester.pumpWidget(_app(Center(child: PlayFeedButton(feed: illusts))));
    expect(_buttonOpacity(tester), 1);
    await tester.tap(find.byKey(PlayFeedButton.buttonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayerPage), findsOneWidget);
    expect(_player(tester).controller.current!.illust.id, 601);
    await _finish(tester);
  });

  testWidgets('home: ▶ on the illustration channels, not on novels', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const HomePage(initialPage: 0)));
    await tester.pump();
    expect(find.byKey(PlayFeedButton.buttonKey), findsOneWidget);
    await _finish(tester);

    await tester.pumpWidget(
      _app(HomePage(initialPage: HomeChannel.novelRecommend.index)),
    );
    await tester.pump();
    expect(find.byKey(PlayFeedButton.buttonKey), findsNothing);
    await _finish(tester);
  });

  testWidgets('author page: ▶ in the top bar plays the tab on screen', (
    tester,
  ) async {
    final src = FakeSource();
    src.works[WorkType.illust] = [testIllust(701), testIllust(702)];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: AuthorPage(author: testAuthor, debugSource: src),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(PlayFeedButton.buttonKey), findsOneWidget);
    await tester.tap(find.byKey(PlayFeedButton.buttonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayerPage), findsOneWidget);
    expect(_player(tester).controller.current!.illust.id, 701);
    await _finish(tester);
  });
}
