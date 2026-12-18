// Gestures adapted from Pixes' test/slideshow_gestures_test.dart.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/api/source.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/player/player_controller.dart';
import 'package:pixnote/player/player_page.dart';
import 'package:pixnote/player/progress.dart';
import 'package:pixnote/state/bookmarks.dart';
import 'package:pixnote/state/session.dart';
import 'package:pixnote/state/settings.dart';

import '../search/fake_source.dart';

/// An image that never arrives: the tests look at the player, not pixels,
/// and nothing goes to the network.
class TestImage extends ImageProvider<TestImage> {
  const TestImage(this.name);
  final String name;

  @override
  Future<TestImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(TestImage key, ImageDecoderCallback decode) =>
      _Silent();

  @override
  bool operator ==(Object other) => other is TestImage && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

class _Silent extends ImageStreamCompleter {}

class ReadyLoad implements SlideLoad<ImageProvider> {
  ReadyLoad(Slide slide) : image = TestImage(slide.url);
  final ImageProvider image;
  @override
  Future<ImageProvider> get ready => Future.value(image);
  @override
  void dispose() {}
}

class PendingLoad implements SlideLoad<ImageProvider> {
  PendingLoad(this.completer);
  final Completer<ImageProvider> completer;
  @override
  Future<ImageProvider> get ready => completer.future;
  @override
  void dispose() {}
}

const _author = Author(id: 7, name: 'Artist', account: 'artist');

/// Ids differ from test to test: likes live in [Toggles] for the app's
/// whole run.
var _base = 1000;

Illust work(int id, {int pages = 1}) => Illust(
  id: id,
  title: 'Artwork $id',
  type: WorkType.illust,
  pages: [
    for (var p = 0; p < pages; p++)
      ImageUrls(thumb: '', regular: 'https://i.pximg.net/img-master/$id-$p.jpg'),
  ],
  author: _author,
  createDate: DateTime.utc(2026, 9, 22),
  pageCount: pages,
  width: 2000,
  height: 3000,
);

/// A, B (two images), C.
List<Illust> abc() {
  _base += 10;
  return [work(_base + 1), work(_base + 2, pages: 2), work(_base + 3)];
}

/// Which image the bars along the bottom mark, and how many there are.
(int, int) shownPage(WidgetTester tester) {
  final painter =
      tester
              .widget<CustomPaint>(find.byKey(const ValueKey('player-segments')))
              .painter!
          as SegmentsPainter;
  return (painter.current + 1, painter.count);
}

Future<void> settlePaging(WidgetTester tester) async {
  var settled = 0;
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    final moving = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .any((state) => state.position.isScrollingNotifier.value);
    settled = moving ? 0 : settled + 1;
    if (settled >= 4) return;
  }
  fail('The pagers did not settle');
}

/// Likes go here; [answer] holds them until the test completes it.
class LikeSource extends FakeSource {
  final likes = <(int, bool)>[];
  Completer<void>? answer;

  @override
  Future<void> setIllustBookmark(int id, bool on, {bool public = true}) {
    likes.add((id, on));
    return answer?.future ?? Future.value();
  }
}

Widget _app(Widget home) =>
    MaterialApp(theme: buildTheme(Brightness.light), home: home);

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // History saves a moment later.
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  late PixivSource before;
  late LikeSource src;

  setUp(() {
    before = Session.instance.source;
    src = LikeSource();
    Session.instance.debugSource = src;
  });
  tearDown(() {
    Session.instance.debugSource = before;
    debugPlayerLoad = null;
  });

  Future<PlayerController<ImageProvider>> showPlayer(
    WidgetTester tester, {
    bool playing = true,
    List<Illust>? works,
    SlideLoad<ImageProvider> Function(Slide)? load,
  }) async {
    final controller = PlayerController<ImageProvider>(
      illusts: works ?? abc(),
      load: load ?? ReadyLoad.new,
      fetchMore: () async => const PlayerBatch([], hasMore: false),
      hasMore: false,
      now: tester.binding.clock.now,
    )..playing = playing;
    await tester.pumpWidget(_app(PlayerPage(controller: controller)));
    await tester.pump();
    await tester.pump();
    return controller;
  }

  final surface = find.byKey(const ValueKey('player-gestures'));

  double authorOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.text('@Artist'),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      )
      .opacity;

  testWidgets('vertical swipes change works; sideways only its images', (
    tester,
  ) async {
    final c = await showPlayer(tester, playing: false);
    final ids = c.illusts.map((e) => e.id).toList();
    await tester.drag(surface, const Offset(0, -400));
    await settlePaging(tester);
    expect(c.current!.illust.id, ids[1]);
    expect(c.current!.page, 0);
    expect(shownPage(tester), (1, 2));
    await tester.drag(surface, const Offset(-500, 0));
    await settlePaging(tester);
    expect(c.current!.illust.id, ids[1]);
    expect(c.current!.page, 1);
    expect(shownPage(tester), (2, 2));
    await tester.drag(surface, const Offset(0, -400));
    await settlePaging(tester);
    expect(c.current!.illust.id, ids[2]);
    await tester.drag(surface, const Offset(0, 400));
    await settlePaging(tester);
    expect(c.current!.illust.id, ids[1]);
    expect(c.current!.page, 0);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('a swipe near the end of the time starts it again once settled', (
    tester,
  ) async {
    final c = await showPlayer(tester);
    await tester.pump(const Duration(milliseconds: 4700));
    final gesture = await tester.startGesture(const Offset(400, 300));
    // Past the deadline, short of a long press (the menu).
    await tester.pump(const Duration(milliseconds: 350));
    expect(c.currentIndex, 0);
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await settlePaging(tester);
    expect(c.currentIndex, 1);
    expect(c.remaining.inMilliseconds, greaterThan(4100));
    expect(c.playing, isTrue);
    expect(c.countdownRunning, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(c.currentIndex, 1);
    await tester.pump(const Duration(seconds: 2));
    await settlePaging(tester);
    expect(c.currentIndex, 2);
    expect(shownPage(tester), (2, 2));
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('a tap in the middle pauses and resumes; the time runs along '
      'the bottom', (tester) async {
    final c = await showPlayer(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isFalse);
    expect(find.byKey(const ValueKey('player-paused')), findsOneWidget);
    final frozen = c.remaining;
    final barFinder = find.byKey(const ValueKey('player-progress'));
    final bar = tester.widget<CustomPaint>(barFinder).painter! as ProgressPainter;
    expect(bar.progress, closeTo(0.4, 0.03));
    expect(bar.paused, isTrue);
    expect(tester.getSize(barFinder).width, 776);
    expect(tester.getCenter(barFinder).dy, greaterThan(590));
    await tester.pump(const Duration(seconds: 10));
    expect(c.remaining, frozen);
    expect(c.currentIndex, 0);
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isTrue);
    await _finish(tester);
  });

  testWidgets('a double tap likes once, never un-likes, and keeps playing', (
    tester,
  ) async {
    src.answer = Completer<void>();
    final c = await showPlayer(tester);
    final id = c.current!.illust.id;
    Future<void> doubleTap() async {
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 70));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 400));
    }

    await doubleTap();
    expect(c.playing, isTrue);
    expect(src.likes, [(id, true)]);
    // Red at once, before the server answers.
    expect(Toggles.instance.illust(id, false).value, isTrue);
    await doubleTap();
    src.answer!.complete();
    await tester.pump();
    await doubleTap();
    expect(src.likes, [(id, true)]);
    expect(Toggles.instance.illust(id, false).value, isTrue);
    expect(c.playing, isTrue);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('liking while the next work loads likes the one on screen', (
    tester,
  ) async {
    final works = abc();
    final second = Completer<ImageProvider>();
    final c = await showPlayer(
      tester,
      playing: false,
      works: works,
      load: (slide) => slide.illust.id == works[1].id
          ? PendingLoad(second)
          : ReadyLoad(slide),
    );
    await tester.drag(surface, const Offset(0, -400));
    await settlePaging(tester);
    expect(c.busy, isTrue);
    expect(c.current!.illust.id, works[0].id);
    expect(find.text('Artwork ${works[1].id}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('player-like')));
    await tester.pump();
    expect(src.likes, [(works[1].id, true)]);
    second.complete(const TestImage('second'));
    await tester.pump();
    await tester.pump();
    expect(c.current!.illust.id, works[1].id);
    await _finish(tester);
  });

  testWidgets('the controls fit a phone in landscape', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 320);
    addTearDown(tester.view.reset);
    await showPlayer(tester, playing: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final heart = tester.getRect(find.byKey(const ValueKey('player-like')));
    expect(heart.top, greaterThanOrEqualTo(0));
    expect(heart.bottom, lessThanOrEqualTo(320));
    final back = tester.getRect(find.byKey(const ValueKey('player-back')));
    expect(back.overlaps(heart), isFalse);
    await _finish(tester);
  });

  testWidgets('a long press opens the menu and holds the clock', (
    tester,
  ) async {
    final interval = Settings.instance.playerInterval;
    addTearDown(() => interval.value = Settings.defaultPlayerInterval);
    final c = await showPlayer(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.longPressAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('每张停留 · 5 秒'), findsOneWidget);
    final held = c.remaining;
    await tester.pump(const Duration(seconds: 10));
    expect(c.currentIndex, 0);
    expect(c.remaining, held);
    await tester.tap(find.text('每张停留 · 5 秒'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('3 秒'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.interval, const Duration(seconds: 3));
    await _finish(tester);
  });

  testWidgets('a tap outside the middle shows or hides the controls, never '
      'pauses', (tester) async {
    final c = await showPlayer(tester);
    expect(authorOpacity(tester), 1);
    await tester.tapAt(const Offset(100, 150));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isTrue);
    expect(authorOpacity(tester), 0);
    await tester.tapAt(const Offset(100, 150));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isTrue);
    expect(authorOpacity(tester), 1);
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isFalse);
    await _finish(tester);
  });

  testWidgets('controls fade while playing, come back on pause, then leave '
      'the artwork alone', (tester) async {
    final c = await showPlayer(tester);
    expect(authorOpacity(tester), 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(c.playing, isTrue);
    expect(authorOpacity(tester), 0);
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.playing, isFalse);
    expect(authorOpacity(tester), 1);
    await tester.pump(const Duration(seconds: 2));
    expect(authorOpacity(tester), 0);
    expect(c.playing, isFalse);
    await _finish(tester);
  });

  testWidgets('swiping while paused keeps the controls hidden', (
    tester,
  ) async {
    final c = await showPlayer(tester, playing: false);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(authorOpacity(tester), 0);
    await tester.drag(surface, const Offset(0, -400));
    await settlePaging(tester);
    expect(c.currentIndex, 1);
    expect(authorOpacity(tester), 0);
    await tester.drag(surface, const Offset(-500, 0));
    await settlePaging(tester);
    expect(c.current!.page, 1);
    expect(authorOpacity(tester), 0);
    expect(c.playing, isFalse);
    await _finish(tester);
  });

  testWidgets('paused, the bars show for a moment when the image changes', (
    tester,
  ) async {
    final c = await showPlayer(tester, playing: false);
    double barsOpacity() => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('player-segments')),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;
    await tester.drag(surface, const Offset(0, -400));
    await settlePaging(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(barsOpacity(), 0);
    await tester.drag(surface, const Offset(-500, 0));
    await settlePaging(tester);
    expect(c.current!.page, 1);
    expect(shownPage(tester), (2, 2));
    expect(barsOpacity(), 1);
    await tester.pump(const Duration(seconds: 2));
    expect(barsOpacity(), 0);
    await _finish(tester);
  });

  testWidgets('autoplay moves both pagers, A B1 B2 C', (tester) async {
    final c = await showPlayer(tester);
    final last = c.illusts.last.id;
    expect(c.currentIndex, 0);
    await tester.pump(const Duration(seconds: 5));
    await settlePaging(tester);
    expect(c.currentIndex, 1);
    expect(shownPage(tester), (1, 2));
    await tester.pump(const Duration(seconds: 5));
    await settlePaging(tester);
    expect(c.currentIndex, 2);
    expect(shownPage(tester), (2, 2));
    await tester.pump(const Duration(seconds: 5));
    await settlePaging(tester);
    expect(c.currentIndex, 3);
    expect(find.text('Artwork $last'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('keys: arrows move, space pauses', (tester) async {
    final c = await showPlayer(tester, playing: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settlePaging(tester);
    expect(c.currentIndex, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settlePaging(tester);
    expect(c.currentIndex, 2);
    expect(shownPage(tester), (2, 2));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settlePaging(tester);
    expect(c.currentIndex, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await settlePaging(tester);
    expect(c.currentIndex, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(c.playing, isTrue);
    await _finish(tester);
  });

  testWidgets('a mouse wheel moves one work per scroll', (tester) async {
    final c = await showPlayer(tester, playing: false);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(const Offset(400, 300));
    Future<void> wheel(double dy, int ms) async {
      await tester.sendEventToBinding(
        pointer.scroll(Offset(0, dy), timeStamp: Duration(milliseconds: ms)),
      );
      await settlePaging(tester);
    }

    await wheel(120, 1000);
    expect(c.currentIndex, 1);
    // The same burst of scrolling does not move on again.
    await wheel(120, 1100);
    await wheel(120, 1200);
    expect(c.currentIndex, 1);
    await wheel(120, 2000);
    expect(c.currentIndex, 3);
    await wheel(-120, 3000);
    expect(c.currentIndex, 1);
    await _finish(tester);
  });

  testWidgets('Esc closes the player', (tester) async {
    final works = abc();
    debugPlayerLoad = ReadyLoad.new;
    final feed = illustFeed((next) async => PageOf(works));
    addTearDown(feed.dispose);
    await feed.refresh();
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => openPlayer(context, feed),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayerPage), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayerPage), findsNothing);
    await _finish(tester);
  });

  testWidgets('playing the same feed again carries on where it stopped', (
    tester,
  ) async {
    final works = abc();
    debugPlayerLoad = ReadyLoad.new;
    final feed = illustFeed((next) async => PageOf(works));
    addTearDown(feed.dispose);
    await feed.refresh();

    PlayerController<ImageProvider> controller() => tester
        .state<PlayerPageState>(find.byType(PlayerPage))
        .controller;

    await tester.pumpWidget(_app(PlayerPage(feed: feed)));
    await tester.pump();
    await tester.pump();
    controller().playing = false;
    await controller().goTo(2);
    await settlePaging(tester);
    expect(controller().current!.illust.id, works[1].id);
    expect(controller().current!.page, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpWidget(_app(PlayerPage(feed: feed)));
    await tester.pump();
    await tester.pump();
    await settlePaging(tester);
    expect(controller().current!.illust.id, works[1].id);
    expect(controller().current!.page, 1);
    expect(shownPage(tester), (2, 2));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));

    // "Play from here" starts where it is asked to.
    await tester.pumpWidget(
      _app(PlayerPage(feed: feed, startId: works[2].id)),
    );
    await tester.pump();
    await tester.pump();
    expect(controller().current!.illust.id, works[2].id);
    await _finish(tester);
  });

  test('long works show a window of bars that fades toward hidden ones', () {
    List<(int, double, double)> bars(int current) => SegmentsPainter(
      count: 30,
      current: current,
      progress: 0,
      maxVisible: 9,
    ).visibleBars;
    expect(bars(0).map((b) => b.$1), List.generate(9, (i) => i));
    // Nothing hidden before the first bar, so only the end fades.
    expect(bars(0).first.$3, 1.0);
    expect(bars(0).last.$3, lessThan(0.5));
    // In the middle both ends fade, and the current bar stays centred.
    final middle = bars(15);
    expect(middle.map((b) => b.$1), List.generate(9, (i) => 11 + i));
    expect(middle.first.$3, lessThan(0.5));
    expect(middle.last.$3, lessThan(0.5));
    expect(middle[4].$2, 1.0);
    expect(bars(29).map((b) => b.$1).last, 29);
    expect(bars(29).last.$3, 1.0);
    // Short works show every bar at full size.
    expect(
      const SegmentsPainter(
        count: 4,
        current: 1,
        progress: 0.5,
      ).visibleBars.every((b) => b.$2 == 1 && b.$3 == 1),
      isTrue,
    );
  });

  test('browsing by hand lights every bar up to the image on screen', () {
    const paused = SegmentsPainter(
      count: 4,
      current: 0,
      progress: 0,
      paused: true,
    );
    expect([for (var i = 0; i < 4; i++) paused.fillOf(i)], [1, 0, 0, 0]);
    const playing = SegmentsPainter(count: 4, current: 2, progress: 0.25);
    expect([for (var i = 0; i < 4; i++) playing.fillOf(i)], [1, 1, 0.25, 0]);
  });
}
