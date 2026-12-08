import 'package:flutter/material.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/motion.dart';
import '../app/theme.dart';
import '../author/tab_pager.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart';
import '../l10n/l10n.dart';

/// The two result lists for one word.
class ResultFeeds {
  ResultFeeds(this.word, PixivSource src)
    : illusts = illustFeed((n) => src.searchIllusts(word, next: n)),
      novels = novelFeed((n) => src.searchNovels(word, next: n));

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
          child: PagerTabBar(
            labels: _labels,
            pager: _pager,
            onTap: (i) => _pager.animateToPage(
              i,
              duration: Motion.channelTap,
              curve: Curves.easeInOut,
            ),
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
                novelSkeleton: i == 1,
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
