import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/layout.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../detail/illust_page.dart' show FollowButton;
import '../feed/cards.dart';
import '../state/blocked.dart';
import '../state/settings.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart';
import '../feed/work_menu.dart' show openInBrowser;
import '../image/pixiv_image.dart';
import '../player/play_button.dart';
import '../state/bookmarks.dart';
import '../state/session.dart';
import '../widgets/action_menu.dart';
import '../widgets/format.dart';
import '../widgets/toast.dart';
import 'nested_tabs.dart';
import 'seen_marker.dart';
import 'tab_pager.dart';
import '../l10n/l10n.dart';

enum _Kind {
  illust,
  manga,
  novel,
  bookmarks;

  String get label => switch (this) {
    illust => l10n.illusts,
    manga => l10n.manga,
    novel => l10n.novels,
    bookmarks => l10n.bookmarksTab,
  };
}

const _barHeight = 44.0;
const _tabsHeight = 44.0;
const _lip = 12.0;
const _bandColor = Color(0xFF2B2B31);

/// An author's page (§14): the header comes from what the card already knows
/// and fills in when the profile arrives; works sit under a pinned tab row
/// with one kept-alive waterfall per tab.
class AuthorPage extends StatefulWidget {
  const AuthorPage({
    super.key,
    required this.author,
    this.fromIllustId,
    @visibleForTesting this.debugSource,
  });

  /// What the card already knows: shown at once while the rest loads.
  final Author author;

  /// "刚刚看过": the work the user came from (§14).
  final int? fromIllustId;

  /// Replaces the session's source in tests.
  final PixivSource? debugSource;

  @override
  State<AuthorPage> createState() => _AuthorPageState();
}

class _AuthorPageState extends State<AuthorPage> {
  static final _dark = buildTheme(Brightness.dark);

  PixivSource get _src => widget.debugSource ?? source;
  int get _id => widget.author.id;

  late Author _author = widget.author;
  UserDetail? _detail;
  Object? _error;

  final _outer = ScrollController();
  final _pager = PageController();
  final _barT = ValueNotifier<double>(0);
  final _pill = ValueNotifier<bool>(false);
  final _over = ValueNotifier<double>(0);

  /// What ▶ in the top bar plays: the tab on screen, unless it is novels.
  final _playFeed = ValueNotifier<Feed<Work>?>(null);
  final _headerKey = GlobalKey();
  final _followKey = GlobalKey();

  List<_Kind> _kinds = _Kind.values;
  _Kind _active = _Kind.illust;
  bool _ignorePage = false;

  final _feeds = <_Kind, Feed<Work>>{};
  final _scroll = <_Kind, NestedTabScrollController>{};
  final _waterfallKeys = {for (final k in _Kind.values) k: GlobalKey()};

  // 刚刚看过
  _Kind? _targetKind;
  bool _seen = false;
  bool _autoTried = false;
  bool _chipAllowed = false;
  final _opened = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _outer.addListener(_onScroll);
    _playFeed.value = _feed(_active);
    final target = widget.fromIllustId;
    if (target != null) {
      // Look for the work in both illust lists from the start.
      for (final k in const [_Kind.illust, _Kind.manga]) {
        _feed(k)
          ..addListener(_findTarget)
          ..ensureLoaded();
      }
    }
    _load();
  }

  @override
  void dispose() {
    // Feeds are not disposed: a fetch in flight may still notify.
    for (final f in _feeds.values) {
      f.removeListener(_findTarget);
    }
    for (final c in _scroll.values) {
      c.removeListener(_onScroll);
      c.dispose();
    }
    _outer.dispose();
    _pager.dispose();
    _barT.dispose();
    _pill.dispose();
    _playFeed.dispose();
    _over.dispose();
    super.dispose();
  }

  Feed<Work> _feed(_Kind k) => _feeds.putIfAbsent(k, () {
    return switch (k) {
      _Kind.illust => illustFeed(
        (n) => _src.userIllusts(_id, type: WorkType.illust, next: n),
        author: _id,
      ),
      _Kind.manga => illustFeed(
        (n) => _src.userIllusts(_id, type: WorkType.manga, next: n),
        author: _id,
      ),
      _Kind.novel => novelFeed(
        (n) => _src.userNovels(_id, next: n),
        author: _id,
      ),
      _Kind.bookmarks => illustFeed((n) => _src.userBookmarks(_id, next: n)),
    };
  });

  NestedTabScrollController _tabScroll(_Kind k, ScrollController inner) {
    final c = _scroll[k];
    if (c != null && identical(c.inner, inner)) return c;
    final next = NestedTabScrollController(inner, active: k == _active)
      ..addListener(_onScroll);
    _scroll[k] = next;
    return next;
  }

  // ---- profile ----

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final d = await _src.user(_id);
      if (!mounted) return;
      final a = d.author;
      setState(() {
        _detail = d;
        _author = Author(
          id: _id,
          name: a.name.isNotEmpty ? a.name : _author.name,
          account: a.account.isNotEmpty ? a.account : _author.account,
          avatar: _author.avatar.isNotEmpty ? _author.avatar : a.avatar,
          isFollowed: a.isFollowed,
        );
      });
      if (!_src.isPreview) {
        Toggles.instance.follow(_id, a.isFollowed).value = a.isFollowed;
      }
      _applyKinds(_kindsFor(d));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<_Kind> _kindsFor(UserDetail d) {
    final kinds = [
      if (d.totalIllusts > 0) _Kind.illust,
      if (d.totalManga > 0) _Kind.manga,
      if (d.totalNovels > 0) _Kind.novel,
      // The web source does not count bookmarks.
      if (_src.isPreview || d.totalBookmarks > 0) _Kind.bookmarks,
    ];
    return kinds.isEmpty ? const [_Kind.illust] : kinds;
  }

  void _applyKinds(List<_Kind> next) {
    if (listEquals(next, _kinds)) return;
    final keep = next.contains(_active) ? _active : next.first;
    final i = next.indexOf(keep);
    if (_pager.hasClients && i != _kinds.indexOf(_active)) {
      _ignorePage = true;
      _pager.jumpToPage(i);
      _ignorePage = false;
    }
    setState(() => _kinds = next);
    _setActive(keep);
  }

  void _setActive(_Kind k) {
    if (k == _active) return;
    _active = k;
    _playFeed.value = k == _Kind.novel ? null : _feed(k);
    // Detach the old list from the nested scroll before attaching the new.
    for (final e in _scroll.entries) {
      if (e.key != k) e.value.active = false;
    }
    _scroll[k]?.active = true;
    _onScroll();
    _maybeAutoReveal();
  }

  void _onPageChanged(int i) {
    if (_ignorePage || i >= _kinds.length) return;
    _setActive(_kinds[i]);
  }

  void _tapTab(int i) {
    if (!_pager.hasClients) return;
    _pager.animateToPage(
      i,
      duration: Motion.channelTap,
      curve: Curves.easeInOut,
    );
  }

  // ---- scrolling ----

  void _onScroll() {
    final tab = _scroll[_active];
    if (tab != null && tab.hasClients) {
      _over.value = math.max(0, -tab.position.pixels);
    }
    if (!_outer.hasClients) return;
    final p = _outer.position;
    final h = p.maxScrollExtent;
    final off = p.pixels;
    _barT.value = ((off - h * 0.5) / 60).clamp(0.0, 1.0);
    final bottom = _followBottom();
    _pill.value = bottom != null && off >= bottom - 4;
  }

  /// Bottom of the big follow button inside the header.
  double? _followBottom() {
    final f = _followKey.currentContext?.findRenderObject();
    final h = _headerKey.currentContext?.findRenderObject();
    if (f is! RenderBox || h is! RenderBox || !f.attached || !h.attached) {
      return null;
    }
    return f.localToGlobal(Offset(0, f.size.height), ancestor: h).dy;
  }

  // ---- 刚刚看过 ----

  void _findTarget() {
    final id = widget.fromIllustId;
    if (id == null || _targetKind != null) return;
    for (final k in const [_Kind.illust, _Kind.manga]) {
      final f = _feeds[k];
      if (f != null && f.items.any((w) => w is IllustWork && w.id == id)) {
        setState(() => _targetKind = k);
        _maybeAutoReveal();
        return;
      }
    }
  }

  Illust? _target(_Kind k) {
    final id = widget.fromIllustId;
    final f = _feeds[k];
    if (id == null || f == null) return null;
    for (final w in f.items) {
      if (w is IllustWork && w.id == id) return w.illust;
    }
    return null;
  }

  /// Once, after the push: if the work is in the open tab, scroll just
  /// enough to show it (§14). Otherwise the chip offers it.
  void _maybeAutoReveal() {
    final k = _targetKind;
    if (_autoTried || k == null || _seen) return;
    if (k != _active) {
      setState(() => _chipAllowed = true);
      return;
    }
    _autoTried = true;
    final wait =
        Motion.pushPage + const Duration(milliseconds: 80) - _opened.elapsed;
    Future.delayed(wait.isNegative ? Duration.zero : wait, () async {
      if (!mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await _reveal(k);
      if (mounted && !_seen) setState(() => _chipAllowed = true);
    });
  }

  void _onSeen(bool visible) {
    if (!visible || _seen || !mounted) return;
    setState(() => _seen = true);
  }

  Future<void> _tapChip() async {
    final k = _targetKind;
    if (k == null) return;
    final i = _kinds.indexOf(k);
    if (i < 0) return;
    if (_active != k && _pager.hasClients) {
      await _pager.animateToPage(
        i,
        duration: Motion.channelTap,
        curve: Curves.easeInOut,
      );
      _setActive(k);
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) await _reveal(k);
  }

  /// Scrolls the least that shows the target card whole, below the pinned
  /// tab row. Works in the nested scroll's total offset U = outer + inner.
  Future<void> _reveal(_Kind k) async {
    final tab = _scroll[k];
    final illust = _target(k);
    final wf = _waterfallKeys[k]!.currentContext?.findRenderObject();
    if (tab == null || !tab.hasClients || !_outer.hasClients) return;
    if (illust == null || wf is! RenderBox || !wf.hasSize) return;
    final outer = _outer.position;
    final inner = tab.position;
    final h = outer.maxScrollExtent;
    final u0 = outer.pixels + inner.pixels;

    double top, height;
    final card = CardFinder(_waterfallKeys[k]!, illust.id).box();
    final exact = card != null;
    if (card != null) {
      top = card.localToGlobal(Offset.zero, ancestor: wf).dy + inner.pixels;
      height = card.size.height;
    } else {
      final est = _estimate(k, illust.id, wf.size.width);
      if (est == null) return;
      (top, height) = est;
    }

    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final visibleBottom = outer.viewportDimension - bottomPad - 16;
    final lo = h + top + height - visibleBottom;
    final hi = h + top - (_tabsHeight + 8);
    var u = u0;
    if (u0 < lo) u = math.min(lo, hi);
    if (u0 > hi) u = hi;
    u = u.clamp(0.0, h + inner.maxScrollExtent);
    if ((u - u0).abs() < 1) return;

    const curve = Curves.easeOutCubic;
    final duration = Duration(milliseconds: exact ? 350 : 420);
    if (u <= h) {
      await _outer.animateTo(u, duration: duration, curve: curve);
    } else {
      await tab.animateTo(u - h, duration: duration, curve: curve);
    }
    // A guessed place: settle on the real card once it is built.
    if (!exact && mounted) {
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && CardFinder(_waterfallKeys[k]!, illust.id).box() != null) {
        await _reveal(k);
      }
    }
  }

  /// Where the card should be in the waterfall's content, from the same
  /// masonry rule (each card goes to the shortest column).
  (double, double)? _estimate(_Kind k, int id, double width) {
    final items = _feeds[k]?.items ?? const <Work>[];
    final wc = WindowClass.of(context);
    final gap = wc.gap;
    final w = math.min(width, maxContentWidth);
    final cols = columnsFor(w - gap * 2, wc);
    final cardW = (w - gap * 2 - gap * (cols - 1)) / cols;
    final heights = List<double>.filled(cols, 0);
    for (final work in items) {
      var c = 0;
      for (var j = 1; j < cols; j++) {
        if (heights[j] < heights[c]) c = j;
      }
      final (aspect, textH) = switch (work) {
        IllustWork(:final illust) => (
          cardAspect(illust),
          IllustCard.textHeight(Settings.instance.illustCardText.value),
        ),
        NovelWork(:final novel) => (novelAspect(novel), Sizes.cardTextHeight),
      };
      final cardH = cardW * aspect + textH;
      if (work is IllustWork && work.id == id) {
        return (_tabsHeight + gap + heights[c], cardH);
      }
      heights[c] += cardH + gap;
    }
    return null;
  }

  // ---- actions ----

  bool get _isSelf => Session.instance.account?.userId == _id;

  String get _url => 'https://www.pixiv.net/users/$_id';

  void _more() {
    showActionMenu(
      context,
      title: _author.name,
      items: [
        ActionItem(l10n.copyLink, () async {
          await Clipboard.setData(ClipboardData(text: _url));
          showToast(l10n.linkCopied);
        }, icon: Icons.link_rounded),
        ActionItem(
          l10n.openInBrowser,
          () => openInBrowser(_url),
          icon: Icons.open_in_browser_rounded,
        ),
        if (!_isSelf)
          if (Blocked.instance.hasAuthor(_id))
            ActionItem(l10n.unblockThing(l10n.authorNamed(_author.name)), () {
              Blocked.instance.unblockAuthor(_id);
              showToast(l10n.unblocked);
            }, icon: Icons.check_rounded)
          else
            ActionItem(l10n.blockThing(l10n.authorNamed(_author.name)), () {
              Blocked.instance.blockAuthor(_author);
              showToast(l10n.blockedToast);
            }, icon: Icons.person_off_outlined),
      ],
    );
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final barH = mq.padding.top + _barHeight;
    return Scaffold(
      backgroundColor: Palette.feed(context),
      body: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(top: barH),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: NestedScrollView(
                controller: _outer,
                physics: pixAlwaysScroll,
                clipBehavior: Clip.none,
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(child: _header(barH)),
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: SliverPersistentHeader(
                      pinned: true,
                      delegate: _TabsDelegate(_tabs()),
                    ),
                  ),
                ],
                body: Builder(builder: _body),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _TopBar(
              height: barH,
              author: _author,
              t: _barT,
              pill: _pill,
              showFollow: !_isSelf,
              onMore: _more,
              playFeed: _playFeed,
            ),
          ),
          _chip(mq.padding.bottom),
        ],
      ),
    );
  }

  Widget _header(double barH) {
    return ValueListenableBuilder<double>(
      valueListenable: _over,
      builder: (context, over, child) => Transform.translate(
        offset: Offset(0, over),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The band reaches up under the bar and stretches on overscroll.
            Positioned(
              top: -barH - over,
              left: 0,
              right: 0,
              bottom: 0,
              child: _Band(
                avatar: _author.avatar,
                background: _detail?.background ?? '',
              ),
            ),
            child!,
          ],
        ),
      ),
      child: Theme(
        data: _dark,
        child: Column(
          key: _headerKey,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _HeaderContent(
                  author: _author,
                  detail: _detail,
                  error: _error,
                  onRetry: _load,
                  follow: _isSelf
                      ? null
                      : KeyedSubtree(
                          key: _followKey,
                          child: FollowButton(author: _author, height: 32),
                        ),
                ),
              ),
            ),
            Container(
              height: _lip,
              decoration: BoxDecoration(
                color: Palette.card(context),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(_lip),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs() {
    return ValueListenableBuilder<double>(
      valueListenable: _over,
      builder: (context, over, child) =>
          Transform.translate(offset: Offset(0, over), child: child),
      child: Builder(
        builder: (context) => DecoratedBox(
          decoration: BoxDecoration(
            color: Palette.card(context),
            border: Border(
              bottom: BorderSide(color: Palette.divider(context), width: 0.5),
            ),
          ),
          child: PagerTabBar(
            labels: [for (final k in _kinds) k.label],
            pager: _pager,
            onTap: _tapTab,
            height: _tabsHeight,
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final inner = PrimaryScrollController.of(context);
    final mq = MediaQuery.of(context);
    final screen = Rect.fromLTRB(
      0,
      0,
      mq.size.width,
      mq.size.height - mq.padding.bottom,
    );
    return TabPager(
      controller: _pager,
      itemCount: _kinds.length,
      onPageChanged: _onPageChanged,
      findChildIndex: (key) {
        if (key is! ValueKey<_Kind>) return null;
        final i = _kinds.indexOf(key.value);
        return i < 0 ? null : i;
      },
      itemBuilder: (context, i) {
        if (i >= _kinds.length) return null;
        final k = _kinds[i];
        final feed = _feed(k);
        final scroll = _tabScroll(k, inner);
        return _TabPage(
          key: ValueKey(k),
          waterfall: Waterfall(
            key: _waterfallKeys[k],
            feed: feed,
            heroPrefix: 'author/$_id/${k.name}',
            controller: scroll,
            topPadding: _tabsHeight,
            bottomPadding: mq.padding.bottom,
            refreshable: false,
            novelList: k == _Kind.novel,
          ),
          marker:
              widget.fromIllustId == null ||
                  !(k == _Kind.illust || k == _Kind.manga)
              ? null
              : ListenableBuilder(
                  listenable: feed,
                  builder: (context, _) {
                    final illust = _target(k);
                    if (illust == null) return const SizedBox.shrink();
                    return RepaintBoundary(
                      child: SeenMarker(
                        finder: CardFinder(_waterfallKeys[k]!, illust.id),
                        imageAspect: cardAspect(illust),
                        repaint: Listenable.merge([
                          _pager,
                          _outer,
                          scroll,
                          feed,
                        ]),
                        hiddenTop: _tabsHeight,
                        screen: screen,
                        onVisible: _onSeen,
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Widget _chip(double bottomPad) {
    final show = _chipAllowed && _targetKind != null && !_seen;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottomPad + 24,
      child: Center(
        child: IgnorePointer(
          ignoring: !show,
          child: AnimatedSlide(
            offset: show ? Offset.zero : const Offset(0, 0.4),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: show ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: GestureDetector(
                onTap: _tapChip,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.card(context),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x22000000),
                        blurRadius: 12,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SeenTag(),
                      const SizedBox(width: 8),
                      Text(
                        _targetKind == null || _targetKind == _active
                            ? l10n.findIt
                            : l10n.inKind(_targetKind!.label),
                        style: TextStyle(
                          fontSize: 13,
                          color: Palette.text(context, 0),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Palette.text(context, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  _TabsDelegate(this.child);
  final Widget child;

  @override
  double get minExtent => _tabsHeight;

  @override
  double get maxExtent => _tabsHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      child;

  @override
  bool shouldRebuild(_TabsDelegate old) => old.child != child;
}

/// One tab: the waterfall stays alive while other tabs are shown.
class _TabPage extends StatefulWidget {
  const _TabPage({super.key, required this.waterfall, this.marker});
  final Widget waterfall;
  final Widget? marker;

  @override
  State<_TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<_TabPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final marker = widget.marker;
    if (marker == null) return widget.waterfall;
    return Stack(
      children: [
        Positioned.fill(child: widget.waterfall),
        Positioned.fill(child: IgnorePointer(child: marker)),
      ],
    );
  }
}

/// Dark band behind the header: the profile background if there is one,
/// otherwise the avatar blurred into a wash.
class _Band extends StatelessWidget {
  const _Band({required this.avatar, required this.background});
  final String avatar;
  final String background;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: _bandColor),
          if (background.isEmpty && avatar.isNotEmpty)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Opacity(
                opacity: 0.7,
                child: Image(
                  image: ResizeImage(thumbImage(avatar), width: 64),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          if (background.isNotEmpty)
            NetImage(thumbImage(background), placeholder: _bandColor),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x33000000),
                  Color(0x99000000),
                ],
                stops: [0, 0.4, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderContent extends StatelessWidget {
  const _HeaderContent({
    required this.author,
    required this.detail,
    required this.error,
    required this.onRetry,
    required this.follow,
  });

  final Author author;
  final UserDetail? detail;
  final Object? error;
  final VoidCallback onRetry;
  final Widget? follow;

  static const _white = Colors.white;
  static final _dim = Colors.white.withValues(alpha: 0.6);

  @override
  Widget build(BuildContext context) {
    final d = detail;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(url: author.avatar, size: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      author.account.isNotEmpty
                          ? '@${author.account}'
                          : 'ID ${author.id}',
                      style: TextStyle(color: _dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: double.infinity,
              child: d != null
                  ? _About(detail: d)
                  : error != null
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onRetry,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          l10n.profileNotLoaded,
                          style: TextStyle(color: _dim, fontSize: 13),
                        ),
                      ),
                    )
                  : const _AboutSkeleton(),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(
                value: d == null ? '–' : compactCount(d.totalFollowUsers),
                label: l10n.statFollowing,
              ),
              const SizedBox(width: 18),
              _Stat(
                value: d == null
                    ? '–'
                    : compactCount(
                        d.totalIllusts + d.totalManga + d.totalNovels,
                      ),
                label: l10n.statWorks,
              ),
              if (d != null && d.totalBookmarks > 0) ...[
                const SizedBox(width: 18),
                _Stat(
                  value: compactCount(d.totalBookmarks),
                  label: l10n.bookmarksTab,
                ),
              ],
              const Spacer(),
              ?follow,
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: tabular,
            ),
          ),
          TextSpan(
            text: ' $label',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bio (3 lines, tap to open up) and links.
class _About extends StatefulWidget {
  const _About({required this.detail});
  final UserDetail detail;

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  bool _open = false;

  static String _host(String url) {
    final u = Uri.tryParse(url);
    final h = u?.host ?? '';
    return h.isEmpty ? url : h.replaceFirst(RegExp(r'^www\.'), '');
  }

  static String _twitter(String url) {
    final u = Uri.tryParse(url);
    final seg = u?.pathSegments.where((s) => s.isNotEmpty).toList() ?? const [];
    return seg.isEmpty ? 'X' : '@${seg.first}';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detail;
    final bio = plainText(d.comment).trim();
    final style = TextStyle(
      color: Colors.white.withValues(alpha: 0.82),
      fontSize: 13,
      height: 1.5,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bio.isEmpty)
          Text(
            l10n.noBio,
            style: style.copyWith(color: Colors.white.withValues(alpha: 0.4)),
          )
        else
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _open = !_open),
            child: Text(
              bio,
              maxLines: _open ? null : 3,
              overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
              style: style,
            ),
          ),
        if (d.webpage.isNotEmpty || d.twitter.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (d.webpage.isNotEmpty)
                _LinkChip(
                  icon: Icons.link_rounded,
                  label: _host(d.webpage),
                  onTap: () => openInBrowser(d.webpage),
                ),
              if (d.twitter.isNotEmpty)
                _LinkChip(
                  icon: Icons.alternate_email_rounded,
                  label: _twitter(d.twitter),
                  onTap: () => openInBrowser(d.twitter),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = Colors.white.withValues(alpha: 0.82);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 200),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fixed-height stand-in for the bio while the profile loads.
class _AboutSkeleton extends StatelessWidget {
  const _AboutSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double f) => FractionallySizedBox(
      widthFactor: f,
      alignment: Alignment.centerLeft,
      child: Container(
        height: 10,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [bar(0.7), const SizedBox(height: 9), bar(0.45)],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.size, this.border = true});
  final String url;
  final double size;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final inner = url.isEmpty
        ? ColoredBox(
            color: Colors.white.withValues(alpha: 0.15),
            child: Icon(
              Icons.person_rounded,
              size: size * 0.6,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          )
        : NetImage(thumbImage(url), width: size, height: size);
    return Container(
      width: size,
      height: size,
      decoration: border
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 2,
              ),
            )
          : null,
      child: ClipOval(child: SizedBox.expand(child: inner)),
    );
  }
}

/// The bar over the page: transparent on the band, turning solid with the
/// mini avatar and name as the header scrolls away (§14).
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.height,
    required this.author,
    required this.t,
    required this.pill,
    required this.showFollow,
    required this.onMore,
    required this.playFeed,
  });

  final double height;
  final Author author;
  final ValueListenable<double> t;
  final ValueListenable<bool> pill;
  final bool showFollow;
  final VoidCallback onMore;
  final ValueListenable<Feed<Work>?> playFeed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: t,
      builder: (context, t, _) {
        final fg = Color.lerp(Colors.white, Palette.text(context, 0), t)!;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: !dark && t > 0.5
              ? SystemUiOverlayStyle.dark
              : SystemUiOverlayStyle.light,
          child: Container(
            height: height,
            padding: EdgeInsets.only(top: top),
            color: Palette.card(context).withValues(alpha: t),
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.back,
                  onPressed: () => Navigator.maybePop(context),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: fg,
                  ),
                ),
                Expanded(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: t,
                      child: Row(
                        children: [
                          _Avatar(url: author.avatar, size: 26, border: false),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              author.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (showFollow)
                  ValueListenableBuilder<bool>(
                    valueListenable: pill,
                    builder: (context, on, child) => IgnorePointer(
                      ignoring: !on,
                      child: AnimatedOpacity(
                        opacity: on ? 1 : 0,
                        duration: const Duration(milliseconds: 100),
                        child: child,
                      ),
                    ),
                    child: FollowButton(author: author, height: 26),
                  ),
                ValueListenableBuilder<Feed<Work>?>(
                  valueListenable: playFeed,
                  builder: (context, feed, _) =>
                      PlayFeedButton(feed: feed, size: 22, color: fg),
                ),
                IconButton(
                  tooltip: l10n.more,
                  onPressed: onMore,
                  icon: Icon(Icons.more_horiz_rounded, size: 22, color: fg),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
