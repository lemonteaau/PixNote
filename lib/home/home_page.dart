import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import '../app/bars.dart';
import '../app/layout.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../feed/feed.dart';
import '../feed/waterfall.dart';
import '../me/login_page.dart';
import '../player/play_button.dart';
import '../state/session.dart';
import '../l10n/l10n.dart';

const homePageKey = 'home.page';

/// Home (§3, §6): top tabs 图片 / 小说 / 关注, a channel row under them, and
/// one horizontal pager through every channel of every tab, so there is
/// only one level of sideways swiping. Swiping past a tab's last channel
/// moves to the next tab; the top indicator follows the pager and
/// stretches while it travels.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.initialPage});

  /// Restored from the last session (§3 记住上次停留的栏和频道).
  final int initialPage;

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage>
    with WidgetsBindingObserver, TickerProviderStateMixin, BarsAnimation {
  late final PageController _pc = PageController(initialPage: _initial);
  late int _current = _initial;
  final _controllers = <HomeChannel, ScrollController>{};
  final _lastInGroup = <int, int>{};

  int get _initial =>
      widget.initialPage.clamp(0, HomeChannel.values.length - 1);

  HomeChannel get channel => HomeChannel.values[_current];

  ScrollController _controllerFor(HomeChannel c) =>
      _controllers.putIfAbsent(c, ScrollController.new);

  /// The list on screen, for status-bar taps.
  ScrollController? get currentController => _controllers[channel];

  @override
  void initState() {
    super.initState();
    _lastInGroup[channel.group] = _current;
    Session.instance.addListener(_sessionChanged);
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    Session.instance.removeListener(_sessionChanged);
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    _watched?.removeListener(_watchedChanged);
    _pc.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _sessionChanged() {
    if (!mounted) return;
    _offerFresh(null);
    for (final c in _controllers.values) {
      if (c.hasClients) c.jumpTo(0);
    }
    setState(() {});
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !mounted) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final k = e.logicalKey;
    final hw = HardwareKeyboard.instance;
    final cmd = hw.isMetaPressed || hw.isControlPressed;
    if (k == LogicalKeyboardKey.f5 || (cmd && k == LogicalKeyboardKey.keyR)) {
      scrollToTopAndRefresh();
      return true;
    }
    return false;
  }

  /// Bottom-tab re-tap (§5 回顶): scroll up (jumping close first if far),
  /// then refresh; already at the top → just refresh.
  Future<void> scrollToTopAndRefresh() async {
    _offerFresh(null);
    final feed = HomeFeeds.instance.of(channel);
    final c = currentController;
    if (c == null || !c.hasClients || c.offset <= 1) {
      await feed.refresh();
      return;
    }
    final vp = c.position.viewportDimension;
    if (c.offset > vp * 1.5) c.jumpTo(vp);
    await c.animateTo(
      0,
      duration: Motion.scrollToTop,
      curve: Curves.easeOutCubic,
    );
    await feed.refresh();
  }

  void _goTo(int target) {
    if (!_pc.hasClients) return;
    final from = _pc.page?.round() ?? _current;
    if (target == from) {
      scrollToTopAndRefresh();
      return;
    }
    // Far away: jump next to it first, so the pages in between are not
    // built (and their feeds not loaded) on the way.
    // While it runs, the pages passed on the way are not "visited": they
    // must not become their group's remembered channel.
    _goingTo = target;
    if ((target - from).abs() > 1) {
      _pc.jumpToPage(target + (target > from ? -1 : 1));
    }
    _pc
        .animateToPage(
          target,
          duration: Motion.channelTap,
          curve: Curves.easeInOut,
        )
        .whenComplete(() {
          if (_goingTo == target) _goingTo = null;
        });
  }

  int? _goingTo;

  void _onTabTap(int group) {
    final target =
        _lastInGroup[group] ??
        HomeChannel.values.indexWhere((c) => c.group == group);
    if (HomeChannel.values[_current].group == group) {
      scrollToTopAndRefresh();
      return;
    }
    _goTo(target);
  }

  void _onPageChanged(int i) {
    if (_freshFor != null && _freshFor != HomeChannel.values[i]) {
      _offerFresh(null);
    }
    setState(() => _current = i);
    Bars.show();
    if (_goingTo == null || _goingTo == i) {
      _lastInGroup[HomeChannel.values[i].group] = i;
    }
    SharedPreferencesAsync().setInt(homePageKey, i).ignore();
  }

  // 有新作品 (§5 不自动整列替换): coming back after a while does not swap
  // the list under the user's finger; a capsule offers the refresh instead.
  static const _staleAfter = Duration(minutes: 10);
  DateTime? _leftAt;
  HomeChannel? _freshFor;
  Feed<Work>? _watched;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (left != null && DateTime.now().difference(left) >= _staleAfter) {
          _offerFreshForCurrent();
        }
      default:
    }
  }

  void _offerFreshForCurrent() {
    final c = channel;
    // Rankings change once a day; nothing new to offer minutes later.
    if (c == HomeChannel.illustRanking || c == HomeChannel.novelRanking) return;
    if (c.group == 2 && !Session.instance.signedIn) return;
    final feed = HomeFeeds.instance.of(c);
    if (!feed.loaded || feed.items.isEmpty) return;
    _offerFresh(c);
  }

  /// Shows the capsule for [c], or hides it (null). It also goes away as
  /// soon as that channel refreshes some other way (pull, tab re-tap).
  void _offerFresh(HomeChannel? c) {
    if (c == _freshFor) return;
    _watched?.removeListener(_watchedChanged);
    _watched = c == null ? null : HomeFeeds.instance.of(c);
    _watched?.addListener(_watchedChanged);
    if (mounted) setState(() => _freshFor = c);
  }

  void _watchedChanged() {
    if (_watched?.refreshing ?? false) _offerFresh(null);
  }

  /// The tabs and the channel row under the status bar.
  static const headerHeight = 44.0 + 38.0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final headerBg = dark ? Palette.feedBgDark : Colors.white;
    final wc = WindowClass.of(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    // The header lies over the lists, which start below it, so tucking it
    // away (Settings → 滚动时收起顶栏和底栏) moves no card under the finger.
    return ColoredBox(
      color: Palette.feed(context),
      child: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: PageView.builder(
                controller: _pc,
                physics: const SpringPagePhysics(),
                // The spring physics pick the target page; PageView's own
                // snapping would wrap them and override that choice.
                pageSnapping: false,
                itemCount: HomeChannel.values.length,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, i) {
                  final c = HomeChannel.values[i];
                  return _ChannelPage(
                    key: ValueKey(c),
                    channel: c,
                    controller: _controllerFor(c),
                    topPadding: safeTop + headerHeight,
                  );
                },
              ),
            ),
          ),
          AnimatedBuilder(
            animation: bars,
            builder: (context, _) => Positioned(
              top: safeTop + headerHeight * (1 - bars.value) + 10,
              left: 0,
              right: 0,
              child: Center(
                child: _FreshCapsule(
                  visible: _freshFor != null && _freshFor == channel,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    scrollToTopAndRefresh();
                  },
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ColoredBox(
              color: headerBg,
              child: Padding(
                padding: EdgeInsets.only(top: safeTop),
                // Slides up under the status bar, clipped there.
                child: AnimatedBuilder(
                  animation: bars,
                  builder: (context, child) => ClipRect(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      heightFactor: 1 - bars.value,
                      child: child,
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: _Header(
                      pager: _pc,
                      current: _current,
                      onTabTap: _onTabTap,
                      onChannelTap: _goTo,
                      onRefresh: wc.hasRail ? scrollToTopAndRefresh : null,
                    ),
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

class _ChannelPage extends StatefulWidget {
  const _ChannelPage({
    super.key,
    required this.channel,
    required this.controller,
    required this.topPadding,
  });
  final HomeChannel channel;
  final ScrollController controller;
  final double topPadding;

  @override
  State<_ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<_ChannelPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = widget.channel;
    return Waterfall(
      feed: HomeFeeds.instance.of(c),
      heroPrefix: 'home/${c.name}',
      controller: widget.controller,
      topPadding: widget.topPadding,
      onNeedLogin: () => openLogin(context),
      novelList: c.group == 1 || c == HomeChannel.followNovel,
    );
  }
}

/// Top tabs with the stretching indicator, and the channel row.
class _Header extends StatelessWidget {
  const _Header({
    required this.pager,
    required this.current,
    required this.onTabTap,
    required this.onChannelTap,
    this.onRefresh,
  });

  final PageController pager;
  final int current;
  final ValueChanged<int> onTabTap;
  final ValueChanged<int> onChannelTap;
  final VoidCallback? onRefresh;

  // Xiaohongshu: tabs 60 pt apart, a 27 × 2.5 pt underline. Longer
  // labels (English, Japanese) space all three out evenly to fit the
  // widest, with 10 pt either side.
  static const _minTabWidth = 60.0;
  static const _indicatorWidth = 27.0;

  static double _tabWidthFor(BuildContext context, List<String> labels) {
    final style = DefaultTextStyle.of(context).style
        .merge(const TextStyle(fontSize: 16, fontWeight: FontWeight.w500));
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

  /// Top-tab position for pager position [p]: constant inside a tab, and
  /// moving 0 → 1 only while crossing from a tab's last channel into the
  /// next tab's first one.
  static (double, double) _tabPos(double p) {
    final values = HomeChannel.values;
    final i = p.floor().clamp(0, values.length - 1);
    final frac = (p - i).clamp(0.0, 1.0);
    final g = values[i].group;
    final crossing = i + 1 < values.length && values[i + 1].group != g;
    return crossing ? (g + frac, frac) : (g.toDouble(), 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final groups = HomeChannel.groups;
    final tabWidth = _tabWidthFor(context, groups);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Full width: in this centred Column the Stack would otherwise be
        // only as wide as the tabs, and 刷新 would sit on top of 关注.
        SizedBox(
          width: double.infinity,
          height: 44,
          child: AnimatedBuilder(
            animation: pager,
            builder: (context, _) {
              final p = pager.hasClients && pager.position.haveDimensions
                  ? pager.page ?? current.toDouble()
                  : current.toDouble();
              final (pos, frac) = _tabPos(p);
              final stretch = 1 + 0.6 * math.sin(math.pi * frac);
              final total = tabWidth * groups.length;
              return Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: total,
                    height: 44,
                    child: Stack(
                      children: [
                        Row(
                          children: [
                            for (var g = 0; g < groups.length; g++)
                              _TopTab(
                                label: groups[g],
                                width: tabWidth,
                                t: (1 - (pos - g).abs()).clamp(0.0, 1.0),
                                onTap: () => onTabTap(g),
                              ),
                          ],
                        ),
                        Positioned(
                          bottom: 5,
                          left:
                              tabWidth * pos +
                              (tabWidth - _indicatorWidth * stretch) / 2,
                          child: Container(
                            width: _indicatorWidth * stretch,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: Palette.accent,
                              borderRadius: BorderRadius.circular(1.25),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRefresh != null)
                    Positioned(
                      right: 8,
                      child: IconButton(
                        tooltip: l10n.refreshShortcut,
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: Palette.text(context, 1),
                        ),
                        onPressed: onRefresh,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SizedBox(
          height: 38,
          child: _ChannelRow(current: current, onTap: onChannelTap),
        ),
      ],
    );
  }
}

class _TopTab extends StatelessWidget {
  const _TopTab({
    required this.label,
    required this.width,
    required this.t,
    required this.onTap,
  });

  final String label;
  final double width;

  /// 1 = selected, 0 = not; in between while swiping.
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(
      Palette.text(context, 2),
      Palette.text(context, 0),
      t,
    )!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 44,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              // Xiaohongshu: 16 pt, Medium when selected, else Regular
              // (measured on an iPhone Air, 2026-12-06).
              fontSize: 16,
              fontWeight: t > 0.5 ? FontWeight.w500 : FontWeight.w400,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({required this.current, required this.onTap});
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final values = HomeChannel.values;
    final group = values[current].group;
    final items = [
      for (var i = 0; i < values.length; i++)
        if (values[i].group == group) i,
    ];
    final channel = values[current];
    // Illustration channels can be played full screen, one after another.
    final playable =
        channel.group == 0 ||
        channel == HomeChannel.followAll ||
        channel == HomeChannel.followIllust;
    return Row(
      children: [
        Expanded(child: _channels(context, values, items, group)),
        PlayFeedButton(
          key: ValueKey(channel),
          feed: playable ? HomeFeeds.instance.of(channel) : null,
          size: 22,
          padding: const EdgeInsets.all(6),
        ),
        if (playable) const SizedBox(width: 6),
      ],
    );
  }

  Widget _channels(
    BuildContext context,
    List<HomeChannel> values,
    List<int> items,
    int group,
  ) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 150),
      child: ListView(
        key: ValueKey(group),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          for (final i in items)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: Text(
                    values[i].label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: i == current
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: i == current
                          ? Palette.text(context, 0)
                          : Palette.text(context, 2),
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

/// 「有新作品」: slides down and fades in; tap to go to the top and refresh.
class _FreshCapsule extends StatelessWidget {
  const _FreshCapsule({required this.visible, required this.onTap});

  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, -0.5),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Palette.accent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_upward_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  SizedBox(width: 4),
                  Text(
                    l10n.newWorks,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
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
}
