import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../l10n/l10n.dart';

/// Bottom sheet from §13: 70 % high, radius 12, light barrier (20 % black),
/// opens on `sheetOpenSpring` (~105 ms), snaps back on `sheetSnapBackSpring`,
/// closes on `sheetCloseSpring` (~140 ms) keeping the finger's speed.
/// Past 40 % or a flick over 800/s closes it. Dragging the list down while
/// it is at the top drags the sheet (scroll hand-off), and the list never
/// bounces at the top. Tapping outside only closes.
Future<T?> showPixSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext context, ScrollController scroll)
      builder,
  Widget? header,
  double heightFactor = 0.7,
}) {
  return Navigator.of(context).push<T>(_SheetRoute<T>(
    builder: builder,
    header: header,
    heightFactor: heightFactor,
  ));
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute({
    required this.builder,
    required this.header,
    required this.heightFactor,
  });

  final Widget Function(BuildContext, ScrollController) builder;
  final Widget? header;
  final double heightFactor;

  /// Release speed (fractions of the sheet height per second, downwards
  /// positive) to carry into the closing spring.
  double _releaseVelocity = 0;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.2);

  /// Our own barrier closes with the spring; the default one would reverse
  /// linearly.
  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => l10n.close;

  @override
  Duration get transitionDuration => Motion.sheetOpen;

  @override
  Duration get reverseTransitionDuration => Motion.sheetClose;

  AnimationController get sheetController => controller!;

  @override
  TickerFuture didPush() {
    final f = super.didPush();
    controller!.animateWith(
        SpringSimulation(Motion.sheetOpenSpring, controller!.value, 1, 0));
    return f;
  }

  @override
  bool didPop(T? result) {
    final r = super.didPop(result);
    final c = controller!;
    c.animateBackWith(SpringSimulation(
        Motion.sheetCloseSpring, c.value, 0, -_releaseVelocity));
    _releaseVelocity = 0;
    return r;
  }

  void closeWith(BuildContext context, double velocity) {
    _releaseVelocity = velocity;
    Navigator.of(context).pop();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return _Sheet(route: this);
  }
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.route});
  final _SheetRoute route;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  late final _scroll = _SheetScrollController(this);
  double _height = 1;

  AnimationController get _c => widget.route.sheetController;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Positive [delta] = finger moving down.
  void dragBy(double delta) {
    if (_c.status == AnimationStatus.reverse ||
        _c.status == AnimationStatus.dismissed) {
      return;
    }
    _c.value = (_c.value - delta / _height).clamp(0.0, 1.0);
  }

  bool get isMoved => _c.value < 1;

  /// [velocity] in px/s, downwards positive.
  void release(double velocity) {
    if (_c.status == AnimationStatus.reverse ||
        _c.status == AnimationStatus.dismissed) {
      return;
    }
    final moved = 1 - _c.value;
    final v = velocity / _height;
    if (moved > Motion.sheetCloseFraction ||
        velocity > Motion.sheetCloseVelocity) {
      widget.route.closeWith(context, v);
    } else if (moved > 0) {
      _c.animateWith(
          SpringSimulation(Motion.sheetSnapBackSpring, _c.value, 1, -v));
    }
  }

  void _close() => widget.route.closeWith(context, 0);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _height = size.height * widget.route.heightFactor;
    final maxWidth = size.width >= 840 ? 640.0 : size.width;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (context, child) => Positioned(
            left: (size.width - maxWidth) / 2,
            width: maxWidth,
            bottom: -_height * (1 - _c.value),
            height: _height,
            child: child!,
          ),
          child: Material(
            color: Theme.of(context).brightness == Brightness.dark
                ? Palette.cardBgDark
                : Colors.white,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(Sizes.radius)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (d) => dragBy(d.delta.dy),
                  onVerticalDragEnd: (d) =>
                      release(d.velocity.pixelsPerSecond.dy),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Palette.text(context, 3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (widget.route.header != null) widget.route.header!,
                    ],
                  ),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: widget.route.builder(context, _scroll),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Hands drags between the list and the sheet, like
/// DraggableScrollableSheet does: at the top, pulling down moves the sheet;
/// while the sheet is moved, any drag moves the sheet.
class _SheetScrollController extends ScrollController {
  _SheetScrollController(this.sheet);
  final _SheetState sheet;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics,
      ScrollContext context, ScrollPosition? oldPosition) {
    return _SheetScrollPosition(
      sheet: sheet,
      physics: const TopClampedPhysics(parent: AlwaysScrollableScrollPhysics())
          .applyTo(physics),
      context: context,
      oldPosition: oldPosition,
    );
  }
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  _SheetScrollPosition({
    required this.sheet,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _SheetState sheet;
  bool _sheetDrag = false;

  @override
  void applyUserOffset(double delta) {
    if (sheet.isMoved || (delta > 0 && pixels <= minScrollExtent)) {
      _sheetDrag = true;
      sheet.dragBy(delta);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    final wasSheetDrag = _sheetDrag;
    _sheetDrag = false;
    if (wasSheetDrag && sheet.isMoved) {
      // velocity is scroll speed; finger moving down is negative here.
      sheet.release(-velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }
}
