import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/layout.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../author/author_page.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart';
import '../image/pixiv_image.dart';
import '../player/play_button.dart';
import '../state/history.dart';
import '../state/session.dart';
import '../widgets/format.dart';
import 'login_page.dart';
import 'settings_page.dart';
import 'ui.dart';
import '../l10n/l10n.dart';

/// The 我的 tab. Kept alive in the shell's IndexedStack, so it reacts to
/// sign-in / sign-out and to being shown again rather than being rebuilt.
///
/// Layout: a fixed 44 bar (gear on the right), a profile header (or a
/// sign-in card) that slides away as the list scrolls, the section tabs that
/// stick under the bar, and one waterfall per section in a horizontal pager.
/// The header floats over the waterfalls (their `topPadding` leaves room for
/// it), so scrolling never re-lays out the grid; drags that start on the
/// header still scroll the list.
class MePage extends StatefulWidget {
  const MePage({super.key});

  /// Re-tapping the 我的 tab: the current section scrolls back to the top.
  static void scrollToTop() => _MeViewState._active?._scrollToTop();

  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  @override
  void initState() {
    super.initState();
    Session.instance.addListener(_sessionChanged);
  }

  @override
  void dispose() {
    Session.instance.removeListener(_sessionChanged);
    super.dispose();
  }

  void _sessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    // A new view per sign-in: fresh feeds, controllers and header.
    return _MeView(key: ValueKey(s.generation), account: s.account);
  }
}

enum _Kind {
  illusts('me/bm'),
  novels('me/nbm'),
  illustHistory('me/hist'),
  novelHistory('me/nhist');

  const _Kind(this.heroPrefix);
  final String heroPrefix;

  String get label => switch (this) {
    illusts => l10n.illustBookmarks,
    novels => l10n.novelBookmarks,
    illustHistory => l10n.illustHistory,
    novelHistory => l10n.novelHistory,
  };

  bool get isHistory => this == illustHistory || this == novelHistory;

  /// Novels are listed in rows, everything else in the waterfall.
  bool get novelList => this == novels || this == novelHistory;
}

class _MeView extends StatefulWidget {
  const _MeView({super.key, required this.account});
  final Account? account;

  @override
  State<_MeView> createState() => _MeViewState();
}

class _MeViewState extends State<_MeView> {
  static _MeViewState? _active;

  static const _barHeight = 44.0;
  static const _tabsHeight = 44.0;

  /// Re-check bookmarks at most this often when the tab is shown again.
  static const _softRefreshEvery = Duration(seconds: 20);
  static const _detailEvery = Duration(minutes: 5);

  late final List<_Kind> _kinds;
  late final List<Feed<Work>> _feeds;
  late final List<_PagedController> _controllers;
  final _pager = PageController();
  int _current = 0;

  /// What ▶ in the top bar plays: the illustration tabs.
  final _playFeed = ValueNotifier<Feed<Work>?>(null);

  /// How far the header has slid up (0 … [_collapse]).
  final _shift = ValueNotifier<double>(0);

  /// Measured height of the header part that slides away.
  late double _collapse;

  final _illustHistory = _HistoryFeed((w) => w is IllustWork);
  final _novelHistory = _HistoryFeed((w) => w is NovelWork);
  bool _historyDirty = false;

  UserDetail? _detail;
  DateTime? _detailAt;
  bool _visible = true;
  final _softAt = <_Kind, DateTime>{};

  /// Bookmark sections showing private bookmarks, and the feed each section
  /// is not showing.
  final _private = <_Kind>{};
  final _aside = <_Kind, Feed<Work>>{};

  bool get _signedIn => widget.account != null;

  @override
  void initState() {
    super.initState();
    _active = this;
    _kinds = _signedIn
        ? const [
            _Kind.illusts,
            _Kind.novels,
            _Kind.illustHistory,
            _Kind.novelHistory,
          ]
        : const [_Kind.illustHistory, _Kind.novelHistory];
    _feeds = [for (final k in _kinds) _createFeed(k)];
    _controllers = [
      for (var i = 0; i < _kinds.length; i++)
        _PagedController(() => _shift.value)..addListener(_recompute),
    ];
    _pager.addListener(_recompute);
    _syncPlayFeed();
    _collapse = _signedIn ? 106 : 112;
    History.instance.items.addListener(_onHistory);
    _loadDetail();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final v = Visibility.of(context);
    if (v != _visible) {
      _visible = v;
      if (v) _onShown();
    }
  }

  @override
  void dispose() {
    if (_active == this) _active = null;
    History.instance.items.removeListener(_onHistory);
    _pager.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in [..._feeds, ..._aside.values]) {
      f.dispose();
    }
    _shift.dispose();
    _playFeed.dispose();
    super.dispose();
  }

  void _syncPlayFeed() {
    final k = _kinds[_current];
    _playFeed.value = k == _Kind.illusts || k == _Kind.illustHistory
        ? _feeds[_current]
        : null;
  }

  Feed<Work> _createFeed(_Kind k) {
    final uid = widget.account?.userId ?? 0;
    final public = !_private.contains(k);
    return switch (k) {
      // The user's own bookmarks show everything, AI setting or not.
      _Kind.illusts => illustFeed(
        (n) =>
            Session.instance.source.userBookmarks(uid, next: n, public: public),
        filterAi: false,
      ),
      _Kind.novels => novelFeed(
        (n) => Session.instance.source.userNovelBookmarks(
          uid,
          next: n,
          public: public,
        ),
        filterAi: false,
      ),
      _Kind.illustHistory => _illustHistory,
      _Kind.novelHistory => _novelHistory,
    };
  }

  // --- data ---------------------------------------------------------------

  Future<void> _loadDetail() async {
    final a = widget.account;
    if (a == null) return;
    _detailAt = DateTime.now();
    try {
      final d = await Session.instance.source.user(a.userId);
      if (mounted) setState(() => _detail = d);
    } catch (_) {
      // Counts are optional; the header works without them.
    }
  }

  /// The history list changed. Applied at once unless the history section
  /// is on screen: reordering cards under the user (and under a detail page
  /// that will fly back to its card) would be jarring. Then it waits until
  /// the tab or section is shown again.
  void _onHistory() {
    final onScreen = _visible && _kinds[_current].isHistory;
    if (onScreen && History.instance.items.value.isNotEmpty) {
      _historyDirty = true;
    } else {
      _historyDirty = false;
      _syncHistory();
    }
  }

  void _syncHistory() {
    _illustHistory.sync();
    _novelHistory.sync();
  }

  void _applyHistory() {
    if (!_historyDirty) return;
    _historyDirty = false;
    _syncHistory();
  }

  void _onShown() {
    _applyHistory();
    final at = _detailAt;
    if (_signedIn &&
        (at == null || DateTime.now().difference(at) > _detailEvery)) {
      _loadDetail();
    }
    for (var i = 0; i < _kinds.length; i++) {
      if (!_kinds[i].isHistory) _softRefresh(i);
    }
  }

  /// Bookmarks may have changed while the user was on another tab. Load the
  /// first page in the background and swap it in only if it differs, and
  /// only while the list is near its top: no spinner, no jump.
  Future<void> _softRefresh(int i) async {
    final kind = _kinds[i];
    final old = _feeds[i];
    final last = _softAt[kind];
    if (!old.loaded || old.loading) return;
    if (last != null && DateTime.now().difference(last) < _softRefreshEvery) {
      return;
    }
    if (!_nearTop(i)) return;
    _softAt[kind] = DateTime.now();
    final fresh = _createFeed(kind);
    await fresh.refresh();
    final keep =
        mounted &&
        identical(_feeds[i], old) &&
        fresh.loaded &&
        fresh.error == null &&
        _nearTop(i) &&
        !_sameHead(old.items, fresh.items);
    if (!keep) {
      fresh.dispose();
      return;
    }
    setState(() => _feeds[i] = fresh);
    _syncPlayFeed();
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// 公开 / 私密 above a bookmark list. Each keeps what it has loaded.
  void _showPrivate(int i, bool private) {
    final kind = _kinds[i];
    if (_private.contains(kind) == private) return;
    HapticFeedback.selectionClick();
    private ? _private.add(kind) : _private.remove(kind);
    final next = _aside.remove(kind) ?? _createFeed(kind);
    _aside[kind] = _feeds[i];
    setState(() => _feeds[i] = next);
    _syncPlayFeed();
    _softAt.remove(kind);
    _softRefresh(i);
  }

  bool _nearTop(int i) {
    final c = _controllers[i];
    if (!c.hasClients) return true;
    final p = c.position;
    return p.pixels <= p.viewportDimension * 0.5;
  }

  static bool _sameHead(List<Work> a, List<Work> b) {
    final n = math.min(20, math.min(a.length, b.length));
    if (a.isEmpty != b.isEmpty) return false;
    for (var k = 0; k < n; k++) {
      if (a[k].id != b[k].id || a[k].runtimeType != b[k].runtimeType) {
        return false;
      }
    }
    return true;
  }

  // --- header position ----------------------------------------------------

  double _shiftOf(int i) {
    final c = _controllers[i];
    if (!c.hasClients) return _shift.value;
    return c.offset.clamp(0.0, _collapse);
  }

  double get _page {
    if (_pager.hasClients && _pager.position.haveDimensions) {
      return _pager.page ?? _current.toDouble();
    }
    return _current.toDouble();
  }

  /// Follows the current list; while swiping between sections it blends
  /// the two lists' positions so the header never jumps.
  void _recompute() {
    final page = _page.clamp(0.0, (_kinds.length - 1).toDouble()).toDouble();
    final a = page.floor();
    final b = page.ceil();
    final s = a == b
        ? _shiftOf(a)
        : lerpDouble(_shiftOf(a), _shiftOf(b), page - a)!;
    _shift.value = s;
  }

  /// Before a sideways swipe: lists still showing part of the header are
  /// moved to the current header position, so the header stays put. Lists
  /// scrolled deeper keep their place.
  void _alignOthers() {
    final s = _shiftOf(_current);
    for (var i = 0; i < _controllers.length; i++) {
      if (i == _current) continue;
      final c = _controllers[i];
      if (!c.hasClients) continue;
      final p = c.position;
      if (p.pixels >= _collapse) continue;
      final target = s
          .clamp(
            p.minScrollExtent,
            math.max(p.minScrollExtent, p.maxScrollExtent),
          )
          .toDouble();
      if ((p.pixels - target).abs() > 0.5) p.jumpTo(target);
    }
  }

  bool _onPagerNotification(ScrollNotification n) {
    if (n.depth == 0 &&
        n.metrics.axis == Axis.horizontal &&
        n is ScrollStartNotification) {
      _alignOthers();
    }
    return false;
  }

  void _onPageChanged(int i) {
    _current = i;
    _syncPlayFeed();
    if (_kinds[i].isHistory) _applyHistory();
  }

  void _onTabTap(int i) {
    if (i == _current && (!_pager.hasClients || (_page - i).abs() < 0.01)) {
      _scrollToTop();
      return;
    }
    _alignOthers();
    _pager.animateToPage(
      i,
      duration: Motion.channelTap,
      curve: Curves.easeInOut,
    );
  }

  void _scrollToTop() {
    final c = _controllers[_current];
    if (!c.hasClients) return;
    final p = c.position;
    if (p.pixels > p.viewportDimension * 2) p.jumpTo(p.viewportDimension);
    p.animateTo(0, duration: Motion.scrollToTop, curve: Curves.easeOutCubic);
  }

  void _onHeaderHeight(double h) {
    if ((h - _collapse).abs() < 0.5) return;
    setState(() => _collapse = h);
    _recompute();
  }

  // --- actions ------------------------------------------------------------

  void _openSettings() => pushPage<void>(context, (_) => const SettingsPage());

  void _openMyPage() {
    final a = widget.account;
    if (a == null) return;
    final author =
        _detail?.author ??
        Author(
          id: a.userId,
          name: a.name,
          account: a.account,
          avatar: a.avatar,
        );
    pushPage<void>(context, (_) => AuthorPage(author: author));
  }

  // --- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top;
    final bottom = mq.padding.bottom;
    final width = mq.size.width;
    final side = (width - math.min(width, maxContentWidth)) / 2;
    final hPad = side + Sizes.pageMargin;
    final barH = top + _barHeight;
    final listTop = _barHeight + _collapse + _tabsHeight;
    final bg = Palette.feed(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Material(
        color: bg,
        child: Stack(
          children: [
            // Lists. Status bar inset is added to their top padding here, so
            // the waterfall itself sees no top inset.
            Positioned.fill(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onPagerNotification,
                  child: PageView(
                    controller: _pager,
                    physics: const SpringPagePhysics(),
                    // The spring physics pick the target page; PageView's own snapping
                    // would wrap them and override that choice.
                    pageSnapping: false,
                    allowImplicitScrolling: true,
                    onPageChanged: _onPageChanged,
                    children: [
                      for (var i = 0; i < _kinds.length; i++)
                        _KeepAlive(
                          child: Waterfall(
                            feed: _feeds[i],
                            heroPrefix: _kinds[i].heroPrefix,
                            controller: _controllers[i],
                            topPadding: top + listTop,
                            bottomPadding: bottom,
                            refreshable: !_kinds[i].isHistory,
                            novelList: _kinds[i].novelList,
                            onNeedLogin: () => openLogin(context),
                            header: _kinds[i].isHistory
                                ? null
                                : _PrivacySwitch(
                                    private: _private.contains(_kinds[i]),
                                    onChanged: (v) => _showPrivate(i, v),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            // Header and tabs, sliding up together until the tabs reach
            // the bar.
            Positioned(
              top: barH,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<double>(
                valueListenable: _shift,
                builder: (context, s, child) =>
                    Transform.translate(offset: Offset(0, -s), child: child),
                child: RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeaderBox(
                        onHeight: _onHeaderHeight,
                        child: _signedIn
                            ? _Profile(
                                account: widget.account!,
                                detail: _detail,
                                hPad: hPad,
                                onTap: _openMyPage,
                              )
                            : _SignInCard(hPad: hPad),
                      ),
                      ColoredBox(
                        color: bg,
                        child: _SectionTabs(
                          labels: [for (final k in _kinds) k.label],
                          pager: _pager,
                          current: _current,
                          onTap: _onTabTap,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Fixed bar over everything.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: barH,
              child: ColoredBox(
                color: bg,
                child: Padding(
                  padding: EdgeInsets.only(top: top),
                  child: _TopBar(
                    shift: _shift,
                    collapse: _collapse,
                    hPad: hPad,
                    account: widget.account,
                    onSettings: _openSettings,
                    playFeed: _playFeed,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 公开 | 私密, small, at the top of a bookmark list.
class _PrivacySwitch extends StatelessWidget {
  const _PrivacySwitch({required this.private, required this.onChanged});
  final bool private;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget pill(bool value, String label, IconData icon) {
      final on = value == private;
      final color = Palette.text(context, on ? 0 : 2);
      return Semantics(
        button: true,
        selected: on,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Palette.card(context).withValues(alpha: on ? 1 : 0),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 14, color: color),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Sizes.pageMargin),
      child: Row(
        children: [
          pill(false, l10n.publicOnes, Icons.public_rounded),
          const SizedBox(width: 4),
          pill(true, l10n.privateOnes, Icons.lock_outline_rounded),
        ],
      ),
    );
  }
}

/// One kind of history (illustrations or novels) as a feed: one page,
/// synced from [History] when the 我的 view decides it is safe to reorder.
class _HistoryFeed extends Feed<Work> {
  _HistoryFeed(this.keep) : super((_) async => PageOf<Work>(_pick(keep))) {
    items = _pick(keep);
    loaded = true;
  }

  final bool Function(Work) keep;

  static List<Work> _pick(bool Function(Work) keep) =>
      History.instance.items.value.where(keep).toList(growable: false);

  void sync() {
    items = _pick(keep);
    notifyListeners();
  }

  @override
  bool get hasMore => false;

  @override
  Future<void> refresh() async => sync();

  @override
  Future<void> loadMore() async {}

  @override
  Future<void> retry() async => sync();
}

/// A list controller whose first position starts where the header is, so a
/// section opened for the first time lines up with the others.
class _PagedController extends ScrollController {
  _PagedController(this._initial) : super(keepScrollOffset: false);
  final double Function() _initial;

  @override
  double get initialScrollOffset => _initial();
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

/// Reports its child's height, and lets touches through to the list below
/// as well: taps reach the header's buttons, drags scroll the list.
class _HeaderBox extends SingleChildRenderObjectWidget {
  const _HeaderBox({required this.onHeight, required super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeaderBox(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderHeaderBox r) =>
      r.onHeight = onHeight;
}

class _RenderHeaderBox extends RenderProxyBox {
  _RenderHeaderBox(this.onHeight);
  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _reported) {
      _reported = h;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    super.hitTest(result, position: position);
    // Not "hit": the stack keeps testing the list underneath.
    return false;
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.shift,
    required this.collapse,
    required this.hPad,
    required this.account,
    required this.onSettings,
    required this.playFeed,
  });

  final ValueListenable<double> shift;
  final double collapse;
  final double hPad;
  final Account? account;
  final VoidCallback onSettings;
  final ValueListenable<Feed<Work>?> playFeed;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final title = a == null
        ? Text(
            l10n.tabMe,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Avatar(url: a.avatar, size: 26),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Palette.text(context, 0),
                  ),
                ),
              ),
            ],
          );
    return Row(
      children: [
        SizedBox(width: hPad),
        Expanded(
          child: ValueListenableBuilder<double>(
            valueListenable: shift,
            builder: (context, s, child) {
              // Fades in over the last 40 % of the collapse.
              final t = collapse <= 0
                  ? 0.0
                  : ((s - collapse * 0.6) / (collapse * 0.4)).clamp(0.0, 1.0);
              return Opacity(opacity: t, child: t == 0 ? null : child);
            },
            child: Align(alignment: Alignment.centerLeft, child: title),
          ),
        ),
        ValueListenableBuilder<Feed<Work>?>(
          valueListenable: playFeed,
          builder: (context, feed, _) => PlayFeedButton(
            feed: feed,
            builder: (onPressed) => BarIconButton(
              icon: Icons.play_circle_outline_rounded,
              semanticLabel: l10n.play,
              onTap: onPressed,
            ),
          ),
        ),
        BarIconButton(
          icon: Icons.settings_outlined,
          semanticLabel: l10n.settings,
          onTap: onSettings,
        ),
        SizedBox(width: math.max(4, hPad - 12)),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.size});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: url.isEmpty
            ? ColoredBox(
                color: Palette.skeletonOf(context),
                child: Icon(
                  Icons.person_rounded,
                  size: size * 0.6,
                  color: Palette.text(context, 3),
                ),
              )
            : NetImage(thumbImage(url)),
      ),
    );
  }
}

class _Profile extends StatelessWidget {
  const _Profile({
    required this.account,
    required this.detail,
    required this.hPad,
    required this.onTap,
  });

  final Account account;
  final UserDetail? detail;
  final double hPad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = account;
    final d = detail;
    final avatar = a.avatar.isNotEmpty ? a.avatar : (d?.author.avatar ?? '');
    final name = a.name.isNotEmpty ? a.name : (d?.author.name ?? '');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(hPad, 6, hPad - 4, 18),
        child: Row(
          children: [
            _Avatar(url: avatar, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Palette.text(context, 0),
                          ),
                        ),
                      ),
                      if (a.isPremium) ...[
                        const SizedBox(width: 6),
                        const _Badge('Premium'),
                      ],
                    ],
                  ),
                  if (a.account.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '@${a.account}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Palette.text(context, 2),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _Count(
                        value: d?.totalFollowUsers,
                        label: l10n.statFollowing,
                      ),
                      const SizedBox(width: 18),
                      _Count(
                        value: d?.totalBookmarks,
                        label: l10n.publicBookmarks,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: Palette.text(context, 3),
            ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});
  final int? value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value == null ? '-' : compactCount(value),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
              fontFeatures: tabular,
            ),
          ),
          TextSpan(
            text: ' $label',
            style: TextStyle(fontSize: 12, color: Palette.text(context, 2)),
          ),
        ],
      ),
      maxLines: 1,
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFC53D).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Color(0xFFC98A00),
          height: 1.3,
        ),
      ),
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard({required this.hPad});
  final double hPad;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(
          color: Palette.card(context),
          borderRadius: BorderRadius.circular(Sizes.radius),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.loginPixiv,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Palette.text(context, 0),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.loginPitch,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Palette.text(context, 2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            PillButton(
              label: l10n.login,
              height: 36,
              fontSize: 15,
              horizontalPadding: 22,
              onPressed: () => openLogin(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Section names with the stretching indicator (§6): the indicator follows
/// the pager, and stretches to 1.6× half way between two sections.
class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.labels,
    required this.pager,
    required this.current,
    required this.onTap,
  });

  final List<String> labels;
  final PageController pager;
  final int current;
  final ValueChanged<int> onTap;

  static const _minTabWidth = 88.0;
  static const _indicator = 18.0;

  /// 88 pt per section; longer labels (English) widen all of them evenly,
  /// with 10 pt either side of the widest.
  double _width(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .merge(const TextStyle(fontSize: 15, fontWeight: FontWeight.w600));
    var widest = 0.0;
    for (final label in labels) {
      final tp = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, tp.width);
      tp.dispose();
    }
    return math.max(_minTabWidth, (widest + 20).ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    // Labels scale down (see [_tab]) rather than run off a narrow screen.
    final room =
        math.min(MediaQuery.sizeOf(context).width, maxContentWidth) -
        2 * Sizes.pageMargin;
    final tabWidth = math.min(_width(context), room / labels.length);
    final on = Palette.text(context, 0);
    final off = Palette.text(context, 2);
    return SizedBox(
      height: _MeViewState._tabsHeight,
      child: Center(
        child: SizedBox(
          width: tabWidth * labels.length,
          child: AnimatedBuilder(
            animation: pager,
            builder: (context, _) {
              var page = current.toDouble();
              if (pager.hasClients && pager.position.haveDimensions) {
                page = pager.page ?? page;
              }
              page = page.clamp(0.0, (labels.length - 1).toDouble());
              final frac = page - page.floor();
              final w = _indicator * (1 + 0.6 * math.sin(math.pi * frac));
              final cx = tabWidth * (page + 0.5);
              return Stack(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < labels.length; i++)
                        _tab(
                          i,
                          tabWidth,
                          (1 - (page - i).abs()).clamp(0.0, 1.0),
                          on,
                          off,
                        ),
                    ],
                  ),
                  Positioned(
                    left: cx - w / 2,
                    bottom: 5,
                    child: Container(
                      width: w,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: Palette.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tab(int i, double width, double t, Color on, Color off) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(i),
        child: SizedBox(
          width: width,
          height: _MeViewState._tabsHeight,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.lerp(
                    FontWeight.w400,
                    FontWeight.w600,
                    t,
                  ),
                  color: Color.lerp(off, on, t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
