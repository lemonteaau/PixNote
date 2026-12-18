import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/motion.dart';
import '../widgets/circle_button.dart';

/// Page turns for an image pager (the detail carousel, the full-screen
/// viewer), and what a mouse needs to turn them.
///
/// The app's scroll behaviour leaves the mouse out of the drag devices (a
/// mouse drag should not scroll lists or fight text selection), and the
/// carousel takes its drags from the detail route's back swipe, which is for
/// touch and trackpads only. So on its own a mouse could not turn a work's
/// pages at all, on Android or anywhere else. This adds:
/// - [mouseDrag]: a sideways mouse drag moves the pages like a finger and
///   settles on the pager's own spring;
/// - [wheel]: one wheel flick turns one page;
/// - [turn], for the arrow buttons ([PagerArrows]), keys and the wheel.
class PagerControls {
  PagerControls(this.controller);

  final PageController controller;

  int? _target;
  Drag? _drag;
  Timer? _flick;

  /// The page a running [turn] is heading for, else [page].
  int heading(int page) => _target ?? page;

  /// Turns [delta] pages from [page] (of [count]) on `pageTurn`. Turns asked
  /// for while one is running add up instead of being lost. Returns whether
  /// the pager moves.
  bool turn(int page, int count, int delta) {
    if (!controller.hasClients) return false;
    final from = heading(page);
    final to = (from + delta).clamp(0, count - 1);
    if (to == from) return false;
    _target = to;
    controller
        .animateToPage(
          to,
          duration: Motion.pageTurn,
          curve: Motion.pageTurnCurve,
        )
        .whenComplete(() {
          // Finished, or a drag took over.
          if (_target == to) _target = null;
        });
    return true;
  }

  /// Mouse drags, for a [RawGestureDetector] over the pager: one starts once
  /// the mouse has moved more than [slop] sideways, and more sideways than
  /// up or down. Leave them out while a zoomed image should pan instead.
  Map<Type, GestureRecognizerFactory> mouseDrag({
    double slop = kPrecisePointerHitSlop,
  }) => {
    _MouseSidewaysDrag:
        GestureRecognizerFactoryWithHandlers<_MouseSidewaysDrag>(
          _MouseSidewaysDrag.new,
          (r) => r
            ..slop = slop
            ..onStart = _dragStart
            ..onUpdate = _dragUpdate
            ..onEnd = _dragEnd
            ..onCancel = _dragCancel,
        ),
  };

  void _dragStart(DragStartDetails d) {
    _drag = controller.hasClients
        ? controller.position.drag(d, () => _drag = null)
        : null;
  }

  void _dragUpdate(DragUpdateDetails d) => _drag?.update(d);
  void _dragEnd(DragEndDetails d) => _drag?.end(d);
  void _dragCancel() => _drag?.cancel();

  /// The wheel over the pager (a [Listener.onPointerSignal]); [onTurn] gets
  /// -1 or +1. One flick — notches less than `wheelFlickGap` apart — turns
  /// one page, however many notches it has. A sideways wheel always counts;
  /// shift + wheel with a mouse (sideways, as in a scroll view) unless
  /// [shift] is off; the plain wheel only with [vertical], where nothing
  /// around the pager wants it. A flick that would go past the first or
  /// last page is left to whoever else wants the wheel (the page scrolling
  /// on, say).
  void wheel(
    PointerSignalEvent event, {
    required int page,
    required int count,
    required bool vertical,
    bool shift = true,
    required ValueChanged<int> onTurn,
  }) {
    if (event is! PointerScrollEvent) return;
    final step = _wheelStep(event, vertical: vertical, shift: shift);
    if (step == 0) return;
    final inFlick = _flick?.isActive ?? false;
    final to = heading(page) + step;
    if (!inFlick && (to < 0 || to >= count)) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (e) {
      // The rest of a flick is swallowed too, so it does not scroll
      // something else once the page has turned.
      _flick?.cancel();
      _flick = Timer(Motion.wheelFlickGap, () {});
      if (!inFlick) onTurn(step);
      (e as PointerScrollEvent).respond(allowPlatformDefault: false);
    });
  }

  /// +1 for the next page, -1 for the previous one, 0 for not paging.
  static int _wheelStep(
    PointerScrollEvent e, {
    required bool vertical,
    required bool shift,
  }) {
    final d = e.scrollDelta;
    final sideways = d.dx.abs() > d.dy.abs();
    final shifted =
        shift &&
        e.kind == PointerDeviceKind.mouse &&
        HardwareKeyboard.instance.isShiftPressed;
    if (!sideways && !shifted && !vertical) return 0;
    final v = sideways ? d.dx : d.dy;
    return v > 0 ? 1 : (v < 0 ? -1 : 0);
  }

  void dispose() {
    _flick?.cancel();
    _drag = null;
  }
}

/// A sideways drag from a mouse. Like the back swipe it counts from the
/// press, so the page stays under the pointer once it starts.
class _MouseSidewaysDrag extends HorizontalDragGestureRecognizer {
  _MouseSidewaysDrag()
    : super(supportedDevices: const {PointerDeviceKind.mouse}) {
    dragStartBehavior = DragStartBehavior.down;
  }

  double slop = kPrecisePointerHitSlop;
  Offset _moved = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _moved = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _moved += event.delta;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => _moved.dx.abs() > _moved.dy.abs() && globalDistanceMoved.abs() > slop;
}

/// Previous / next buttons over an image pager, vertically centred. They
/// fade in while a mouse is over the pager — on every platform, since a
/// phone or tablet can have a mouse too — and step aside at the first and
/// last page. [always]: shown without a mouse as well (the wide detail
/// panel). Hidden arrows let taps through to the pager.
class PagerArrows extends StatefulWidget {
  const PagerArrows({
    super.key,
    required this.page,
    required this.count,
    required this.onTurn,
    required this.child,
    this.always = false,
    this.hidden = false,
    this.opacity = kAlwaysCompleteAnimation,
  });

  final int page;
  final int count;

  /// Called with -1 or +1.
  final ValueChanged<int> onTurn;

  /// The pager.
  final Widget child;
  final bool always;

  /// Out of the way for now (the viewer while an image is dragged to close).
  final bool hidden;

  /// Fades the arrows with their page (the viewer opening and closing).
  final Animation<double> opacity;

  @override
  State<PagerArrows> createState() => _PagerArrowsState();
}

class _PagerArrowsState extends State<PagerArrows> {
  /// A mouse is over the pager.
  bool _mouse = false;

  void _hover(PointerEvent e) {
    final mouse = e.kind == PointerDeviceKind.mouse;
    if (mouse != _mouse) setState(() => _mouse = mouse);
  }

  void _exit(PointerExitEvent e) {
    if (_mouse) setState(() => _mouse = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final on = w.count > 1 && !w.hidden && (w.always || _mouse);
    return MouseRegion(
      onEnter: _hover,
      onHover: _hover,
      onExit: _exit,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          w.child,
          if (w.count > 1) ...[
            _arrow(-1, on && w.page > 0),
            _arrow(1, on && w.page < w.count - 1),
          ],
        ],
      ),
    );
  }

  Widget _arrow(int step, bool show) => Positioned(
    left: step < 0 ? 16 : null,
    right: step > 0 ? 16 : null,
    top: 0,
    bottom: 0,
    child: Center(
      child: FadeTransition(
        opacity: widget.opacity,
        child: IgnorePointer(
          ignoring: !show,
          child: AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: Motion.hover,
            child: CircleButton(
              icon: step < 0
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              onTap: () => widget.onTurn(step),
            ),
          ),
        ),
      ),
    ),
  );
}
