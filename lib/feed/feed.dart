import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../state/blocked.dart';
import '../state/session.dart';
import '../state/settings.dart';
import '../l10n/l10n.dart';

typedef Fetch<T> = Future<PageOf<T>> Function(String? next);

/// A paged list: first load, refresh, load more. One per channel; kept alive
/// with the page so the list and its scroll position survive tab switches.
///
/// With [hides], [items] leaves out what it matches. Everything loaded is
/// kept, so when [hidesChanged] fires the list is filtered again in place:
/// no reload, and turning the filter off brings the hidden works back.
class Feed<T> extends ChangeNotifier {
  Feed(this._fetch, {this.idOf, this.hides, this.hidesChanged}) {
    hidesChanged?.addListener(_refilter);
  }

  final Fetch<T> _fetch;

  /// For dropping duplicates across pages.
  final int Function(T)? idOf;

  /// Items to leave out of [items]; read again on every page and whenever
  /// [hidesChanged] fires.
  final bool Function(T)? hides;
  final Listenable? hidesChanged;

  /// Pages in a row a load may fetch that leave nothing to show before it
  /// gives up, so a list of only hidden works doesn't load forever.
  static const maxHiddenPages = 10;

  List<T> _all = const [];
  List<T> _items = const [];
  String? _next;
  bool _hasMore = true;
  bool loading = false;
  bool refreshing = false;
  bool loaded = false;
  Object? error;
  int _generation = 0;

  /// Pages fetched in a row whose works were all hidden.
  int _hiddenRun = 0;

  /// Loading stopped at [maxHiddenPages] although Pixiv has more.
  bool _gaveUp = false;

  /// What the list shows.
  List<T> get items => _items;
  set items(List<T> v) {
    _all = v;
    _items = _visible(v);
  }

  bool get hasMore => _hasMore;

  /// Loading stopped after [maxHiddenPages] pages in a row had nothing to
  /// show, though Pixiv has more; [keepLooking] goes on.
  bool get gaveUp => _gaveUp;
  bool get isEmpty => loaded && items.isEmpty;

  /// Something was loaded, but [hides] left nothing of it to show.
  bool get allHidden => loaded && _items.isEmpty && _all.isNotEmpty;

  /// A page that owns its feed may close while a fetch is in flight; moving
  /// the generation on makes the late answer drop itself instead of
  /// notifying a disposed notifier.
  @override
  void dispose() {
    _generation++;
    hidesChanged?.removeListener(_refilter);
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
    _hiddenRun = 0;
    _gaveUp = false;
    notifyListeners();
    try {
      final got = await _fetchShowable(gen, null, const []);
      if (gen != _generation) return;
      _apply(got, const []);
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
      final before = _all;
      final got = await _fetchShowable(gen, _next, before);
      if (gen != _generation) return;
      _apply(got, before);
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

  /// Fetches from [next] and, while every new work is hidden, the pages
  /// after it, up to [maxHiddenPages] in a row. Without this a list whose
  /// page was filtered out entirely would sit empty: nothing new reaches the
  /// bottom to ask for more. Stops early if [gen] goes stale; the caller
  /// checks that before applying anything.
  Future<_Fetched<T>> _fetchShowable(
    int gen,
    String? next,
    List<T> before,
  ) async {
    final got = <T>[];
    var run = _hiddenRun;
    var cursor = next;
    while (true) {
      final page = await _fetch(cursor);
      final fresh = _dedupe(page.items, [...before, ...got]);
      got.addAll(fresh);
      final more = page.next != null && page.items.isNotEmpty;
      final shown = _visible(fresh).isNotEmpty;
      if (shown) run = 0;
      // Go on only when this page brought works and hid all of them.
      if (gen != _generation || !more || fresh.isEmpty || shown) {
        return _Fetched(got, page.next, more, run, gaveUp: false);
      }
      if (++run >= maxHiddenPages) {
        return _Fetched(got, page.next, false, run, gaveUp: true);
      }
      cursor = page.next;
    }
  }

  void _apply(_Fetched<T> f, List<T> before) {
    items = [...before, ...f.items];
    _next = f.next;
    _hasMore = f.hasMore;
    _hiddenRun = f.hiddenRun;
    _gaveUp = f.gaveUp;
  }

  /// After an error at the bottom: try the same page again.
  Future<void> retry() async {
    if (!loaded) return refresh();
    error = null;
    notifyListeners();
    await loadMore();
  }

  /// After [gaveUp]: fetch on for another [maxHiddenPages] pages.
  Future<void> keepLooking() async {
    if (!_gaveUp || loading) return;
    _gaveUp = false;
    _hiddenRun = 0;
    _hasMore = _next != null;
    await loadMore();
  }

  void _refilter() {
    _items = _visible(_all);
    _hiddenRun = 0;
    if (_gaveUp) {
      // Whatever made loading give up may be shown now; let it go on.
      _gaveUp = false;
      _hasMore = _next != null;
    }
    notifyListeners();
  }

  List<T> _visible(List<T> all) {
    final h = hides;
    if (h == null) return all;
    return [
      for (final e in all)
        if (!h(e)) e,
    ];
  }

  List<T> _dedupe(List<T> incoming, List<T> existing) {
    final f = idOf;
    if (f == null) return incoming;
    final seen = {for (final e in existing) f(e)};
    return [
      for (final e in incoming)
        if (seen.add(f(e))) e,
    ];
  }
}

class _Fetched<T> {
  const _Fetched(
    this.items,
    this.next,
    this.hasMore,
    this.hiddenRun, {
    required this.gaveUp,
  });
  final List<T> items;
  final String? next;
  final bool hasMore;
  final int hiddenRun;
  final bool gaveUp;
}

/// Settings → 浏览 → 隐藏 AI 生成的作品.
bool hidesWork(Work w) =>
    Settings.instance.hideAi.value &&
    switch (w) {
      IllustWork(:final illust) => illust.isAi,
      NovelWork(:final novel) => novel.isAi,
    };

/// Settings → 浏览 → 隐藏失效作品: deleted, private or My pixiv only.
bool hidesUnavailable(Work w) =>
    Settings.instance.hideUnavailable.value &&
    switch (w) {
      IllustWork(:final illust) => illust.isUnavailable,
      NovelWork(:final novel) => novel.isUnavailable,
    };

/// What an empty list says when everything in it was left out.
String get allHiddenMessage =>
    Blocked.instance.count == 0 ? l10n.allHiddenAi : l10n.allHiddenBlocked;

/// Search → 小说 → 筛选: too short, or too few bookmarks. A count Pixiv
/// didn't give is not held against the novel.
bool hidesNovelSearch(Work w) {
  if (w is! NovelWork) return false;
  final n = w.novel;
  final s = Settings.instance;
  if (n.textLength < s.novelMinChars.value) return true;
  final b = n.totalBookmarks;
  return b != null && b < s.novelMinBookmarks.value;
}

/// Whether search → 小说 → 筛选 has any limit set.
bool get novelSearchFiltered =>
    Settings.instance.novelMinChars.value > 0 ||
    Settings.instance.novelMinBookmarks.value > 0;

/// A feed of works that follows the AI setting and leaves out what the user
/// blocked ([Blocked]). [filterAi] is off only for the user's own lists
/// (我的: bookmarks, history), which show blocked works too. On the page of
/// [author], blocking that author doesn't count. Unavailable works follow
/// their own setting in every list, those included. [alsoHides] adds a rule
/// of the list's own, read again whenever [alsoChanged] fires.
Feed<Work> workFeed(
  Fetch<Work> fetch, {
  bool filterAi = true,
  int? author,
  bool Function(Work)? alsoHides,
  Listenable? alsoChanged,
}) {
  final rules = [
    hidesUnavailable,
    if (filterAi) ...[
      hidesWork,
      (Work w) => Blocked.instance.hides(w, exceptAuthor: author),
    ],
    ?alsoHides,
  ];
  final changes = [
    Settings.instance.hideUnavailable,
    if (filterAi) ...[Settings.instance.hideAi, Blocked.instance],
    ?alsoChanged,
  ];
  return Feed<Work>(
    fetch,
    idOf: (w) => w is NovelWork ? -w.id : w.id,
    hides: (w) => rules.any((r) => r(w)),
    hidesChanged: changes.length == 1
        ? changes.single
        : Listenable.merge(changes),
  );
}

Feed<Work> illustFeed(
  Future<PageOf<Illust>> Function(String? next) f, {
  bool filterAi = true,
  int? author,
}) => workFeed((next) async {
  final p = await f(next);
  return PageOf([for (final i in p.items) IllustWork(i)], p.next);
}, filterAi: filterAi, author: author);

Feed<Work> novelFeed(
  Future<PageOf<Novel>> Function(String? next) f, {
  bool filterAi = true,
  int? author,
  bool Function(Work)? alsoHides,
  Listenable? alsoChanged,
}) => workFeed(
  (next) async {
    final p = await f(next);
    return PageOf([for (final n in p.items) NovelWork(n)], p.next);
  },
  filterAi: filterAi,
  author: author,
  alsoHides: alsoHides,
  alsoChanged: alsoChanged,
);

/// 关注 · 全部: followed illusts and novels merged by publish time (§3).
/// The cursor keeps both next URLs.
Feed<Work> followAllFeed() => workFeed((next) async {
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
    });

/// Every channel of the home page in swipe order (§3, §6). One horizontal
/// pager runs through all of them, so there is only one level of sideways
/// swiping; crossing a group boundary switches the top tab.
enum HomeChannel {
  illustRecommend(0),
  illustManga(0),
  illustRanking(0),
  illustNewest(0),
  novelRecommend(1),
  novelRanking(1),
  novelNewest(1),
  followAll(2),
  followIllust(2),
  followNovel(2);

  const HomeChannel(this.group);
  final int group;

  String get label => switch (this) {
        illustRecommend || novelRecommend => l10n.chanRecommended,
        illustManga => l10n.manga,
        illustRanking || novelRanking => l10n.chanRanking,
        illustNewest || novelNewest => l10n.chanNewest,
        followAll => l10n.chanAll,
        followIllust => l10n.groupArt,
        followNovel => l10n.novels,
      };

  static List<String> get groups =>
      [l10n.groupArt, l10n.novels, l10n.groupFollow];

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
