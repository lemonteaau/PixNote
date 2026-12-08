import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'back_keys.dart';
import 'motion.dart';

/// Ordinary pushed pages (author, settings, …), spec §2.1 `pushPage`:
/// push 220 ms linearToEaseOut with the page below sliding 30 % left; the
/// back button pops in about 160 ms; swiping right anywhere on the page goes
/// back, and on release the rest runs on a spring that keeps the finger's
/// speed. Replaces CupertinoPageRoute's 500 ms default.
class PixPageRoute<T> extends PageRoute<T> {
  PixPageRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Duration get transitionDuration => Motion.pushPage;

  /// Another pushed page slides this one aside. A detail route opening on
  /// top leaves it in place, but hands down a transition (its
  /// `delegatedTransition`) so a back swipe there can slide this page too.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is PixPageRoute ||
      (nextRoute is ModalRoute && nextRoute.delegatedTransition != null);

  @override
  Duration get reverseTransitionDuration => Motion.popPageButton;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return _SwipeBack(route: this, child: BackKeys(child: builder(context)));
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    return PushTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      linear: navigator?.userGestureInProgress ?? false,
      child: child,
    );
  }

  AnimationController? get routeController => controller;
}

/// Slide in from the right with a shadow on the left edge; slide 30 % left
/// when covered. While a back swipe is in progress ([linear]) both follow
/// the finger exactly, like iOS.
///
/// Stateful so the curves are made once, not on every frame: a
/// [CurvedAnimation] made in `build` leaves a status listener on the route's
/// animation each time.
class PushTransition extends StatefulWidget {
  const PushTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
    this.linear = false,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final bool linear;
  final Widget child;

  @override
  State<PushTransition> createState() => _PushTransitionState();
}

class _PushTransitionState extends State<PushTransition> {
  static final _enter =
      Tween(begin: const Offset(1, 0), end: Offset.zero);
  static final _parallax =
      Tween(begin: Offset.zero, end: const Offset(-Motion.pushParallax, 0));

  late CurvedAnimation _primary = _curve(widget.animation);
  late CurvedAnimation _secondary = _curve(widget.secondaryAnimation);

  static CurvedAnimation _curve(Animation<double> parent) => CurvedAnimation(
        parent: parent,
        curve: Curves.linearToEaseOut,
        reverseCurve: Curves.easeInToLinear,
      );

  @override
  void didUpdateWidget(PushTransition old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      _primary.dispose();
      _primary = _curve(widget.animation);
    }
    if (old.secondaryAnimation != widget.secondaryAnimation) {
      _secondary.dispose();
      _secondary = _curve(widget.secondaryAnimation);
    }
  }

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.linear ? widget.animation : _primary;
    final secondary = widget.linear ? widget.secondaryAnimation : _secondary;
    return SlideTransition(
      position: _parallax.animate(secondary),
      child: SlideTransition(
        position: _enter.animate(primary),
        child: PageEdgeShadow(child: widget.child),
      ),
    );
  }
}

/// The soft shadow just left of a page that is sliding over another, as on
/// iOS and Xiaohongshu: about 10 pt wide, 9 % black at the page edge
/// (measured on an iPhone Air screenshot). Painted outside the page, so it
/// only shows while the page is moved right.
class PageEdgeShadow extends StatelessWidget {
  const PageEdgeShadow({super.key, required this.child, this.visible = true});

  final Widget child;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned(
          left: -Motion.edgeShadowWidth,
          top: 0,
          bottom: 0,
          width: Motion.edgeShadowWidth,
          child: IgnorePointer(
            child: visible
                ? const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0x00000000), Color(0x18000000)],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

/// Theme-wide transitions so the home page (and any MaterialPageRoute) also
/// gets the parallax when something is pushed on top of it.
class PixTransitionsBuilder extends PageTransitionsBuilder {
  const PixTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondaryAnimation,
      Widget child) {
    return PushTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      linear: route.navigator?.userGestureInProgress ?? false,
      child: child,
    );
  }
}

Future<T?> pushPage<T>(BuildContext context, WidgetBuilder builder) =>
    Navigator.of(context).push<T>(PixPageRoute<T>(builder: builder));

/// Runs an iOS-style interactive pop on a route's own controller: the page
/// follows the finger 1:1, the page below follows through its secondary
/// animation, and on release a spring that keeps the finger's speed either
/// finishes the pop or puts the page back.
///
/// Leaves when released past half the width, or flung right; a fling left
/// keeps the page. A new drag can catch the page while it springs back.
class SwipeBackDriver {
  SwipeBackDriver({
    required this.route,
    required this.controller,
    this.onSettled,
  });

  final PageRoute<dynamic> route;
  final AnimationController controller;

  /// The page sprang back into place and the gesture is over.
  final VoidCallback? onSettled;

  /// ω = 50, critically damped (§2.1 pushPage: ω 45–60).
  static const _spring =
      SpringDescription(mass: 1, stiffness: 2500, damping: 100);
  static const _tolerance = Tolerance(distance: 0.001, velocity: 0.01);

  NavigatorState? _nav;
  bool _dragging = false;
  bool _settling = false;
  bool _committed = false;
  int _run = 0;

  bool get dragging => _dragging;

  /// Whether a drag starting now would move the page.
  bool get canStart {
    if (_committed || _dragging) return false;
    if (_settling) return true;
    return route.isCurrent && route.canPop && controller.isCompleted;
  }

  void start() {
    if (!canStart) return;
    if (_settling) {
      // Catch the page mid-spring; the navigator's gesture is still open.
      _run++;
      _settling = false;
      controller.stop();
    } else {
      _nav = route.navigator;
      _nav!.didStartUserGesture();
    }
    _dragging = true;
  }

  void update(double dx, double width) {
    if (!_dragging || width <= 0) return;
    controller.value = (controller.value - dx / width).clamp(0.0, 1.0);
  }

  /// Returns whether the page is leaving.
  bool end(double velocity, double width) {
    if (!_dragging) return false;
    _dragging = false;
    final progress = 1 - controller.value;
    final commit = velocity.abs() >= Motion.swipeBackFling
        ? velocity > 0
        : progress > Motion.swipeBackCommit;
    final v = width > 0 ? -velocity / width : 0.0;
    if (commit) {
      _committed = true;
      // Popped while the navigator's gesture is open: no Hero flight, the
      // page just finishes sliding out.
      _nav!.pop();
      if (!controller.isAnimating) {
        _finish();
        return true;
      }
      _settle(controller.animateBackWith(SpringSimulation(
          _spring, controller.value, 0, v,
          tolerance: _tolerance)));
    } else {
      _settle(controller.animateWith(SpringSimulation(
          _spring, controller.value, 1, v,
          tolerance: _tolerance)));
    }
    return commit;
  }

  void _settle(TickerFuture future) {
    _settling = true;
    final run = ++_run;
    future.whenCompleteOrCancel(() {
      if (run == _run) _finish();
    });
  }

  void _finish() {
    _settling = false;
    _nav?.didStopUserGesture();
    _nav = null;
    if (!_committed) onSettled?.call();
  }

  /// The page went away mid-drag: close the navigator's gesture so the app
  /// does not stay frozen.
  void dispose() {
    if (_dragging) {
      _dragging = false;
      _nav?.didStopUserGesture();
      _nav = null;
    }
  }
}

/// Full-screen horizontal drag recognizer for back swipes. Drags count from
/// the touch-down point, so the page stays under the finger instead of
/// trailing it by the touch slop.
GestureRecognizerFactory<HorizontalDragGestureRecognizer> backSwipeRecognizer({
  required GestureDragStartCallback onStart,
  required GestureDragUpdateCallback onUpdate,
  required GestureDragEndCallback onEnd,
  required GestureDragCancelCallback onCancel,
}) {
  return GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
    () => HorizontalDragGestureRecognizer(supportedDevices: const {
      PointerDeviceKind.touch,
      PointerDeviceKind.stylus,
      PointerDeviceKind.trackpad,
    }),
    (r) => r
      ..dragStartBehavior = DragStartBehavior.down
      ..onStart = onStart
      ..onUpdate = onUpdate
      ..onEnd = onEnd
      ..onCancel = onCancel,
  );
}

class _SwipeBack extends StatefulWidget {
  const _SwipeBack({required this.route, required this.child});
  final PixPageRoute route;
  final Widget child;

  @override
  State<_SwipeBack> createState() => _SwipeBackState();
}

class _SwipeBackState extends State<_SwipeBack> {
  late final _driver = SwipeBackDriver(
    route: widget.route,
    controller: widget.route.routeController!,
  );

  double get _width => context.size?.width ?? 0;

  @override
  void dispose() {
    _driver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        HorizontalDragGestureRecognizer: backSwipeRecognizer(
          onStart: (_) => _driver.start(),
          onUpdate: (d) => _driver.update(d.delta.dx, _width),
          onEnd: (d) => _driver.end(d.velocity.pixelsPerSecond.dx, _width),
          onCancel: () => _driver.end(0, _width),
        ),
      },
      child: widget.child,
    );
  }
}
