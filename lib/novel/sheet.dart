import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import 'reader_settings.dart';
import '../l10n/l10n.dart';

/// Bottom sheet with the §13 timings: opens on `sheetOpen` (≈100 ms spring),
/// snaps back on `sheetSnapBack` (≈75 ms, keeps the finger's speed), closes
/// on `sheetClose` (≈125 ms). Drag down past 40 % of its height or faster
/// than 800 /s to close. The barrier is light so the page stays readable
/// behind it (settings change the text live).
Future<T?> showReaderSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return Navigator.of(context).push<T>(ReaderSheetRoute<T>(builder: builder));
}

class ReaderSheetRoute<T> extends PopupRoute<T> {
  ReaderSheetRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  /// Release speed of the drag that closed the sheet, in sheet heights per
  /// second (positive is downwards).
  double _closeVelocity = 0;

  static const _tolerance = Tolerance(distance: 0.001, velocity: 0.01);

  @override
  Color? get barrierColor => const Color(0x1F000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => l10n.close;

  @override
  Duration get transitionDuration => Motion.sheetOpen;

  @override
  Duration get reverseTransitionDuration => Motion.sheetClose;

  @override
  Simulation? createSimulation({required bool forward}) {
    final from = controller?.value ?? (forward ? 0.0 : 1.0);
    return forward
        ? SpringSimulation(
            Motion.sheetOpenSpring,
            from,
            1,
            0,
            tolerance: _tolerance,
          )
        // animateBackWith runs the simulation as is: 1 → 0.
        : SpringSimulation(
            Motion.sheetCloseSpring,
            from,
            0,
            -_closeVelocity,
            tolerance: _tolerance,
          );
  }

  AnimationController get sheetController => controller!;

  void _snapBack(double velocity) {
    final c = controller!;
    c.animateWith(
      SpringSimulation(
        Motion.sheetSnapBackSpring,
        c.value,
        1,
        -velocity,
        tolerance: _tolerance,
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _SheetFrame(route: this, child: builder(context));
  }
}

class _SheetFrame extends StatefulWidget {
  const _SheetFrame({required this.route, required this.child});
  final ReaderSheetRoute route;
  final Widget child;

  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> {
  final _sheetKey = GlobalKey();
  bool _dragging = false;

  AnimationController get _c => widget.route.sheetController;

  double get _height =>
      (_sheetKey.currentContext?.findRenderObject() as RenderBox?)
          ?.size
          .height ??
      300;

  void _start(DragStartDetails d) {
    if (!widget.route.isCurrent) return;
    _dragging = true;
    _c.stop();
  }

  void _update(DragUpdateDetails d) {
    if (!_dragging) return;
    _c.value = (_c.value - d.delta.dy / _height).clamp(0.0, 1.0);
  }

  void _end(DragEndDetails d) {
    if (!_dragging) return;
    _dragging = false;
    final v = d.velocity.pixelsPerSecond.dy;
    final h = _height;
    final pulled = 1 - _c.value;
    final close =
        v > Motion.sheetCloseVelocity ||
        (pulled > Motion.sheetCloseFraction && v > -Motion.sheetCloseVelocity);
    if (close) {
      widget.route._closeVelocity = v / h;
      Navigator.of(context).pop();
    } else {
      widget.route._snapBack(v / h);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final animation = widget.route.animation!;
    final brightness = Theme.of(context).brightness;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: AnimatedBuilder(
          animation: animation,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: _start,
            onVerticalDragUpdate: _update,
            onVerticalDragEnd: _end,
            onVerticalDragCancel: () => _end(DragEndDetails()),
            child: ValueListenableBuilder<ReaderPrefs>(
              valueListenable: ReaderSettings.instance.prefs,
              child: widget.child,
              builder: (context, prefs, child) {
                final p = ReaderPalette.of(prefs.bg, brightness);
                return ClipRRect(
                  key: _sheetKey,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(Sizes.radius),
                  ),
                  child: ColoredBox(
                    color: p.dark ? p.surface : p.bg,
                    child: Material(
                      type: MaterialType.transparency,
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: p.text(0), fontSize: 14),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: bottom),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: 22,
                                child: Center(
                                  child: Container(
                                    width: 36,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: p.text(3),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                              Flexible(child: child!),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          builder: (context, child) {
            final t = animation.value;
            // Starts at 60 % opacity and is solid by halfway (§2.1
            // sheetOpen); fades the same way while sliding out.
            final opacity = (0.6 + 0.8 * t).clamp(0.0, 1.0);
            return FractionalTranslation(
              translation: Offset(0, 1 - t),
              child: Opacity(opacity: opacity, child: child),
            );
          },
        ),
      ),
    );
  }
}
