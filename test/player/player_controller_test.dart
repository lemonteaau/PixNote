// Adapted from Pixes' test/slideshow_test.dart.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/player/feed_source.dart';
import 'package:pixnote/player/player_controller.dart';
import 'package:pixnote/state/settings.dart';

const _author = Author(id: 7, name: 'Artist', account: 'artist');

String _url(int id, int page) => 'https://i.pximg.net/img-master/$id-$page.jpg';

/// A work with [pages] images. [known] of them come with it (a web preview
/// knows only its first page); [pages] is what the work says it has.
Illust artwork(int id, {int pages = 1, int? known, bool ai = false}) => Illust(
  id: id,
  title: 'Artwork $id',
  type: WorkType.illust,
  pages: [
    for (var p = 0; p < (known ?? pages); p++)
      ImageUrls(
        thumb: 'https://i.pximg.net/thumb/$id-$p.jpg',
        regular: _url(id, p),
        original: 'https://i.pximg.net/original/$id-$p.png',
      ),
  ],
  author: _author,
  createDate: DateTime.utc(2026, 9, 22),
  pageCount: pages,
  width: 2000,
  height: 3000,
  isAi: ai,
  isComplete: known == null || known >= pages,
);

class FakeLoad implements SlideLoad<String> {
  FakeLoad(this.url, {bool complete = true, bool fail = false}) {
    if (fail || url.isEmpty) {
      completer.completeError(StateError('403 private image'));
    } else if (complete) {
      completer.complete(url);
    }
  }

  FakeLoad.of(Slide slide) : this(slide.url);

  final String url;
  final completer = Completer<String>();
  bool disposed = false;

  @override
  Future<String> get ready => completer.future;

  @override
  void dispose() {
    disposed = true;
    if (!completer.isCompleted) {
      completer.completeError(StateError('cancelled'));
    }
  }
}

Future<PlayerBatch> _none() async => const PlayerBatch([], hasMore: false);

PlayerController<String> player(
  List<Illust> illusts, {
  SlideLoad<String> Function(Slide)? load,
  Future<PlayerBatch> Function()? fetchMore,
  bool hasMore = false,
  bool waitForImageLoad = true,
  DateTime Function()? now,
}) => PlayerController<String>(
  illusts: illusts,
  load: load ?? FakeLoad.of,
  fetchMore: fetchMore ?? _none,
  hasMore: hasMore,
  waitForImageLoad: waitForImageLoad,
  now: now,
);

void main() {
  test('the large tier plays, every page of a multi-image work', () async {
    final controller = player([artwork(1, pages: 2), artwork(2)]);
    addTearDown(controller.dispose);
    await controller.next();
    expect(controller.image, _url(1, 0));
    await controller.next();
    expect(controller.current!.page, 1);
    expect(controller.image, _url(1, 1));
    await controller.next();
    expect(controller.current!.illust.id, 2);
    await controller.next();
    expect(controller.ended, isTrue);
    expect(controller.playing, isFalse);
  });

  test('three images load at once within a bounded buffer', () async {
    final loads = <FakeLoad>[];
    final controller = player(
      List.generate(10, (i) => artwork(i)),
      load: (slide) {
        final load = FakeLoad(slide.url, complete: false);
        loads.add(load);
        return load;
      },
    );
    final first = controller.next();
    expect(loads.length, 3);
    loads.first.completer.complete(loads.first.url);
    await first;
    expect(loads.length, 4); // current plus three upcoming
    final second = controller.next();
    expect(controller.image, loads.first.url); // kept while the next loads
    loads[1].completer.complete(loads[1].url);
    await second;
    expect(loads.first.disposed, isFalse); // kept for a swipe back
    expect(loads.where((e) => !e.disposed).length, lessThanOrEqualTo(6));
    expect(
      loads.where((e) => !e.disposed && !e.completer.isCompleted).length,
      lessThanOrEqualTo(3),
    );
    controller.dispose();
    expect(loads.every((e) => e.disposed), isTrue);
    await Future<void>.delayed(Duration.zero);
  });

  test('a failed image is skipped without showing it', () async {
    final controller = player(
      [artwork(1), artwork(2), artwork(3)],
      load: (slide) => FakeLoad(slide.url, fail: slide.illust.id == 2),
    );
    addTearDown(controller.dispose);
    await controller.next();
    await controller.next();
    expect(controller.current!.illust.id, 3);
    expect(controller.failedAt(1), isTrue);
  });

  test('empty pages are passed through and a work is never played twice',
      () async {
    var requests = 0;
    final controller = player(
      [artwork(1)],
      hasMore: true,
      fetchMore: () async {
        requests++;
        // The feed hands over everything it has so far each time.
        return requests == 1
            ? PlayerBatch([artwork(1)], hasMore: true)
            : PlayerBatch([artwork(1), artwork(3)], hasMore: false);
      },
    );
    addTearDown(controller.dispose);
    await controller.next();
    await controller.next();
    expect(controller.current!.illust.id, 3);
    expect(requests, 2);
    expect(controller.illusts.map((e) => e.id), [1, 3]);
  });

  test('a page that fails to load keeps the image and can be retried',
      () async {
    var fail = true;
    final controller = player(
      [artwork(1)],
      hasMore: true,
      fetchMore: () async => fail
          ? throw StateError('offline')
          : PlayerBatch([artwork(1), artwork(2)], hasMore: false),
    );
    addTearDown(controller.dispose);
    await controller.next();
    await controller.next();
    expect(controller.error, PlayerError.loadMore);
    expect(controller.current!.illust.id, 1);
    fail = false;
    await controller.next();
    expect(controller.current!.illust.id, 2);
    expect(controller.error, isNull);
  });

  test('a feed that never brings anything stops after a bounded number of '
      'requests', () async {
    var requests = 0;
    final controller = player(
      [],
      hasMore: true,
      fetchMore: () async {
        requests++;
        return const PlayerBatch([], hasMore: true);
      },
    );
    addTearDown(controller.dispose);
    await controller.next();
    expect(requests, 30);
    expect(controller.playing, isFalse);
    expect(controller.error, PlayerError.nothingPlayable);
  });

  testWidgets('the time starts once the image is ready; speed and pause work',
      (tester) async {
    final loads = <FakeLoad>[];
    final controller = player(
      List.generate(8, (i) => artwork(i)),
      load: (slide) {
        final load = FakeLoad(slide.url, complete: loads.isNotEmpty);
        loads.add(load);
        return load;
      },
    );
    unawaited(controller.next());
    await tester.pump(const Duration(seconds: 20));
    expect(controller.image, isNull);
    loads.first.completer.complete(loads.first.url);
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(controller.current!.illust.id, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.current!.illust.id, 1);
    controller.setInterval(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(controller.current!.illust.id, 2);
    controller.togglePlaying();
    await tester.pump(const Duration(seconds: 20));
    expect(controller.current!.illust.id, 2);
    controller.togglePlaying();
    await tester.pump(const Duration(seconds: 2));
    expect(controller.current!.illust.id, 3);
    controller.dispose();
  });

  testWidgets('pausing while the next image loads stops the move',
      (tester) async {
    final loads = <FakeLoad>[];
    final controller = player(
      [artwork(1), artwork(2)],
      load: (slide) {
        final load = FakeLoad(slide.url, complete: loads.isEmpty);
        loads.add(load);
        return load;
      },
    );
    unawaited(controller.next());
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(controller.busy, isTrue);
    controller.togglePlaying();
    loads[1].completer.complete(loads[1].url);
    await tester.pump();
    expect(controller.current!.illust.id, 1);
    controller.togglePlaying();
    await tester.pump(const Duration(seconds: 5));
    expect(controller.current!.illust.id, 2);
    controller.dispose();
  });

  testWidgets('inactive, the clock waits; disposed, it stops for good',
      (tester) async {
    final controller = player([artwork(1), artwork(2), artwork(3)]);
    unawaited(controller.next());
    await tester.pump();
    controller.setActive(false);
    await tester.pump(const Duration(minutes: 1));
    expect(controller.current!.illust.id, 1);
    controller.setActive(true);
    await tester.pump(const Duration(seconds: 5));
    expect(controller.current!.illust.id, 2);
    controller.dispose();
    await tester.pump(const Duration(minutes: 1));
    expect(controller.current!.illust.id, 2);
  });

  test('disposing during the first load ignores it finishing late', () async {
    final controller = player(
      [artwork(1)],
      load: (slide) => FakeLoad(slide.url, complete: false),
    );
    final pending = controller.next();
    controller.dispose();
    await pending;
    expect(controller.image, isNull);
  });

  test('autoplay goes A, B1, B2, C; vertical moves go by work', () async {
    final controller = player([artwork(1), artwork(2, pages: 2), artwork(3)]);
    addTearDown(controller.dispose);
    final sequence = <String>[];
    for (var i = 0; i < 4; i++) {
      await controller.next();
      sequence.add(
        '${controller.current!.illust.id}:${controller.current!.page}',
      );
    }
    expect(sequence, ['1:0', '2:0', '2:1', '3:0']);
    await controller.previousWork();
    expect(controller.current!.illust.id, 2);
    expect(controller.current!.page, 0);
    await controller.goTo(controller.pagesOf(1)[1]);
    expect(controller.current!.page, 1);
    await controller.nextWork();
    expect(controller.current!.illust.id, 3);
  });

  test('autoplay either waits for an image still loading or skips it',
      () async {
    final loads = <FakeLoad>[];
    final waiting = player(
      [artwork(1), artwork(2), artwork(3)],
      load: (slide) {
        final load = FakeLoad(slide.url, complete: slide.illust.id != 2);
        loads.add(load);
        return load;
      },
    );
    await waiting.next();
    final pending = waiting.next(automatic: true);
    expect(waiting.current!.illust.id, 1);
    expect(waiting.busy, isTrue);
    expect(waiting.targetIndex, 1);
    final second = loads.firstWhere((load) => load.url == _url(2, 0));
    second.completer.complete(second.url);
    await pending;
    expect(waiting.current!.illust.id, 2);
    waiting.dispose();

    final skipping = player(
      [artwork(1), artwork(2), artwork(3)],
      load: (slide) => FakeLoad(slide.url, complete: slide.illust.id != 2),
      waitForImageLoad: false,
    );
    await skipping.next();
    await skipping.next(automatic: true);
    expect(skipping.current!.illust.id, 3);
    expect(skipping.current!.page, 0);
    skipping.dispose();
  });

  testWidgets('a swipe holds the clock until it settles, then the full time '
      'starts again', (tester) async {
    final controller = player(
      [artwork(1), artwork(2, pages: 2), artwork(3)],
      now: tester.binding.clock.now,
    );
    unawaited(controller.next());
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(controller.progress, closeTo(0.8, 0.01));
    controller.setInteracting(true);
    await tester.pump(const Duration(seconds: 10));
    expect(controller.current!.illust.id, 1);
    unawaited(controller.goTo(1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(controller.currentIndex, 1);
    controller.setInteracting(false, resetCountdown: true);
    expect(controller.progress, 0);
    await tester.pump(const Duration(seconds: 4));
    expect(controller.currentIndex, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.currentIndex, 2);
    controller.dispose();
  });

  testWidgets('pause freezes the time left and resuming uses it',
      (tester) async {
    final controller = player(
      [artwork(1), artwork(2)],
      now: tester.binding.clock.now,
    );
    unawaited(controller.next());
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    controller.togglePlaying();
    expect(controller.remaining, const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 30));
    expect(controller.progress, closeTo(0.4, 0.01));
    controller.togglePlaying();
    await tester.pump(const Duration(seconds: 2));
    expect(controller.currentIndex, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.currentIndex, 1);
    controller.dispose();
  });

  testWidgets('a manual move wins over an automatic one still loading',
      (tester) async {
    final loads = <String, FakeLoad>{};
    final controller = player(
      List.generate(6, (i) => artwork(i)),
      load: (slide) => loads[slide.url] = FakeLoad(
        slide.url,
        complete: slide.illust.id != 1,
      ),
      now: tester.binding.clock.now,
    );
    unawaited(controller.next());
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(controller.busy, isTrue);
    controller.setInteracting(true);
    unawaited(controller.goTo(3));
    await tester.pump();
    expect(controller.currentIndex, 3);
    final stale = loads[_url(1, 0)]!;
    if (!stale.completer.isCompleted) stale.completer.complete(stale.url);
    controller.setInteracting(false, resetCountdown: true);
    await tester.pump();
    expect(controller.currentIndex, 3);
    expect(controller.remaining, const Duration(seconds: 5));
    controller.dispose();
  });

  test('rapid manual moves keep only the last image asked for', () async {
    final loads = <String, FakeLoad>{};
    final controller = player(
      List.generate(8, (i) => artwork(i)),
      load: (slide) =>
          loads[slide.url] = FakeLoad(slide.url, complete: false),
    );
    final first = controller.goTo(0);
    final second = controller.goTo(6);
    final last = controller.goTo(3);
    final selected = loads[_url(3, 0)]!;
    selected.completer.complete(selected.url);
    await last;
    expect(controller.currentIndex, 3);
    expect(
      loads.values.where((load) => !load.disposed).length,
      lessThanOrEqualTo(6),
    );
    controller.dispose();
    await Future.wait([first, second]);
  });

  // PixNote additions.

  test('a work that came with only its first page gets all its slides; the '
      'rest play once it is filled in', () async {
    late PlayerController<String> controller;
    controller = player(
      [artwork(1, pages: 3, known: 1), artwork(2)],
      load: (slide) {
        if (slide.urls == null) {
          // What the page does: fetch the whole work, then load.
          controller.replaceIllust(artwork(slide.illust.id, pages: 3));
          return FakeLoad(
            controller.slideAt(controller.pagesOf(0)[slide.page]).url,
          );
        }
        return FakeLoad.of(slide);
      },
    );
    addTearDown(controller.dispose);
    expect(controller.slideCount, 4);
    expect(controller.pagesOf(0), [0, 1, 2]);
    for (var i = 0; i < 3; i++) {
      await controller.next();
    }
    expect(controller.current!.page, 2);
    expect(controller.image, _url(1, 2));
    expect(controller.slideAt(0).illust.pages.length, 3);
  });

  test('firstSlideOf finds a work by id', () {
    final controller = player([artwork(1, pages: 2), artwork(5), artwork(9)]);
    addTearDown(controller.dispose);
    expect(controller.firstSlideOf(5), 2);
    expect(controller.firstSlideOf(9), 3);
    expect(controller.firstSlideOf(4), isNull);
  });

  test('the interval stays within 1 to 60 seconds', () {
    expect(Settings.parsePlayerInterval(null), Settings.defaultPlayerInterval);
    expect(Settings.parsePlayerInterval(0), Settings.defaultPlayerInterval);
    expect(Settings.parsePlayerInterval(61), Settings.defaultPlayerInterval);
    expect(Settings.parsePlayerInterval(8), 8);
    final controller = player([artwork(1)]);
    addTearDown(controller.dispose);
    controller.setInterval(const Duration(seconds: 90));
    expect(controller.interval, const Duration(seconds: 5));
    controller.setInterval(const Duration(seconds: 3));
    expect(controller.interval, const Duration(seconds: 3));
  });

  group('feedPager', () {
    test('loads the feed page by page and hands over its illustrations',
        () async {
      final requested = <String?>[];
      final feed = illustFeed((next) async {
        requested.add(next);
        return next == null
            ? PageOf([artwork(1), artwork(2)], 'p2')
            : PageOf([artwork(3)]);
      });
      addTearDown(feed.dispose);
      expect(canPlay(feed), isTrue); // not loaded yet: may have some
      final fetch = feedPager(feed);
      final first = await fetch();
      expect(first.illusts.map((e) => e.id), [1, 2]);
      expect(first.hasMore, isTrue);
      final second = await fetch();
      expect(second.illusts.map((e) => e.id), [1, 2, 3]);
      expect(second.hasMore, isFalse);
      expect(requested, [null, 'p2']);
      expect(feed.items.length, 3); // the list behind grew too
    });

    test('a failing page throws, and the next call retries it', () async {
      var fail = true;
      final feed = illustFeed((next) async {
        if (next != null && fail) throw StateError('offline');
        return next == null ? PageOf([artwork(1)], 'p2') : PageOf([artwork(2)]);
      });
      addTearDown(feed.dispose);
      final fetch = feedPager(feed);
      await fetch();
      await expectLater(fetch(), throwsStateError);
      fail = false;
      final page = await fetch();
      expect(page.illusts.map((e) => e.id), [1, 2]);
    });

    test('novels and works the feed hides are not played', () async {
      final feed = Feed<Work>(
        (next) async => PageOf<Work>([
          IllustWork(artwork(1)),
          NovelWork(
            Novel(
              id: 2,
              title: 'n',
              author: _author,
              createDate: DateTime.utc(2026),
            ),
          ),
          IllustWork(artwork(3, ai: true)),
          IllustWork(artwork(4)),
        ]),
        // As the AI setting hides them.
        hides: (w) => w is IllustWork && w.illust.isAi,
      );
      addTearDown(feed.dispose);
      final page = await feedPager(feed)();
      expect(page.illusts.map((e) => e.id), [1, 4]);
      expect(illustsOf(feed).map((e) => e.id), [1, 4]);
    });

    test('a disposed feed ends playback instead of throwing', () async {
      final feed = illustFeed((next) async => PageOf([artwork(1)], 'p2'));
      final fetch = feedPager(feed);
      await fetch();
      feed.dispose();
      final page = await fetch();
      expect(page.hasMore, isFalse);
    });
  });

  test('where playback stopped is remembered per feed', () {
    final a = illustFeed((next) async => const PageOf([]));
    final b = illustFeed((next) async => const PageOf([]));
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    saveResume(a, const PlayerResume(3, 1));
    expect(resumeOf(a)?.illustId, 3);
    expect(resumeOf(a)?.page, 1);
    expect(resumeOf(b), isNull);
    saveResume(a, null);
    expect(resumeOf(a), isNull);
  });
}
