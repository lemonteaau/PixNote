import 'package:flutter/material.dart';

import 'app/bars.dart';
import 'app/layout.dart';
import 'app/motion.dart';
import 'app/theme.dart';
import 'home/home_page.dart';
import 'me/me_page.dart';
import 'search/search_page.dart';
import 'l10n/l10n.dart';

/// Bottom tabs 首页 / 搜索 / 我的 on phones, a rail on wide windows (§3).
/// Tabs switch instantly (IndexedStack, §6); hidden tabs keep their state
/// with tickers off. Tapping the current tab again scrolls to the top and
/// refreshes (§5). A status-bar tap scrolls the visible list up in 600 ms.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.initialHomePage});
  final int initialHomePage;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell>
    with TickerProviderStateMixin, BarsAnimation {
  int _tab = 0;
  final _home = GlobalKey<HomePageState>();
  late final _statusBar = _StatusBarScroller(() {
    if (_tab == 0) return _home.currentState?.currentController;
    return null;
  });

  static List<String> get _labels => [l10n.tabHome, l10n.tabSearch, l10n.tabMe];
  static const _icons = [
    (Icons.home_outlined, Icons.home_rounded),
    (Icons.search_rounded, Icons.search_rounded),
    (Icons.person_outline_rounded, Icons.person_rounded),
  ];

  @override
  void dispose() {
    _statusBar.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _tab) {
      if (i == 0) _home.currentState?.scrollToTopAndRefresh();
      if (i == 2) MePage.scrollToTop();
      return;
    }
    Bars.show();
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final wc = WindowClass.of(context);
    final pages = IndexedStack(
      index: _tab,
      children: [
        for (var i = 0; i < 3; i++)
          TickerMode(
            enabled: i == _tab,
            child: switch (i) {
              0 => HomePage(key: _home, initialPage: widget.initialHomePage),
              1 => const SearchPage(),
              _ => const MePage(),
            },
          ),
      ],
    );
    final body = NotificationListener<ScrollNotification>(
      onNotification: Bars.onScroll,
      child: pages,
    );
    return PrimaryScrollController(
      controller: _statusBar,
      automaticallyInheritForPlatforms: const {},
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: wc.hasRail
            ? Row(
                children: [
                  _Rail(
                    current: _tab,
                    labels: _labels,
                    icons: _icons,
                    onTap: _select,
                    wide: wc.hasSidebar,
                  ),
                  VerticalDivider(
                      width: 0.5,
                      thickness: 0.5,
                      color: Palette.divider(context)),
                  Expanded(child: body),
                ],
              )
            : body,
        // Hidden by sliding down out of view: the page above grows into the
        // space from the bottom, so nothing under the finger moves.
        bottomNavigationBar: wc.hasRail
            ? null
            : AnimatedBuilder(
                animation: bars,
                builder: (context, child) => ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: 1 - bars.value,
                    child: child,
                  ),
                ),
                child: _BottomBar(
                  current: _tab,
                  labels: _labels,
                  onTap: _select,
                ),
              ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar(
      {required this.current, required this.labels, required this.onTap});
  final int current;
  final List<String> labels;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark ? Palette.feedBgDark : Colors.white,
        border: Border(
            top: BorderSide(color: Palette.divider(context), width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Center(
                      child: Text(
                        labels[i],
                        // Xiaohongshu: both Medium; the selected label is
                        // larger (17.5 vs 16 pt) and dark.
                        style: TextStyle(
                          fontSize: i == current ? 17.5 : 16,
                          fontWeight: FontWeight.w500,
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
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.current,
    required this.labels,
    required this.icons,
    required this.onTap,
    required this.wide,
  });

  final int current;
  final List<String> labels;
  final List<(IconData, IconData)> icons;
  final ValueChanged<int> onTap;

  /// Sidebar with labels beside icons (large and up).
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: wide ? 200 : 76,
      color: dark ? Palette.feedBgDark : Colors.white,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment:
              wide ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 18),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 0),
              child: Text(
                wide ? 'PixNote' : 'P',
                textAlign: wide ? TextAlign.start : TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Palette.accent,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: 22),
            for (var i = 0; i < labels.length; i++)
              _RailItem(
                label: labels[i],
                icon: i == current ? icons[i].$2 : icons[i].$1,
                selected: i == current,
                wide: wide,
                onTap: () => onTap(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.wide,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool wide;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final color =
        widget.selected ? Palette.text(context, 0) : Palette.text(context, 2);
    final icon = Icon(widget.icon, size: 24, color: color);
    final text = Text(
      widget.label,
      style: TextStyle(
        fontSize: widget.wide ? 15 : 11.5,
        fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
        color: color,
      ),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: Motion.hover,
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          padding: EdgeInsets.symmetric(
              horizontal: widget.wide ? 12 : 0, vertical: widget.wide ? 11 : 8),
          decoration: BoxDecoration(
            color: widget.selected || _hover
                ? Palette.text(context, 3).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: widget.wide
              ? Row(children: [icon, const SizedBox(width: 12), text])
              : Column(children: [icon, const SizedBox(height: 3), text]),
        ),
      ),
    );
  }
}

/// Handed to the Scaffold as its PrimaryScrollController so a status-bar
/// tap (iOS) reaches whichever list is on screen, in 600 ms easeOutCirc
/// instead of the default 1 s (§5). No scroll view attaches to it.
class _StatusBarScroller extends ScrollController {
  _StatusBarScroller(this.target);
  final ScrollController? Function() target;

  @override
  bool get hasClients => target()?.hasClients ?? false;

  @override
  Future<void> animateTo(double offset,
      {required Duration duration, required Curve curve}) async {
    final c = target();
    if (c == null || !c.hasClients) return;
    final vp = c.position.viewportDimension;
    if (c.offset > vp * 3) c.jumpTo(vp * 3);
    await c.animateTo(0,
        duration: Motion.statusBarScroll, curve: Curves.easeOutCirc);
  }
}
