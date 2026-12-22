import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/layout.dart';
import '../app/motion.dart';
import '../app/routes.dart';

/// Card → detail (spec §7, §9).
///
/// - Transparent route: the waterfall stays mounted and in place underneath.
/// - The image flies with a straight-line Hero on `openDetail` (190 ms); the
///   rest of the page fades in over the second half.
/// - The waterfall dims to 50 % black.
/// - Back button / Esc: the Hero flies back to the card in 200 ms.
/// - Swipe right anywhere to go back. On phones this is iOS's interactive
///   pop, as Xiaohongshu does it on a real iPhone: the page follows the
///   finger with a shadow on its edge, the waterfall comes back undimmed
///   from 30 % left, and on release the page slides out (or back) on a
///   spring that keeps the finger's speed. No Hero flight.
/// - Wide windows (expanded and up) use the 400 ms FLIP timing, and a
///   swipe drags the floating panel: past 15 % or 500 /s the Hero flies
///   back (280 ms), otherwise it snaps back in 70 ms.
class DetailRoute<T> extends PageRoute<T> {
  DetailRoute({required this.builder, this.wide = false, super.settings});

  final WidgetBuilder builder;

  /// Wide-window modal timing (§7 expanded 及以上).
  final bool wide;

  /// A phone back swipe is moving the page (or finishing the pop).
  ///
  /// Not disposed with the route: the page below may still be listening for
  /// a frame after this route is gone.
  final sliding = ValueNotifier<bool>(false);

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get popGestureEnabled => false;

  @override
  Duration get transitionDuration =>
      wide ? Motion.openDetailWide : Motion.openDetail;

  @override
  Duration get reverseTransitionDuration =>
      wide ? Motion.openDetailWide : Motion.closeDetailButton;

  AnimationController? get routeController => controller;

  /// Pop after a wide-window drag commits: the longer, gesture timing.
  void popFromGesture(BuildContext context) {
    if (!wide) controller?.reverseDuration = Motion.closeDetail;
    Navigator.of(context).pop();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return _DetailFrame(route: this, child: builder(context));
  }

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is PixPageRoute ||
      (nextRoute is ModalRoute && nextRoute.delegatedTransition != null);

  /// Slides the page below while a phone back swipe is under way; the rest
  /// of the time it stays put.
  @override
  DelegatedTransitionBuilder? get delegatedTransition => _slideBelow;

  Widget? _slideBelow(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, bool allowSnapshotting,
      Widget? child) {
    if (child == null) return null;
    return _BelowSlide(
        sliding: sliding, animation: secondaryAnimation, child: child);
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      PushTransition(
        animation: kAlwaysCompleteAnimation,
        secondaryAnimation: secondaryAnimation,
        linear: navigator?.userGestureInProgress ?? false,
        child: child,
      );
}

/// The page under a detail during a phone back swipe: 30 % left when the
/// swipe starts, home when the detail has gone. Linear, like iOS.
class _BelowSlide extends StatelessWidget {
  const _BelowSlide(
      {required this.sliding, required this.animation, required this.child});

  final ValueListenable<bool> sliding;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([sliding, animation]),
      child: child,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(
            sliding.value ? -Motion.pushParallax * animation.value : 0, 0),
        child: child,
      ),
    );
  }
}

/// Lets a horizontal pager inside the page (the image carousel) take
/// sideways drags that are not a back swipe.
abstract class SideDragClaimer {
  /// [firstDx] is the sign of the first movement. Return a [Drag] to own the
  /// gesture, or null to leave it to back navigation.
  Drag? claim(DragStartDetails start, double firstDx);
}

class DetailScope extends InheritedWidget {
  // ignore: library_private_types_in_public_api
  const DetailScope({super.key, required this.state, required super.child});

  // ignore: library_private_types_in_public_api
  final _DetailFrameState state;

  static DetailScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DetailScope>();

  void addClaimer(SideDragClaimer c) => state._claimers.add(c);
  void removeClaimer(SideDragClaimer c) => state._claimers.remove(c);

  /// Close with the button / Esc timing.
  void close() => state._close();

  /// A back swipe or a page turn is under way.
  bool get dragging => state._backDrag || state._claimed != null;

  /// Two fingers are pinching the image: the sideways drag the first one
  /// started stops, and its page springs back. False when the page is too
  /// far on its way out.
  bool yieldDrag() => state._yieldDrag();

  /// The page's fade, for pieces that fade with it. Stays at 1 while a
  /// back swipe slides the page.
  Animation<double> get animation => state._contentOpacity;

  @override
  bool updateShouldNotify(DetailScope old) => false;
}

class _DetailFrame extends StatefulWidget {
  const _DetailFrame({required this.route, required this.child});
  final DetailRoute route;
  final Widget child;

  @override
  State<_DetailFrame> createState() => _DetailFrameState();
}

class _DetailFrameState extends State<_DetailFrame>
    with SingleTickerProviderStateMixin {
  final _claimers = <SideDragClaimer>{};

  /// Wide windows: horizontal drag offset of the floating panel.
  final _dx = ValueNotifier<double>(0);
  late final AnimationController _cancel =
      AnimationController(vsync: this, duration: Motion.backCancel);

  /// Phones: the back swipe.
  late final SwipeBackDriver _swipe = SwipeBackDriver(
    route: widget.route,
    controller: widget.route.routeController!,
    onSettled: () {
      if (mounted) _setSliding(false);
    },
  );

  Drag? _claimed;
  DragStartDetails? _start;
  bool _decided = false;
  bool _backDrag = false;
  bool _wide = false;

  late final CurvedAnimation _contentFade = CurvedAnimation(
    parent: widget.route.animation!,
    curve: const Interval(0.5, 1.0),
  );
  late final ProxyAnimation _contentOpacity = ProxyAnimation(_contentFade);

  late final Listenable _pageMotion = Listenable.merge(
      [_dx, widget.route.sliding, widget.route.animation!]);
  late final Listenable _dimMotion =
      Listenable.merge([widget.route.sliding, widget.route.animation!]);

  @override
  void dispose() {
    _swipe.dispose();
    _cancel.dispose();
    _contentFade.dispose();
    _dx.dispose();
    super.dispose();
  }

  bool get _isActive =>
      widget.route.isCurrent && widget.route.animation!.status == AnimationStatus.completed;

  double get _width => context.size?.width ?? 0;

  void _setSliding(bool on) {
    if (widget.route.sliding.value == on) return;
    widget.route.sliding.value = on;
    // Both are at 1 whenever this flips, so nothing jumps.
    _contentOpacity.parent = on ? kAlwaysCompleteAnimation : _contentFade;
  }

  void _onStart(DragStartDetails d) {
    _start = d;
    _decided = false;
    _claimed = null;
    _backDrag = false;
  }

  void _onUpdate(DragUpdateDetails d) {
    if (!_decided) {
      // Decide on the first sideways movement; an update can carry none.
      if (d.delta.dx == 0) return;
      _decided = true;
      final dx = d.delta.dx;
      for (final c in _claimers) {
        final drag = c.claim(_start!, dx);
        if (drag != null) {
          _claimed = drag;
          break;
        }
      }
      if (_claimed == null && dx > 0) {
        if (_wide) {
          if (_isActive) {
            _backDrag = true;
            _cancel.stop();
          }
        } else if (_swipe.canStart) {
          _backDrag = true;
          _swipe.start();
          _setSliding(true);
        }
      }
    }
    if (_claimed != null) {
      _claimed!.update(d);
      return;
    }
    if (!_backDrag) return;
    if (_wide) {
      _dx.value = math.max(0, _dx.value + d.delta.dx);
    } else {
      _swipe.update(d.delta.dx, _width);
    }
  }

  void _onEnd(DragEndDetails d) {
    if (_claimed != null) {
      _claimed!.end(d);
      _claimed = null;
      return;
    }
    if (!_backDrag) return;
    _backDrag = false;
    final v = d.velocity.pixelsPerSecond.dx;
    if (!_wide) {
      _swipe.end(v, _width);
      return;
    }
    final width = _width == 0 ? 1 : _width;
    final commit = (_dx.value / width > Motion.backCommitFraction &&
            v > -Motion.backCommitVelocity) ||
        v > Motion.backCommitVelocity;
    if (commit) {
      widget.route.popFromGesture(context);
    } else {
      _snapBack();
    }
  }

  void _onCancel() {
    if (_claimed != null) {
      _claimed!.cancel();
      _claimed = null;
      return;
    }
    if (!_backDrag) return;
    _backDrag = false;
    if (_wide) {
      _snapBack();
    } else {
      _swipe.end(0, _width);
    }
  }

  bool _yieldDrag() {
    if (_claimed == null && !_backDrag) return true;
    if (_backDrag && !_wide && widget.route.animation!.value < 0.7) {
      return false;
    }
    // Nothing more comes of this drag: [_decided] stays set until the next.
    _onCancel();
    return true;
  }

  void _snapBack() {
    final from = _dx.value;
    final anim = CurvedAnimation(parent: _cancel, curve: Curves.easeOut);
    void tick() => _dx.value = from * (1 - anim.value);
    _cancel
      ..removeListener(tick)
      ..addListener(tick)
      ..forward(from: 0).whenCompleteOrCancel(() {
        _cancel.removeListener(tick);
        anim.dispose();
      });
  }

  void _close() {
    if (!widget.route.isCurrent || _swipe.dragging) return;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final animation = widget.route.animation!;
    final sliding = widget.route.sliding;
    final wide = _wide = WindowClass.of(context).splitDetail;
    Widget page = FadeTransition(opacity: _contentOpacity, child: widget.child);

    // Always the same widgets around the page, so starting or ending a drag
    // never rebuilds the page itself.
    page = ListenableBuilder(
      listenable: _pageMotion,
      child: page,
      builder: (context, child) {
        final width = MediaQuery.sizeOf(context).width;
        var tx = 0.0;
        var scale = 1.0;
        if (sliding.value) {
          tx = (1 - animation.value) * width;
        } else if (_dx.value != 0) {
          tx = _dx.value;
          scale = 1 - 0.023 * math.min(tx / width / 0.3, 1);
        }
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(tx, 0, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1),
          child: PageEdgeShadow(visible: sliding.value, child: child!),
        );
      },
    );

    return DetailScope(
      state: this,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _close,
          const SingleActivator(LogicalKeyboardKey.backspace): _close,
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _close,
        },
        child: Focus(
          autofocus: true,
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons & kBackMouseButton != 0) _close();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Dim the waterfall: 50 % on phones, lighter on desktop.
                // Gone while a back swipe uncovers it, as on Xiaohongshu.
                IgnorePointer(
                  ignoring: !wide,
                  child: GestureDetector(
                    onTap: wide ? _close : null,
                    child: ListenableBuilder(
                      listenable: _dimMotion,
                      builder: (context, _) => ColoredBox(
                        color: Colors.black.withValues(
                            alpha: sliding.value
                                ? 0
                                : (wide ? 0.35 : Motion.dimDetail) *
                                    animation.value),
                      ),
                    ),
                  ),
                ),
                RawGestureDetector(
                  behavior: HitTestBehavior.translucent,
                  gestures: {
                    HorizontalDragGestureRecognizer: backSwipeRecognizer(
                      onStart: _onStart,
                      onUpdate: _onUpdate,
                      onEnd: _onEnd,
                      onCancel: _onCancel,
                    ),
                  },
                  child: page,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [page] as a detail route sized for the window.
Future<T?> pushDetail<T>(BuildContext context, WidgetBuilder page) {
  final wide = WindowClass.of(context).splitDetail;
  return Navigator.of(context).push<T>(DetailRoute<T>(builder: page, wide: wide));
}

/// Like [pushDetail], but the detail on screen goes once the new one is in.
Future<T?> replaceDetail<T>(BuildContext context, WidgetBuilder page) {
  final wide = WindowClass.of(context).splitDetail;
  return Navigator.of(context).pushReplacement<T, void>(
    DetailRoute<T>(builder: page, wide: wide),
  );
}
