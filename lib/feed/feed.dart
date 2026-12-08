import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../state/session.dart';

typedef Fetch<T> = Future<PageOf<T>> Function(String? next);

/// A paged list: first load, refresh, load more. One per channel; kept alive
/// with the page so the list and its scroll position survive tab switches.
class Feed<T> extends ChangeNotifier {
  Feed(this._fetch, {this.idOf});

  final Fetch<T> _fetch;

  /// For dropping duplicates across pages.
  final int Function(T)? idOf;

  List<T> items = const [];
  String? _next;
  bool _hasMore = true;
  bool loading = false;
  bool refreshing = false;
  bool loaded = false;
  Object? error;
  int _generation = 0;

  bool get hasMore => _hasMore;
  bool get isEmpty => loaded && items.isEmpty;

  /// A page that owns its feed may close while a fetch is in flight; moving
  /// the generation on makes the late answer drop itself instead of
  /// notifying a disposed notifier.
  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  /// Loads the first page if nothing is loaded yet.
  Future<void> ensureLoaded() async {
    if (loaded || loading) return;
    await refresh();
  }

  Future<void> refresh() async {
    final gen = ++_generation;
    loading = true;
    refreshing = loaded;
    error = null;
    notifyListeners();
    try {
      final page = await _fetch(null);
      if (gen != _generation) return;
      items = _dedupe(page.items, const []);
      _next = page.next;
      _hasMore = page.next != null && page.items.isNotEmpty;
      loaded = true;
    } catch (e) {
      if (gen != _generation) return;
      error = e;
    } finally {
      if (gen == _generation) {
        loading = false;
        refreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (loading || !_hasMore || !loaded || error != null) return;
    final gen = _generation;
    loading = true;
    notifyListeners();
    try {
      final page = await _fetch(_next);
      if (gen != _generation) return;
      items = [...items, ..._dedupe(page.items, items)];
      _next = page.next;
      _hasMore = page.next != null && page.items.isNotEmpty;
    } catch (e) {
      if (gen != _generation) return;
      error = e;
    } finally {
      if (gen == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// After an error at the bottom: try the same page again.
  Future<void> retry() async {
    if (!loaded) return refresh();
    error = null;
    notifyListeners();
    await loadMore();
  }

  List<T> _dedupe(List<T> incoming, List<T> existing) {
    final f = idOf;
    if (f == null) return incoming;
    final seen = {for (final e in existing) f(e)};
    return [
      for (final e in incoming)
        if (seen.add(f(e))) e
    ];
  }
}

Feed<Work> illustFeed(Future<PageOf<Illust>> Function(String? next) f) =>
    Feed<Work>((next) async {
      final p = await f(next);
      return PageOf([for (final i in p.items) IllustWork(i)], p.next);
    }, idOf: (w) => w.id);

Feed<Work> novelFeed(Future<PageOf<Novel>> Function(String? next) f) =>
    Feed<Work>((next) async {
      final p = await f(next);
      return PageOf([for (final n in p.items) NovelWork(n)], p.next);
    }, idOf: (w) => w.id);

/// 关注 · 全部: followed illusts and novels merged by publish time (§3).
/// The cursor keeps both next URLs.
Feed<Work> followAllFeed() => Feed<Work>((next) async {
      String? illustNext, novelNext;
      var first = next == null;
      if (next != null) {
        final m = jsonDecode(next) as Map<String, dynamic>;
        illustNext = m['i'] as String?;
        novelNext = m['n'] as String?;
      }
      final futures = <Future<PageOf<Work>>>[];
      if (first || illustNext != null) {
        futures.add(source.followIllusts(next: illustNext).then((p) =>
            PageOf<Work>([for (final i in p.items) IllustWork(i)], p.next)));
      } else {
        futures.add(Future.value(const PageOf<Work>([])));
      }
      if (first || novelNext != null) {
        futures.add(source.followNovels(next: novelNext).then((p) =>
            PageOf<Work>([for (final n in p.items) NovelWork(n)], p.next)));
      } else {
        futures.add(Future.value(const PageOf<Work>([])));
      }
      final pages = await Future.wait(futures);
      final merged = [...pages[0].items, ...pages[1].items]
        ..sort((a, b) => b.date.compareTo(a.date));
      final i = pages[0].next, n = pages[1].next;
      return PageOf(merged,
          i == null && n == null ? null : jsonEncode({'i': i, 'n': n}));
    }, idOf: (w) => w is NovelWork ? -w.id : w.id);

/// Every channel of the home page in swipe order (§3, §6). One horizontal
/// pager runs through all of them, so there is only one level of sideways
/// swiping; crossing a group boundary switches the top tab.
enum HomeChannel {
  illustRecommend(0, '推荐'),
  illustManga(0, '漫画'),
  illustRanking(0, '排行'),
  illustNewest(0, '新作'),
  novelRecommend(1, '推荐'),
  novelRanking(1, '排行'),
  novelNewest(1, '新作'),
  followAll(2, '全部'),
  followIllust(2, '图片'),
  followNovel(2, '小说');

  const HomeChannel(this.group, this.label);
  final int group;
  final String label;

  static const groups = ['图片', '小说', '关注'];

  static List<HomeChannel> inGroup(int g) =>
      values.where((c) => c.group == g).toList();

  Feed<Work> createFeed() => switch (this) {
        illustRecommend => illustFeed(
            (n) => source.illusts(IllustChannel.recommend, next: n)),
        illustManga =>
          illustFeed((n) => source.illusts(IllustChannel.manga, next: n)),
        illustRanking =>
          illustFeed((n) => source.illusts(IllustChannel.ranking, next: n)),
        illustNewest =>
          illustFeed((n) => source.illusts(IllustChannel.newest, next: n)),
        novelRecommend =>
          novelFeed((n) => source.novels(NovelChannel.recommend, next: n)),
        novelRanking =>
          novelFeed((n) => source.novels(NovelChannel.ranking, next: n)),
        novelNewest =>
          novelFeed((n) => source.novels(NovelChannel.newest, next: n)),
        followAll => followAllFeed(),
        followIllust => illustFeed((n) => source.followIllusts(next: n)),
        followNovel => novelFeed((n) => source.followNovels(next: n)),
      };
}

/// Feeds live here, not in widgets, so a page that scrolls out of the pager
/// and comes back finds its list as it left it.
class HomeFeeds {
  HomeFeeds._();
  static final instance = HomeFeeds._();

  final _feeds = <HomeChannel, Feed<Work>>{};
  int _generation = -1;

  Feed<Work> of(HomeChannel c) {
    final gen = Session.instance.generation;
    if (gen != _generation) {
      // Not disposed: pages still listening drop them when they rebuild.
      _feeds.clear();
      _generation = gen;
    }
    return _feeds.putIfAbsent(c, c.createFeed);
  }
}
