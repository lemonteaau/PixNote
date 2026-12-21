import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/api/source.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/state/settings.dart';

/// A feed of ints where negative numbers are "AI works": hidden while [on].
/// [pages] are served in order; the cursor is the next page's index.
({Feed<int> feed, List<String?> asked}) _feed(
  List<List<int>> pages,
  ValueNotifier<bool> on,
) {
  final asked = <String?>[];
  final feed = Feed<int>(
    (next) async {
      asked.add(next);
      final i = int.parse(next ?? '0');
      return PageOf(pages[i], i + 1 < pages.length ? '${i + 1}' : null);
    },
    idOf: (i) => i,
    hides: (i) => on.value && i < 0,
    hidesChanged: on,
  );
  return (feed: feed, asked: asked);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'hidden works are left out and come back when the filter is off',
    () async {
      final on = ValueNotifier(true);
      final f = _feed([
        [1, -2, 3],
      ], on);
      await f.feed.refresh();
      expect(f.feed.items, [1, 3]);

      var notified = 0;
      f.feed.addListener(() => notified++);
      on.value = false;
      expect(f.feed.items, [1, -2, 3]);
      on.value = true;
      expect(f.feed.items, [1, 3]);
      expect(notified, 2);
      expect(f.asked, [null], reason: 'filtering again does not refetch');
    },
  );

  test('a first page hidden entirely loads on until something shows', () async {
    final on = ValueNotifier(true);
    final f = _feed([
      [-1, -2],
      [-3],
      [4, -5],
      [6],
    ], on);
    await f.feed.refresh();
    expect(f.feed.items, [4]);
    expect(f.asked, [null, '1', '2']);
    expect(f.feed.hasMore, isTrue);
    expect(f.feed.allHidden, isFalse);

    await f.feed.loadMore();
    expect(f.feed.items, [4, 6]);
  });

  test('load more skips pages that are hidden entirely', () async {
    final on = ValueNotifier(true);
    final f = _feed([
      [1],
      [-2],
      [-3],
      [4],
    ], on);
    await f.feed.refresh();
    await f.feed.loadMore();
    expect(f.feed.items, [1, 4]);
    expect(f.asked, [null, '1', '2', '3']);
    expect(f.feed.hasMore, isFalse);
  });

  test('gives up after ten hidden pages in a row, and goes on once they '
      'can be shown', () async {
    final on = ValueNotifier(true);
    final f = _feed([
      for (var i = 0; i < 30; i++) [-(i + 1)],
    ], on);
    await f.feed.refresh();
    expect(f.asked.length, Feed.maxHiddenPages);
    expect(f.feed.items, isEmpty);
    expect(f.feed.allHidden, isTrue);
    expect(f.feed.hasMore, isFalse);

    // Stays stopped: the list can't ask for more by itself.
    await f.feed.loadMore();
    expect(f.asked.length, Feed.maxHiddenPages);

    on.value = false;
    expect(f.feed.items.length, Feed.maxHiddenPages);
    expect(f.feed.hasMore, isTrue);
    await f.feed.loadMore();
    expect(f.asked.length, Feed.maxHiddenPages + 1);
  });

  test('keepLooking goes on after giving up', () async {
    final on = ValueNotifier(true);
    final f = _feed([
      for (var i = 0; i < 25; i++) [-(i + 1)],
      [100],
    ], on);
    await f.feed.refresh();
    expect(f.feed.gaveUp, isTrue);
    await f.feed.keepLooking();
    expect(f.asked.length, Feed.maxHiddenPages * 2);
    expect(f.feed.gaveUp, isTrue);
    await f.feed.keepLooking();
    expect(f.feed.items, [100]);
    expect(f.feed.gaveUp, isFalse);
    expect(f.feed.hasMore, isFalse);
  });

  test('an empty page does not count as hidden', () async {
    final on = ValueNotifier(true);
    final f = _feed([
      [],
      [1],
    ], on);
    await f.feed.refresh();
    expect(f.asked, [null]);
    expect(f.feed.allHidden, isFalse);
    expect(f.feed.isEmpty, isTrue);
  });

  test('a feed without a filter shows everything', () async {
    final feed = Feed<int>((_) async => const PageOf([-1, 2]));
    await feed.refresh();
    expect(feed.items, [-1, 2]);
  });

  group('AI setting', () {
    final hideAi = Settings.instance.hideAi;
    tearDown(() => hideAi.value = false);

    Illust illust(int id, {bool ai = false}) => Illust(
      id: id,
      title: '',
      type: WorkType.illust,
      pages: const [],
      author: const Author(id: 1, name: '', avatar: ''),
      createDate: DateTime(2026),
      pageCount: 1,
      width: 100,
      height: 100,
      isAi: ai,
    );

    test('hidesWork follows the switch', () {
      final ai = IllustWork(illust(1, ai: true));
      final human = IllustWork(illust(2));
      expect(hidesWork(ai), isFalse);
      hideAi.value = true;
      expect(hidesWork(ai), isTrue);
      expect(hidesWork(human), isFalse);
    });

    test('search asks Pixiv to leave AI works out only when hiding', () {
      expect(searchAiType, 0);
      hideAi.value = true;
      expect(searchAiType, 1);
    });

    test('work feeds filter, the user\'s own lists do not', () async {
      hideAi.value = true;
      final page = PageOf([illust(1, ai: true), illust(2)]);
      final feed = illustFeed((_) async => page);
      final own = illustFeed((_) async => page, filterAi: false);
      await feed.refresh();
      await own.refresh();
      expect(feed.items.map((w) => w.id), [2]);
      expect(own.items.map((w) => w.id), [1, 2]);

      hideAi.value = false;
      expect(feed.items.map((w) => w.id), [1, 2]);
      feed.dispose();
      own.dispose();
    });
  });

  group('unavailable works', () {
    final s = Settings.instance;
    tearDown(() {
      s.hideUnavailable.value = false;
      s.hideAi.value = false;
    });

    Illust illust(int id, {bool visible = true, String thumb = ''}) => Illust(
      id: id,
      title: '',
      type: WorkType.illust,
      pages: [ImageUrls(thumb: thumb, regular: '', original: '')],
      author: const Author(id: 1, name: '', avatar: ''),
      createDate: DateTime(2026),
      pageCount: 1,
      width: 100,
      height: 100,
      isVisible: visible,
    );

    test('visible false or a stand-in picture marks a work unavailable', () {
      expect(illust(1).isUnavailable, isFalse);
      expect(illust(1, visible: false).isUnavailable, isTrue);
      expect(
        illust(
          1,
          thumb: 'https://s.pximg.net/common/images/limit_mypixiv_360.png',
        ).isUnavailable,
        isTrue,
      );
      final n = Novel(
        id: 1,
        title: '',
        author: const Author(id: 1, name: '', avatar: ''),
        createDate: DateTime(2026),
        cover: 'https://s.pximg.net/common/images/limit_unknown_360.png',
      );
      expect(n.isUnavailable, isTrue);
    });

    test('every list hides them while on, the user\'s own included', () async {
      final page = PageOf([illust(1, visible: false), illust(2)]);
      final feed = illustFeed((_) async => page);
      final own = illustFeed((_) async => page, filterAi: false);
      await feed.refresh();
      await own.refresh();
      expect(own.items.map((w) => w.id), [1, 2]);

      s.hideUnavailable.value = true;
      expect(feed.items.map((w) => w.id), [2]);
      expect(own.items.map((w) => w.id), [2]);

      s.hideUnavailable.value = false;
      expect(own.items.map((w) => w.id), [1, 2]);
      feed.dispose();
      own.dispose();
    });
  });

  group('novel search filter', () {
    final s = Settings.instance;
    tearDown(() {
      s.novelMinChars.value = 0;
      s.novelMinBookmarks.value = 0;
      s.hideAi.value = false;
    });

    Novel novel(int id, {int chars = 0, int? bookmarks, bool ai = false}) =>
        Novel(
          id: id,
          title: '',
          author: const Author(id: 1, name: '', avatar: ''),
          createDate: DateTime(2026),
          textLength: chars,
          totalBookmarks: bookmarks,
          isAi: ai,
        );

    test('hides short or little-bookmarked novels; unknown counts pass', () {
      final short = NovelWork(novel(1, chars: 800, bookmarks: 900));
      final few = NovelWork(novel(2, chars: 20000, bookmarks: 30));
      final unknown = NovelWork(novel(3, chars: 20000));
      expect([short, few, unknown].where(hidesNovelSearch), isEmpty);
      expect(novelSearchFiltered, isFalse);

      s.novelMinChars.value = 1000;
      expect(hidesNovelSearch(short), isTrue);
      expect(hidesNovelSearch(few), isFalse);
      s.novelMinBookmarks.value = 50;
      expect(hidesNovelSearch(few), isTrue);
      expect(hidesNovelSearch(unknown), isFalse);
      expect(novelSearchFiltered, isTrue);
    });

    test(
      'a search feed refilters on both the filter and the AI switch',
      () async {
        final changed = Listenable.merge([
          s.novelMinChars,
          s.novelMinBookmarks,
        ]);
        final feed = novelFeed(
          (_) async => PageOf([
            novel(1, chars: 500),
            novel(2, chars: 5000, ai: true),
            novel(3, chars: 5000),
          ]),
          alsoHides: hidesNovelSearch,
          alsoChanged: changed,
        );
        await feed.refresh();
        expect(feed.items.map((w) => w.id), [1, 2, 3]);
        s.novelMinChars.value = 1000;
        expect(feed.items.map((w) => w.id), [2, 3]);
        s.hideAi.value = true;
        expect(feed.items.map((w) => w.id), [3]);
        s.novelMinChars.value = 0;
        expect(feed.items.map((w) => w.id), [1, 3]);
        feed.dispose();
      },
    );

    test('stored choices that are no longer offered mean no limit', () {
      expect(Settings.parseChoice(5000, Settings.novelMinCharsChoices), 5000);
      expect(Settings.parseChoice(4321, Settings.novelMinCharsChoices), 0);
      expect(Settings.parseChoice(null, Settings.novelMinBookmarksChoices), 0);
    });
  });
}
