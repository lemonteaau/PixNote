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
}
