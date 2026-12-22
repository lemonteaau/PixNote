import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/layout.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../detail/open.dart';
import 'cards.dart';
import 'feed.dart';
import 'work_menu.dart';
import '../l10n/l10n.dart';
import '../player/player_page.dart';

/// The two-column (more on wide windows) waterfall every channel uses (§4).
/// Novel-only lists ([novelList]) are rows instead: a cover is too small a
/// window into a novel, so each row has room for the caption, tags and
/// counts.
class Waterfall extends StatefulWidget {
  const Waterfall({
    super.key,
    required this.feed,
    required this.heroPrefix,
    this.controller,
    this.topPadding = 0,
    this.bottomPadding = 0,
    this.refreshable = true,
    this.onNeedLogin,
    this.novelList = false,
    this.allHiddenText,
    this.header,
  });

  final Feed<Work> feed;

  /// Makes Hero tags unique when the same work is in two lists.
  final String heroPrefix;
  final ScrollController? controller;
  final double topPadding;
  final double bottomPadding;
  final bool refreshable;
  final VoidCallback? onNeedLogin;

  /// Only novels: one row each, one column on phones.
  final bool novelList;

  /// What to say when the feed's filter left nothing to show; the AI
  /// setting's message by default.
  final String Function()? allHiddenText;

  /// Scrolls with the list, above it; also there while it is empty.
  final Widget? header;

  @override
  State<Waterfall> createState() => _WaterfallState();
}

class _WaterfallState extends State<Waterfall> {
  ScrollController? _own;
  ScrollController get _controller =>
      widget.controller ?? (_own ??= ScrollController());
  bool _pulling = false;

  @override
  void initState() {
    super.initState();
    widget.feed.addListener(_changed);
    _controller.addListener(_onScroll);
    widget.feed.ensureLoaded();
  }

  @override
  void didUpdateWidget(Waterfall old) {
    super.didUpdateWidget(old);
    if (old.feed != widget.feed) {
      old.feed.removeListener(_changed);
      widget.feed.addListener(_changed);
      widget.feed.ensureLoaded();
    }
    if (old.controller != widget.controller) {
      (old.controller ?? _own)?.removeListener(_onScroll);
      _controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.feed.removeListener(_changed);
    _controller.removeListener(_onScroll);
    _own?.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // A short first page may not fill the screen: keep loading.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    if (p.extentAfter < p.viewportDimension * Motion.loadMoreViewports) {
      widget.feed.loadMore();
    }
  }

  Future<void> _pullRefresh() async {
    _pulling = true;
    try {
      await widget.feed.refresh();
    } finally {
      _pulling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.feed;
    final wc = WindowClass.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, maxContentWidth);
        final side = (constraints.maxWidth - width) / 2;
        final list = widget.novelList;
        final gap = list ? 0.0 : wc.gap;
        final cols = list
            ? novelRowColumnsFor(width)
            : columnsFor(width - gap * 2, wc);
        return CustomScrollView(
          controller: _controller,
          physics: pixAlwaysScroll,
          scrollCacheExtent: const ScrollCacheExtent.viewport(1),
          slivers: [
            // The refresh control only works as the first sliver; its
            // indicator is shifted down past [topPadding] in _refreshBuilder.
            if (widget.refreshable && feed.loaded)
              CupertinoSliverRefreshControl(
                refreshTriggerPullDistance: Motion.refreshTrigger,
                refreshIndicatorExtent: Motion.refreshTrigger,
                onRefresh: _pullRefresh,
                builder: _refreshBuilder,
              ),
            SliverToBoxAdapter(child: SizedBox(height: widget.topPadding)),
            if (widget.header != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: widget.header,
                ),
              ),
            if (feed.refreshing && !_pulling)
              const SliverToBoxAdapter(
                child: SizedBox(
                  height: 48,
                  child: Center(child: PullSpinner()),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side + gap, gap, side + gap, gap),
              sliver: _grid(context, feed, cols, gap),
            ),
            if (feed.loaded) SliverToBoxAdapter(child: _footer(context, feed)),
            SliverToBoxAdapter(child: SizedBox(height: widget.bottomPadding)),
          ],
        );
      },
    );
  }

  Widget _grid(BuildContext context, Feed<Work> feed, int cols, double gap) {
    if (!feed.loaded) {
      if (feed.error != null) {
        return SliverFillRemaining(
          hasScrollBody: false,
          child: _ErrorView(
            error: feed.error!,
            onRetry: feed.refresh,
            onNeedLogin: widget.onNeedLogin,
          ),
        );
      }
      if (widget.novelList) {
        return SliverMasonryGrid.count(
          crossAxisCount: cols,
          childCount: cols * 8,
          itemBuilder: (context, i) => const SkeletonNovelRow(),
        );
      }
      const aspects = [1.33, 1.0, 1.25, 1.5, 0.8, 1.2, 1.4, 0.9];
      return SliverMasonryGrid.count(
        crossAxisCount: cols,
        mainAxisSpacing: gap,
        crossAxisSpacing: gap,
        childCount: cols * 4,
        itemBuilder: (context, i) =>
            SkeletonCard(aspect: aspects[i % aspects.length]),
      );
    }
    if (feed.items.isEmpty) {
      final style = TextStyle(color: Palette.text(context, 2));
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                feed.allHidden
                    ? (widget.allHiddenText?.call() ?? allHiddenMessage)
                    : l10n.emptyHere,
                textAlign: TextAlign.center,
                style: style,
              ),
              if (feed.gaveUp && !feed.loading) ...[
                const SizedBox(height: 12),
                _keepLooking(context, feed),
              ],
            ],
          ),
        ),
      );
    }
    final items = feed.items;
    return SliverMasonryGrid.count(
      crossAxisCount: cols,
      mainAxisSpacing: gap,
      crossAxisSpacing: gap,
      childCount: items.length,
      itemBuilder: (context, i) => _card(context, items[i]),
    );
  }

  Widget _card(BuildContext context, Work w) {
    switch (w) {
      case IllustWork(:final illust):
        final tag = '${widget.heroPrefix}/i${illust.id}';
        return IllustCard(
          key: ValueKey('i${illust.id}'),
          illust: illust,
          heroTag: tag,
          onTap: () => openIllust(context, illust, heroTag: tag),
          onLongPress: () => showWorkMenu(
            context,
            w,
            onPlay: () => openPlayer(context, widget.feed, startId: illust.id),
          ),
        );
      case NovelWork(:final novel) when widget.novelList:
        final tag = '${widget.heroPrefix}/n${novel.id}';
        return NovelRow(
          key: ValueKey('n${novel.id}'),
          novel: novel,
          heroTag: tag,
          onTap: () => openNovel(context, novel, heroTag: tag),
          onLongPress: () => showWorkMenu(context, w),
        );
      case NovelWork(:final novel):
        final tag = '${widget.heroPrefix}/n${novel.id}';
        return NovelCard(
          key: ValueKey('n${novel.id}'),
          novel: novel,
          heroTag: tag,
          onTap: () => openNovel(context, novel, heroTag: tag),
          onLongPress: () => showWorkMenu(context, w),
        );
    }
  }

  Widget _footer(BuildContext context, Feed<Work> feed) {
    final style = TextStyle(fontSize: 12, color: Palette.text(context, 2));
    Widget child;
    if (feed.error != null) {
      child = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: feed.retry,
        child: Text(l10n.loadFailedTapRetry, style: style),
      );
    } else if (feed.loading) {
      child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 14, height: 14, child: PullSpinner(size: 14)),
          const SizedBox(width: 8),
          Text(l10n.loading, style: style),
        ],
      );
    } else if (feed.gaveUp && feed.items.isNotEmpty) {
      child = _keepLooking(context, feed);
    } else if (!feed.hasMore && feed.items.isNotEmpty) {
      child = Text(l10n.endOfList, style: style);
    } else {
      child = const SizedBox.shrink();
    }
    return SizedBox(height: 56, child: Center(child: child));
  }

  /// Loading gave up on a run of pages with nothing to show (feed.dart
  /// maxHiddenPages); a tap fetches on.
  Widget _keepLooking(BuildContext context, Feed<Work> feed) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: feed.keepLooking,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Text(
          l10n.keepLooking,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Palette.accent),
        ),
      ),
    );
  }

  RefreshIndicatorMode? _lastMode;

  Widget _refreshBuilder(
    BuildContext context,
    RefreshIndicatorMode mode,
    double pulledExtent,
    double triggerDistance,
    double indicatorExtent,
  ) {
    // Haptic once when the pull passes the trigger (§5).
    if (mode == RefreshIndicatorMode.armed &&
        _lastMode == RefreshIndicatorMode.drag) {
      HapticFeedback.lightImpact();
    }
    _lastMode = mode;
    final t = (pulledExtent / triggerDistance).clamp(0.0, 1.0);
    final spinning =
        mode == RefreshIndicatorMode.refresh ||
        mode == RefreshIndicatorMode.armed;
    return Transform.translate(
      offset: Offset(0, widget.topPadding),
      child: Center(
        child: Opacity(
          opacity: mode == RefreshIndicatorMode.inactive ? 0 : 1,
          child: spinning ? const PullSpinner() : PullSpinner(progress: t),
        ),
      ),
    );
  }
}

/// Thin accent arc, about 20 across: follows the finger while pulling
/// (`progress`), spins (one turn a second) while refreshing (§5).
class PullSpinner extends StatefulWidget {
  const PullSpinner({super.key, this.progress, this.size = 20});

  /// Null spins.
  final double? progress;
  final double size;

  @override
  State<PullSpinner> createState() => _PullSpinnerState();
}

class _PullSpinnerState extends State<PullSpinner>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void initState() {
    super.initState();
    if (widget.progress == null) _c.repeat();
  }

  @override
  void didUpdateWidget(PullSpinner old) {
    super.didUpdateWidget(old);
    if (widget.progress == null && !_c.isAnimating) _c.repeat();
    if (widget.progress != null && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          painter: _ArcPainter(
            sweep: widget.progress ?? 0.75,
            rotation: widget.progress == null ? _c.value : 0,
            color: Palette.accent,
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.sweep,
    required this.rotation,
    required this.color,
  });
  final double sweep;
  final double rotation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      r.deflate(1),
      -math.pi / 2 + rotation * 2 * math.pi,
      sweep * 2 * math.pi * 0.95,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.sweep != sweep || old.rotation != rotation || old.color != color;
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.error,
    required this.onRetry,
    this.onNeedLogin,
  });
  final Object error;
  final VoidCallback onRetry;
  final VoidCallback? onNeedLogin;

  @override
  Widget build(BuildContext context) {
    final needLogin = error is NeedLogin;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              needLogin
                  ? l10n.loginForFollowing
                  : l10n.loadFailedReason('$error'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Palette.text(context, 1), height: 1.5),
            ),
            const SizedBox(height: 16),
            CupertinoButton(
              color: Palette.accent,
              borderRadius: BorderRadius.circular(999),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
              minimumSize: Size.zero,
              onPressed: needLogin ? onNeedLogin : onRetry,
              child: Text(
                needLogin ? l10n.goLogin : l10n.retry,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
