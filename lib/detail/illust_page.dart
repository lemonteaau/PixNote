import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../api/models.dart';
import '../app/layout.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../author/author_page.dart';
import '../comments/comments_sheet.dart';
import '../feed/cards.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart' show PullSpinner;
import '../feed/work_menu.dart';
import '../image/pixiv_image.dart';
import '../search/open_search.dart';
import '../state/bookmarks.dart';
import '../state/history.dart';
import '../state/session.dart';
import '../widgets/format.dart';
import '../widgets/heart.dart';
import '../widgets/toast.dart';
import 'carousel.dart';
import 'detail_route.dart';
import 'open.dart';
import 'viewer.dart';
import '../l10n/l10n.dart';

/// Illust detail (§8). Phones: one column — top bar, carousel, title,
/// caption, tags, date, one-line comments entry, related waterfall; a fixed
/// action bar at the bottom. Wide windows: a centred panel with the artwork
/// on the left and an info column on the right.
///
/// Everything the card knew is drawn on the first frame; the rest (all
/// pages, caption, counts) fills in when [PixivSource.illustDetail] returns.
/// Related works start loading only after the open transition, so the big
/// image goes first (§8 预加载).
class IllustPage extends StatefulWidget {
  const IllustPage({super.key, required this.illust, required this.heroTag});

  final Illust illust;
  final String heroTag;

  @override
  State<IllustPage> createState() => _IllustPageState();
}

class _IllustPageState extends State<IllustPage> {
  late Illust _illust = widget.illust;
  Object? _detailError;
  late final Feed<Work> _related = illustFeed(
    (n) => source.relatedIllusts(widget.illust.id, next: n),
  );
  final _scroll = ScrollController();
  final _carousel = GlobalKey<IllustCarouselState>();
  final _pageHearts = GlobalKey<HeartBurstLayerState>();
  bool _relatedStarted = false;
  Animation<double>? _routeAnim;

  @override
  void initState() {
    super.initState();
    History.instance.addIllust(widget.illust);
    _loadDetail();
    _related.addListener(_relatedChanged);
    _scroll.addListener(_onScroll);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnim) {
      _routeAnim?.removeStatusListener(_routeStatus);
      _routeAnim = anim;
      if (anim == null || anim.isCompleted) {
        _afterOpen();
      } else {
        anim.addStatusListener(_routeStatus);
      }
    }
  }

  void _routeStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed) _afterOpen();
  }

  /// After the zoom lands: preload pages 2–3, then start related works.
  void _afterOpen() {
    if (_relatedStarted || !mounted) return;
    _relatedStarted = true;
    _precachePages();
    _related.ensureLoaded();
  }

  void _precachePages() {
    final pages = _illust.pages;
    if (pages.length < 2 || !mounted) return;
    final w = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final p in pages.skip(1).take(2)) {
      precacheImage(
        pixivImage(p.regular, logicalWidth: math.min(w, 600), dpr: dpr),
        context,
        onError: (_, _) {},
      );
    }
  }

  @override
  void dispose() {
    _routeAnim?.removeStatusListener(_routeStatus);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _related.removeListener(_relatedChanged);
    _related.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    try {
      final full = await source.illustDetail(widget.illust);
      if (!mounted) return;
      setState(() {
        _illust = full;
        _detailError = null;
      });
      if (_relatedStarted) _precachePages();
    } catch (e) {
      if (mounted) setState(() => _detailError = e);
    }
  }

  void _relatedChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.extentAfter < p.viewportDimension * 1.5) _related.loadMore();
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.pageDown) {
      _carousel.currentState?.go(1);
      return true;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.pageUp) {
      _carousel.currentState?.go(-1);
      return true;
    }
    if (k == LogicalKeyboardKey.keyL || k == LogicalKeyboardKey.keyB) {
      _toggleBookmark();
      return true;
    }
    return false;
  }

  ValueNotifier<bool> get _bookmark =>
      Toggles.instance.illust(_illust.id, widget.illust.isBookmarked);

  void _toggleBookmark() =>
      Toggles.instance.toggleIllust(_illust.id, widget.illust.isBookmarked);

  void _doubleTap(Offset at) {
    _carousel.currentState?.showHeart(at);
    // Double tap only ever adds (§16).
    if (!_bookmark.value) _toggleBookmark();
  }

  /// A double tap on the text under the image counts too (Xiaohongshu).
  void _doubleTapBlank(Offset global) {
    _pageHearts.currentState?.addGlobal(global);
    if (!_bookmark.value) _toggleBookmark();
  }

  void _openViewer(int page) {
    openViewer(
      context,
      illust: _illust,
      heroTag: widget.heroTag,
      initialPage: page,
      onPageChanged: (p) => _carousel.currentState?.jumpTo(p),
    );
  }

  void _openAuthor() => pushPage(
    context,
    (_) => AuthorPage(author: _illust.author, fromIllustId: _illust.id),
  );

  void _close() {
    final scope = DetailScope.maybeOf(context);
    if (scope != null) {
      scope.close();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wc = WindowClass.of(context);
    return wc.splitDetail ? _wide(context, wc) : _narrow(context, wc);
  }

  // ---------------------------------------------------------------- phone

  Widget _narrow(BuildContext context, WindowClass wc) {
    final size = MediaQuery.sizeOf(context);
    final colWidth = wc.isCompact ? size.width : math.min(size.width, 600.0);
    final bg = Theme.of(context).brightness == Brightness.dark
        ? Palette.feedBgDark
        : Colors.white;
    return Material(
      color: bg,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Center(
              child: SizedBox(
                width: colWidth,
                child: _TopBar(
                  author: _illust.author,
                  onBack: _close,
                  onAuthor: _openAuthor,
                  onMore: () => showWorkMenu(context, IllustWork(_illust)),
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: Center(
                child: SizedBox(
                  width: colWidth,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final art = carouselBox(
                        _illust.aspect,
                        width: colWidth,
                        maxHeight: box.maxHeight,
                      );
                      final list = CustomScrollView(
                        controller: _scroll,
                        physics: const TopClampedPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Stack(
                              children: [
                                IllustCarousel(
                                  key: _carousel,
                                  illust: _illust,
                                  heroTag: widget.heroTag,
                                  size: art.size,
                                  onTapPage: _openViewer,
                                  onDoubleTap: _doubleTap,
                                ),
                                // A tall image fills the screen between the
                                // bars; its dots sit on the image (Xiaohongshu).
                                if (art.fillsView)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 6,
                                    child: _dots(onImage: true),
                                  ),
                              ],
                            ),
                          ),
                          if (!art.fillsView)
                            SliverToBoxAdapter(
                              child: DoubleTapCatcher(
                                onDoubleTap: _doubleTapBlank,
                                child: _dots(),
                              ),
                            ),
                          SliverToBoxAdapter(
                            child: _Info(
                              illust: _illust,
                              error: _detailError,
                              onRetry: _loadDetail,
                              onDoubleTap: _doubleTapBlank,
                            ),
                          ),
                          ..._relatedSlivers(
                            context,
                            columns: 2,
                            gap: Sizes.gap,
                          ),
                        ],
                      );
                      return Stack(
                        children: [
                          list,
                          Positioned.fill(
                            child: HeartBurstLayer(key: _pageHearts),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: bg,
              border: Border(
                top: BorderSide(color: Palette.divider(context), width: 0.5),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: SizedBox(
                  width: colWidth,
                  height: 52,
                  child: _ActionBar(
                    illust: _illust,
                    initialBookmarked: widget.illust.isBookmarked,
                    onBookmark: _toggleBookmark,
                    onComments: _openComments,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dots({bool onImage = false}) {
    final st = _carousel.currentState;
    final n = math.max(_illust.pages.length, 1);
    if (n <= 1) return SizedBox(height: onImage ? 0 : 4);
    if (st == null) {
      // First frame: the carousel's state isn't there yet.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return const SizedBox(height: 18);
    }
    final dots = CarouselDots(page: st.page, count: n, onImage: onImage);
    if (onImage) return dots;
    // Image bottom to dots 10 pt, dots to the title's ink ≈15 (Xiaohongshu).
    return Padding(padding: const EdgeInsets.only(top: 4), child: dots);
  }

  void _openComments() => showComments(
    context,
    id: _illust.id,
    novel: false,
    count: _illust.totalComments,
    authorId: _illust.author.id,
  );

  List<Widget> _relatedSlivers(
    BuildContext context, {
    required int columns,
    required double gap,
  }) {
    final f = _related;
    final muted = TextStyle(fontSize: 12, color: Palette.text(context, 2));
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            l10n.relatedWorks,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
            ),
          ),
        ),
      ),
      if (!f.loaded && f.error == null)
        SliverPadding(
          padding: EdgeInsets.all(gap),
          sliver: SliverMasonryGrid.count(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            childCount: columns * 2,
            itemBuilder: (context, i) =>
                SkeletonCard(aspect: const [1.3, 1.0, 1.1, 1.4][i % 4]),
          ),
        )
      else
        SliverPadding(
          padding: EdgeInsets.all(gap),
          sliver: SliverMasonryGrid.count(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            childCount: f.items.length,
            itemBuilder: (context, i) {
              final w = f.items[i];
              if (w is! IllustWork) return const SizedBox.shrink();
              final tag = '${widget.heroTag}/rel/i${w.illust.id}';
              return IllustCard(
                key: ValueKey('r${w.illust.id}'),
                illust: w.illust,
                heroTag: tag,
                compact: columns > 2,
                onTap: () => openIllust(context, w.illust, heroTag: tag),
                onLongPress: () => showWorkMenu(context, w),
              );
            },
          ),
        ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 56,
          child: Center(
            child: f.error != null
                ? GestureDetector(
                    onTap: f.retry,
                    child: Text(l10n.loadFailedTapRetry, style: muted),
                  )
                : f.loading && f.loaded
                ? const PullSpinner(size: 14)
                : (f.loaded && !f.hasMore
                      ? Text(l10n.endOfList, style: muted)
                      : const SizedBox.shrink()),
          ),
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------- wide

  Widget _wide(BuildContext context, WindowClass wc) {
    final size = MediaQuery.sizeOf(context);
    final pad = wc.index >= WindowClass.large.index ? 40.0 : 24.0;
    final infoWidth = wc.index >= WindowClass.large.index ? 420.0 : 360.0;
    final panelW = math.min(size.width - pad * 2, 1480.0);
    final panelH = size.height - pad * 2;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final artBg = dark ? const Color(0xFF0B0B0E) : const Color(0xFFF2F2F4);
    final artSize = Size(panelW - infoWidth, panelH);
    return Center(
      child: SizedBox(
        width: panelW,
        height: panelH,
        child: Material(
          color: dark ? Palette.cardBgDark : Colors.white,
          borderRadius: BorderRadius.circular(Sizes.radius),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              SizedBox(
                width: artSize.width,
                height: artSize.height,
                child: ColoredBox(
                  color: artBg,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IllustCarousel(
                          key: _carousel,
                          illust: _illust,
                          heroTag: widget.heroTag,
                          size: artSize,
                          fitAll: true,
                          onTapPage: _openViewer,
                        ),
                      ),
                      Positioned(
                        top: 16,
                        left: 16,
                        child: _CircleButton(
                          icon: Icons.close_rounded,
                          onTap: _close,
                        ),
                      ),
                      if (math.max(_illust.pages.length, _illust.pageCount) >
                          1) ...[
                        Positioned(
                          left: 16,
                          top: artSize.height / 2 - 20,
                          child: _CircleButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => _carousel.currentState?.go(-1),
                          ),
                        ),
                        Positioned(
                          right: 16,
                          top: artSize.height / 2 - 20,
                          child: _CircleButton(
                            icon: Icons.chevron_right_rounded,
                            onTap: () => _carousel.currentState?.go(1),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: infoWidth,
                child: Column(
                  children: [
                    SizedBox(
                      height: 64,
                      child: _AuthorRow(
                        author: _illust.author,
                        onAuthor: _openAuthor,
                        trailing: IconButton(
                          icon: const Icon(Icons.more_horiz_rounded),
                          onPressed: () =>
                              showWorkMenu(context, IllustWork(_illust)),
                        ),
                      ),
                    ),
                    Divider(
                      height: 0.5,
                      thickness: 0.5,
                      color: Palette.divider(context),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          CustomScrollView(
                            controller: _scroll,
                            physics: const PixScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: _Info(
                                  illust: _illust,
                                  error: _detailError,
                                  onRetry: _loadDetail,
                                  onDoubleTap: _doubleTapBlank,
                                ),
                              ),
                              ..._relatedSlivers(context, columns: 2, gap: 6),
                            ],
                          ),
                          Positioned.fill(
                            child: HeartBurstLayer(key: _pageHearts),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 56,
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Palette.divider(context),
                            width: 0.5,
                          ),
                        ),
                      ),
                      child: _ActionBar(
                        illust: _illust,
                        initialBookmarked: widget.illust.isBookmarked,
                        onBookmark: _toggleBookmark,
                        onComments: _openComments,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ pieces

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.author,
    required this.onBack,
    required this.onAuthor,
    required this.onMore,
  });

  final Author author;
  final VoidCallback onBack;
  final VoidCallback onAuthor;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onBack,
            child: SizedBox(
              width: 44,
              height: 48,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: Palette.text(context, 0),
              ),
            ),
          ),
          Expanded(
            child: _AuthorRow(
              author: author,
              onAuthor: onAuthor,
              padding: EdgeInsets.zero,
              trailing: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onMore,
                child: SizedBox(
                  width: 44,
                  height: 48,
                  child: Icon(
                    Icons.more_horiz_rounded,
                    size: 24,
                    color: Palette.text(context, 0),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthorRow extends StatelessWidget {
  const _AuthorRow({
    required this.author,
    required this.onAuthor,
    this.trailing,
    this.padding = const EdgeInsets.only(left: 16, right: 4),
  });

  final Author author;
  final VoidCallback onAuthor;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAuthor,
              child: Row(
                children: [
                  ClipOval(
                    child: SizedBox.square(
                      dimension: 32,
                      child: author.avatar.isEmpty
                          ? ColoredBox(color: Palette.skeletonOf(context))
                          : NetImage(thumbImage(author.avatar)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      author.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Palette.text(context, 0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          FollowButton(author: author),
          ?trailing,
        ],
      ),
    );
  }
}

/// 关注 / 已关注 pill, shared with novel and author pages.
class FollowButton extends StatelessWidget {
  const FollowButton({super.key, required this.author, this.height = 30});
  final Author author;
  final double height;

  @override
  Widget build(BuildContext context) {
    final state = Toggles.instance.follow(author.id, author.isFollowed);
    return ValueListenableBuilder<bool>(
      valueListenable: state,
      builder: (context, on, _) {
        return GestureDetector(
          onTap: () =>
              Toggles.instance.toggleFollow(author.id, author.isFollowed),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Colors.transparent : Palette.accent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: on ? Palette.text(context, 3) : Palette.accent,
                width: 1,
              ),
            ),
            child: Text(
              on ? l10n.following : l10n.follow,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? Palette.text(context, 1) : Palette.onAccent,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({
    required this.illust,
    required this.error,
    required this.onRetry,
    this.onDoubleTap,
  });

  final Illust illust;
  final Object? error;
  final VoidCallback onRetry;
  final ValueChanged<Offset>? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final i = illust;
    final caption = plainText(i.caption);
    final meta = [
      shortDate(i.createDate),
      if (i.totalView != null) l10n.views(compactCount(i.totalView)),
      if (i.totalBookmarks != null)
        l10n.bookmarksCount(compactCount(i.totalBookmarks)),
    ].join('  ·  ');
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Xiaohongshu's topic blue, measured on an iPhone Air (2026-12-06).
    final tagColor = dark ? const Color(0xFF8DB2E6) : const Color(0xFF1B3659);
    // Sizes from the same screenshots: title 18, text and tags 16 on a
    // 26 pt line, date 12.
    Widget text = Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (i.title.isNotEmpty)
            Text(
              i.title,
              style: TextStyle(
                fontSize: 18,
                height: 1.4,
                // Medium: its ink matches PingFang Medium, not Semibold.
                fontWeight: titleWeight(i.title),
                color: Palette.text(context, 0),
              ),
            ),
          if (caption.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Caption(text: caption),
          ],
          if (i.tags.isNotEmpty) ...[
            SizedBox(height: caption.isNotEmpty ? 0 : 6),
            Wrap(
              spacing: 6,
              children: [
                for (final t in i.tags)
                  GestureDetector(
                    onTap: () => openSearch(context, t.name),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '#${t.name}',
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.625,
                              color: tagColor,
                            ),
                          ),
                          if (t.translatedName != null &&
                              t.translatedName!.isNotEmpty)
                            TextSpan(
                              text: ' ${t.translatedName}',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.625,
                                color: Palette.text(context, 2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  meta,
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
              ),
              if (i.isAi) _SmallTag(l10n.aiGenerated),
              if (i.isR18) _SmallTag(i.xRestrict >= 2 ? 'R-18G' : 'R-18'),
            ],
          ),
          if (i.seriesTitle != null && i.seriesTitle!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Palette.feed(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.collections_bookmark_outlined,
                    size: 16,
                    color: Palette.text(context, 1),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.seriesLabel(i.seriesTitle ?? ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Palette.text(context, 1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (error != null && !i.isComplete) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onRetry,
              child: Text(
                l10n.detailNotLoaded,
                style: TextStyle(fontSize: 13, color: Palette.text(context, 2)),
              ),
            ),
          ],
          const SizedBox(height: 14),
        ],
      ),
    );
    if (onDoubleTap != null) {
      text = DoubleTapCatcher(onDoubleTap: onDoubleTap!, child: text);
    }
    final rule = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Divider(
        height: 0.5,
        thickness: 0.5,
        color: Palette.divider(context),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        text,
        rule,
        CommentPreview(
          id: i.id,
          novel: false,
          count: i.totalComments,
          authorId: i.author.id,
        ),
        rule,
      ],
    );
  }
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: Palette.text(context, 3), width: 0.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: Palette.text(context, 2)),
      ),
    );
  }
}

/// Caption folded to 4 lines with a 展开 link. Not selectable: a double
/// tap on it bookmarks, as on Xiaohongshu; a long press copies all of it.
class _Caption extends StatefulWidget {
  const _Caption({required this.text});
  final String text;

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool _open = false;
  final _recognizers = <TapGestureRecognizer>[];

  static final _url = RegExp(r"""https?://[^\s<>"'）」】、。，]+""");

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  Future<void> _copy() async {
    HapticFeedback.mediumImpact();
    await Clipboard.setData(ClipboardData(text: widget.text));
    showToast(l10n.copied);
  }

  /// The caption with its http(s) links tappable (they open in the browser).
  TextSpan _linked(TextStyle style) {
    _clearRecognizers();
    final text = widget.text;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final link = TextStyle(
      color: dark ? const Color(0xFF8AB0E8) : const Color(0xFF3B6BB5),
    );
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _url.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      final url = m.group(0)!;
      final r = TapGestureRecognizer()..onTap = () => openInBrowser(url);
      _recognizers.add(r);
      spans.add(TextSpan(text: url, style: link, recognizer: r));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return TextSpan(style: style, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 16,
      height: 1.625,
      color: Palette.text(context, 0),
    );
    return LayoutBuilder(
      builder: (context, c) {
        final tp = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 4,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: c.maxWidth);
        final overflows = tp.didExceedMaxLines;
        tp.dispose();
        if (_open || !overflows) {
          return GestureDetector(
            onLongPress: _copy,
            child: Text.rich(_linked(style)),
          );
        }
        return GestureDetector(
          onTap: () => setState(() => _open = true),
          onLongPress: _copy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                _linked(style),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                l10n.expand,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                  color: Palette.text(context, 1),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.illust,
    required this.initialBookmarked,
    required this.onBookmark,
    required this.onComments,
  });

  final Illust illust;
  final bool initialBookmarked;
  final VoidCallback onBookmark;
  final VoidCallback onComments;

  @override
  Widget build(BuildContext context) {
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: Palette.text(context, 1),
      fontFeatures: tabular,
    );
    Widget item(IconData icon, String text, VoidCallback onTap) =>
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 23, color: Palette.text(context, 0)),
                const SizedBox(width: 4),
                Text(text, style: label),
              ],
            ),
          ),
        );
    final n = illust.totalComments;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        HeartAction(
          state: Toggles.instance.illust(illust.id, initialBookmarked),
          initial: initialBookmarked,
          count: illust.totalBookmarks,
          onTap: onBookmark,
          onLongPress: () => showBookmarkChoice(
            context,
            novel: false,
            id: illust.id,
            initial: initialBookmarked,
          ),
        ),
        item(
          Icons.chat_bubble_outline_rounded,
          n == null || n == 0 ? l10n.comments : compactCount(n),
          onComments,
        ),
        item(
          Icons.ios_share_rounded,
          l10n.share,
          () => copyWorkLink(IllustWork(illust)),
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
