import 'package:flutter/material.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/motion.dart';
import '../app/theme.dart';
import '../author/tab_pager.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart';
import '../l10n/l10n.dart';
import 'novel_filter.dart';
import '../player/play_button.dart';
import '../state/settings.dart';

/// The two result lists for one word.
class ResultFeeds {
  ResultFeeds(this.word, PixivSource src)
    : illusts = illustFeed((n) => src.searchIllusts(word, next: n)),
      novels = novelFeed(
        (n) => src.searchNovels(word, next: n),
        alsoHides: hidesNovelSearch,
        alsoChanged: novelFilterChanged,
      );

  /// Fires when search → 小说 → 筛选 changes.
  static final novelFilterChanged = Listenable.merge([
    Settings.instance.novelMinChars,
    Settings.instance.novelMinBookmarks,
  ]);

  final String word;
  final Feed<Work> illusts;
  final Feed<Work> novels;

  Feed<Work> tab(int i) => i == 0 ? illusts : novels;
}

/// 插画 / 小说 results, swiped like the home channels (§6, §15).
class SearchResults extends StatefulWidget {
  const SearchResults({
    super.key,
    required this.feeds,
    this.initialTab = 0,
    this.onTab,
    this.pushed = false,
  });

  final ResultFeeds feeds;
  final int initialTab;
  final ValueChanged<int>? onTab;

  /// On a pushed page a right swipe on the first tab goes back.
  final bool pushed;

  @override
  State<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<SearchResults> {
  late final _pager = PageController(initialPage: widget.initialTab);

  static List<String> get _labels => [l10n.illusts, l10n.novels];

  double _page() {
    if (_pager.hasClients && _pager.position.haveDimensions) {
      return _pager.page ?? _pager.initialPage.toDouble();
    }
    return _pager.initialPage.toDouble();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.feeds.word;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Palette.divider(context), width: 0.5),
            ),
          ),
          child: Stack(
            children: [
              PagerTabBar(
                labels: _labels,
                pager: _pager,
                onTap: (i) => _pager.animateToPage(
                  i,
                  duration: Motion.channelTap,
                  curve: Curves.easeInOut,
                ),
              ),
              // ▶ on 插画, 筛选 on 小说: one fades into the other.
              Positioned(
                right: 4,
                top: 0,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: _pager,
                  builder: (context, child) {
                    final t = _page().clamp(0.0, 1.0);
                    return IgnorePointer(
                      ignoring: t >= 0.5,
                      child: Opacity(opacity: 1 - t, child: child),
                    );
                  },
                  child: Center(
                    child: PlayFeedButton(
                      feed: widget.feeds.illusts,
                      size: 21,
                      padding: const EdgeInsets.all(6),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: NovelFilterButton(pager: _pager),
              ),
            ],
          ),
        ),
        Expanded(
          child: TabPager(
            controller: _pager,
            itemCount: _labels.length,
            yieldFirstRightSwipe: widget.pushed,
            onPageChanged: widget.onTab,
            itemBuilder: (context, i) => _KeepAlive(
              child: Waterfall(
                feed: widget.feeds.tab(i),
                heroPrefix: 'search/$word/${i == 0 ? 'i' : 'n'}',
                bottomPadding: bottom,
                novelList: i == 1,
                allHiddenText: i == 1
                    ? () => novelSearchFiltered
                          ? l10n.allHiddenFilter
                          : allHiddenMessage
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
