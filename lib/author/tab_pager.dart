import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/physics.dart';
import '../app/theme.dart';

/// A few tabs of one page (author works, search results): a pager where a
/// horizontal drag switches tabs (§6), shared by the author page and search.
///
/// Inside a pushed page a right swipe anywhere goes back (§14), so with
/// [yieldFirstRightSwipe] the pager does not take a rightward drag on its
/// first tab and the route's swipe-back gets it instead. Any other drag
/// pages as usual and settles on the pager spring (§2.2).
class TabPager extends StatefulWidget {
  const TabPager({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    this.findChildIndex,
    this.onPageChanged,
    this.yieldFirstRightSwipe = true,
  });

  final PageController controller;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  /// Keeps page states when the list of tabs changes.
  final ChildIndexGetter? findChildIndex;
  final ValueChanged<int>? onPageChanged;
  final bool yieldFirstRightSwipe;

  @override
  State<TabPager> createState() => _TabPagerState();
}

class _TabPagerState extends State<TabPager> {
  Drag? _drag;
  ScrollHoldController? _hold;

  bool _allow(double dx) {
    if (!widget.yieldFirstRightSwipe || dx <= 0) return true;
    final c = widget.controller;
    if (!c.hasClients) return false;
    final p = c.position;
    return p.pixels > p.minScrollExtent + 0.5;
  }

  // The same hold / drag hand-off Scrollable does for its own recognizer.
  void _down(DragDownDetails d) {
    if (!widget.controller.hasClients) return;
    _hold = widget.controller.position.hold(() => _hold = null);
  }

  void _start(DragStartDetails d) {
    if (!widget.controller.hasClients) return;
    _drag = widget.controller.position.drag(d, () => _drag = null);
  }

  void _update(DragUpdateDetails d) => _drag?.update(d);

  void _end(DragEndDetails d) => _drag?.end(d);

  void _cancel() {
    _hold?.cancel();
    _drag?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      gestures: {
        _PagerDrag: GestureRecognizerFactoryWithHandlers<_PagerDrag>(
          _PagerDrag.new,
          (r) => r
            ..allow = _allow
            ..onDown = _down
            ..onStart = _start
            ..onUpdate = _update
            ..onEnd = _end
            ..onCancel = _cancel,
        ),
      },
      child: PageView.custom(
        controller: widget.controller,
        physics: const _PagerPhysics(parent: ClampingScrollPhysics()),
        pageSnapping: false,
        onPageChanged: widget.onPageChanged,
        childrenDelegate: SliverChildBuilderDelegate(
          widget.itemBuilder,
          childCount: widget.itemCount,
          findChildIndexCallback: widget.findChildIndex,
        ),
      ),
    );
  }
}

/// Page snapping on the measured spring; user drags come only from
/// [_PagerDrag], so Scrollable registers no recognizer of its own.
class _PagerPhysics extends SpringPagePhysics {
  const _PagerPhysics({super.parent});

  @override
  _PagerPhysics applyTo(ScrollPhysics? ancestor) =>
      _PagerPhysics(parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => false;
}

/// A horizontal drag that can decline by direction: it only claims the
/// gesture when [allow] says yes for the signed distance moved.
class _PagerDrag extends HorizontalDragGestureRecognizer {
  _PagerDrag()
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.unknown,
        },
      );

  bool Function(double dx) allow = _always;
  static bool _always(double _) => true;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) &&
      allow(globalDistanceMoved);
}

/// Centred tab labels with the indicator that follows the pager and
/// stretches while travelling: width × (1 + 0.6 × sin(π × fraction)) (§6).
class PagerTabBar extends StatelessWidget {
  const PagerTabBar({
    super.key,
    required this.labels,
    required this.pager,
    required this.onTap,
    this.height = 44,
  });

  final List<String> labels;
  final PageController pager;
  final ValueChanged<int> onTap;
  final double height;

  static const _tabWidth = 64.0;
  static const _indicatorWidth = 18.0;

  double _page() {
    if (pager.hasClients && pager.position.haveDimensions) {
      return pager.page ?? pager.initialPage.toDouble();
    }
    return pager.initialPage.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: AnimatedBuilder(
        animation: pager,
        builder: (context, _) {
          final n = labels.length;
          final p = _page().clamp(0.0, math.max(0, n - 1).toDouble());
          final frac = p - p.floorToDouble();
          final stretch = 1 + 0.6 * math.sin(math.pi * frac);
          return Center(
            child: SizedBox(
              width: _tabWidth * n,
              height: height,
              child: Stack(
                children: [
                  Row(
                    children: [
                      for (var k = 0; k < n; k++)
                        _Tab(
                          label: labels[k],
                          t: (1 - (p - k).abs()).clamp(0.0, 1.0),
                          onTap: () => onTap(k),
                        ),
                    ],
                  ),
                  Positioned(
                    bottom: 5,
                    left:
                        _tabWidth * p +
                        (_tabWidth - _indicatorWidth * stretch) / 2,
                    child: Container(
                      width: _indicatorWidth * stretch,
                      height: 3,
                      decoration: BoxDecoration(
                        color: Palette.accent,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.t, required this.onTap});

  final String label;

  /// 1 on the selected tab, falling to 0 one page away.
  final double t;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: PagerTabBar._tabWidth,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: t > 0.5 ? FontWeight.w600 : FontWeight.w400,
                color: Color.lerp(
                  Palette.text(context, 2),
                  Palette.text(context, 0),
                  t,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
