import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// One step of a pinch or pan: the point between the fingers (on the
/// screen), how far it moved and how much the fingers spread
/// since the last step.
class PinchStep {
  const PinchStep(this.focal, this.delta, this.scale);

  final Offset focal;
  final Offset delta;
  final double scale;
}

/// Two-finger pinches that start the moment the second finger lands.
///
/// Flutter's own scale gesture has to win against the drags around it (the
/// pager, drag-to-close, the page's scrolling, the back swipe), and it needs
/// the fingers to spread about 36 pt first, while a drag takes over after one
/// finger moved 18. With a still thumb, or a second finger that lands a
/// little late, it never won and the pinch did nothing.
///
/// So the fingers are followed from the raw pointer events here, and a
/// recognizer takes the gesture arena as soon as two of them are down, which
/// keeps taps and undecided drags out. A drag that already took the first
/// finger has to be stopped by the owner in [onStart].
///
/// It sits outside the scroll view around the image, not in it: while a
/// scroll view moves, its children get no touches. During a back swipe the
/// whole page gets none, so once a finger is down, others that land are
/// picked up wherever they are ([_onAnywhere]).
///
/// With [pan], one finger (or the mouse) moves the image too. Trackpad
/// pinches come through the same callbacks.
class PinchDetector extends StatefulWidget {
  const PinchDetector({
    super.key,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.child,
    this.pan = false,
    this.canStart,
  });

  /// One finger counts as well: the image is zoomed in.
  final bool pan;

  /// Asked with the focal point when a gesture would start; false leaves it
  /// alone.
  final bool Function(Offset focal)? canStart;

  /// Gets the focal point.
  final ValueChanged<Offset> onStart;
  final ValueChanged<PinchStep> onUpdate;

  /// Gets the speed of the last finger, in pt/s; zero after a pinch.
  final ValueChanged<Offset> onEnd;
  final Widget child;

  @override
  State<PinchDetector> createState() => _PinchDetectorState();
}

class _PinchDetectorState extends State<PinchDetector> {
  /// Fingers (or the pressed mouse) on the image, in landing order.
  final _down = <int, Offset>{};
  bool _active = false;

  /// Fingers this widget was not hit by, see [_onAnywhere].
  final _missed = <int>{};
  bool _listening = false;

  /// This touch was a pinch at some point: lifting the fingers one after the
  /// other must not fling the image.
  bool _pinched = false;
  Offset _focal = Offset.zero;
  double _span = 0;
  VelocityTracker? _speed;

  /// A single finger has to move this far before the image follows, so a tap
  /// on a zoomed image does not nudge it.
  static const _panSlop = 6.0;

  // Trackpad.
  bool _pad = false;
  double _padScale = 1;

  (Offset, double) _measure() {
    var c = Offset.zero;
    for (final p in _down.values) {
      c += p;
    }
    c = c / _down.length.toDouble();
    var span = 0.0;
    for (final p in _down.values) {
      span += (p - c).distance;
    }
    return (c, span / _down.length);
  }

  /// A finger landed or left: go on from here without a jump.
  void _rebase() {
    if (_down.isEmpty) return;
    final (f, s) = _measure();
    _focal = f;
    _span = s;
  }

  bool _start(Offset at) {
    if (_active) return true;
    if (!(widget.canStart?.call(at) ?? true)) return false;
    _active = true;
    widget.onStart(at);
    return true;
  }

  void _end(Offset speed) {
    if (!_active) return;
    _active = false;
    widget.onEnd(speed);
  }

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) {
      return;
    }
    if (_down.isEmpty) _pinched = false;
    _down[e.pointer] = e.position;
    if (e.kind == PointerDeviceKind.touch) _listen(true);
    _rebase();
    _speed = VelocityTracker.withKind(e.kind)
      ..addPosition(e.timeStamp, e.position);
    if (_down.length >= 2 && _start(_focal)) _pinched = true;
  }

  void _onMove(PointerMoveEvent e) {
    if (!_down.containsKey(e.pointer)) return;
    _down[e.pointer] = e.position;
    _speed?.addPosition(e.timeStamp, e.position);
    if (!_active) {
      if (_down.length != 1 || !widget.pan) return;
      if ((e.position - _focal).distance < _panSlop) return;
      // From here, not from the press: no jump by the slop.
      _rebase();
      _start(_focal);
      return;
    }
    final (f, s) = _measure();
    final scale = _down.length >= 2 && _span > 1 && s > 1 ? s / _span : 1.0;
    final step = PinchStep(f, f - _focal, scale);
    _focal = f;
    _span = s;
    widget.onUpdate(step);
  }

  void _listen(bool on) {
    if (on == _listening) return;
    _listening = on;
    final router = GestureBinding.instance.pointerRouter;
    on
        ? router.addGlobalRoute(_onAnywhere)
        : router.removeGlobalRoute(_onAnywhere);
  }

  /// Runs after the widgets under the pointer had the event: a new finger
  /// not known by now is one they were not allowed to see.
  void _onAnywhere(PointerEvent e) {
    if (e is PointerDownEvent) {
      if (e.kind != PointerDeviceKind.touch || _down.containsKey(e.pointer)) {
        return;
      }
      _missed.add(e.pointer);
      _onDown(e);
    } else if (_missed.contains(e.pointer)) {
      if (e is PointerMoveEvent) _onMove(e);
      if (e is PointerUpEvent || e is PointerCancelEvent) _onUp(e);
    }
  }

  @override
  void dispose() {
    _listen(false);
    super.dispose();
  }

  void _onUp(PointerEvent e) {
    if (_down.remove(e.pointer) == null) return;
    _missed.remove(e.pointer);
    if (_down.isEmpty) _listen(false);
    if (_down.isEmpty) {
      final v = _pinched || e is PointerCancelEvent
          ? Offset.zero
          : _speed?.getVelocity().pixelsPerSecond ?? Offset.zero;
      _end(v);
      return;
    }
    // One finger left of a pinch: it goes on moving a zoomed image.
    if (_down.length == 1 && !widget.pan) _end(Offset.zero);
    _rebase();
  }

  void _onPadStart(PointerPanZoomStartEvent e) {
    _pad = true;
    _padScale = 1;
    _pinched = false;
    if (widget.pan) _start(e.position);
  }

  void _onPadUpdate(PointerPanZoomUpdateEvent e) {
    if (!_pad) return;
    if (!_active) {
      if ((e.scale - 1).abs() < _PinchClaim.padSlop) return;
      if (!_start(e.position)) {
        _pad = false;
        return;
      }
      _pinched = true;
      _padScale = e.scale;
      return;
    }
    final scale = _padScale > 0 ? e.scale / _padScale : 1.0;
    _padScale = e.scale;
    widget.onUpdate(PinchStep(e.position, e.panDelta, scale));
  }

  void _onPadEnd(PointerPanZoomEndEvent e) {
    if (_pad && _down.isEmpty) _end(Offset.zero);
    _pad = false;
  }

  @override
  Widget build(BuildContext context) {
    // The Listener inside the recognizer: it hears every event first, so
    // the claim can go by whether a pinch has started.
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _PinchClaim: GestureRecognizerFactoryWithHandlers<_PinchClaim>(
          _PinchClaim.new,
          (r) => r.pinching = () => _active,
        ),
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        onPointerPanZoomStart: _onPadStart,
        onPointerPanZoomUpdate: _onPadUpdate,
        onPointerPanZoomEnd: _onPadEnd,
        child: widget.child,
      ),
    );
  }
}

/// Wins the arena for every finger once two are down (or the trackpad
/// pinches), so no tap or drag comes out of a pinch. Does nothing itself.
class _PinchClaim extends OneSequenceGestureRecognizer {
  _PinchClaim()
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        },
      );

  /// How much a trackpad pinch has to scale before it counts as one.
  static const padSlop = 0.03;

  bool Function() pinching = () => false;
  final _fingers = <int>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _fingers.add(event.pointer);
    if (_fingers.length >= 2 && pinching()) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    startTrackingPointer(event.pointer, event.transform);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerPanZoomUpdateEvent &&
        (event.scale - 1).abs() >= padSlop &&
        pinching()) {
      resolve(GestureDisposition.accepted);
    }
    if (event is PointerUpEvent ||
        event is PointerCancelEvent ||
        event is PointerPanZoomEndEvent) {
      _fingers.remove(event.pointer);
      // A finger alone never was a pinch: leave it to the tap.
      resolvePointer(event.pointer, GestureDisposition.rejected);
      stopTrackingPointer(event.pointer);
    }
  }

  // A drag that took the first finger does not end the sequence: the second
  // finger still makes it a pinch. So keep following the finger.
  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) => _fingers.clear();

  @override
  String get debugDescription => 'pinch';
}

/// Pinch-to-zoom for one full-screen image (§10): 1×–[maxScale], with a
/// little give past both ends, momentum when panning, and the image kept
/// against the screen edges. [content] is the image's size at 1×, centred in
/// [viewport]; the letterbox around it does not count as image, so a zoomed
/// picture cannot be pushed out of sight.
///
/// The fingers come from a [PinchDetector] around the pager, through
/// [ZoomViewState.pinchStart], [ZoomViewState.pinchUpdate] and
/// [ZoomViewState.pinchEnd]; the wheel is handled here.
class ZoomView extends StatefulWidget {
  const ZoomView({
    super.key,
    required this.controller,
    required this.viewport,
    required this.content,
    required this.child,
    this.maxScale = 4,
  });

  final TransformationController controller;
  final Size viewport;
  final Size content;
  final double maxScale;
  final Widget child;

  @override
  State<ZoomView> createState() => ZoomViewState();
}

class ZoomViewState extends State<ZoomView> with TickerProviderStateMixin {
  late final _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_onSettle);
  late final _fling = AnimationController.unbounded(vsync: this)
    ..addListener(_onFling);

  Matrix4Tween? _tween;
  Offset _flingFrom = Offset.zero;
  Offset _flingDir = Offset.zero;

  /// What the fingers ask for; what shows gives way past the limits.
  double _raw = 1;

  /// Where the fingers last were: the image comes back around that point.
  Offset _focal = Offset.zero;

  TransformationController get _tc => widget.controller;

  // Not getMaxScaleOnAxis: the z axis stays at 1, which would hide a pinch
  // below 1×.
  double get _scale => _tc.value.storage[0];
  Offset get _offset {
    final t = _tc.value.getTranslation();
    return Offset(t.x, t.y);
  }

  static Matrix4 matrix(Offset t, double s) => Matrix4.identity()
    ..translateByDouble(t.dx, t.dy, 0, 1)
    ..scaleByDouble(s, s, 1, 1);

  @override
  void dispose() {
    _settle.dispose();
    _fling.dispose();
    super.dispose();
  }

  void stop() {
    _settle.stop();
    _fling.stop();
  }

  /// [t] moved so that the image at scale [s] covers the screen where it is
  /// big enough to, and is centred where it is not.
  Offset clampOffset(Offset t, double s) {
    double axis(double t, double view, double size) {
      if (size * s <= view) return view * (1 - s) / 2;
      final lead = (view - size) / 2;
      return t.clamp(view - s * (lead + size), -s * lead);
    }

    return Offset(
      axis(t.dx, widget.viewport.width, widget.content.width),
      axis(t.dy, widget.viewport.height, widget.content.height),
    );
  }

  /// Zooms to [scale] around [at], animated.
  void zoomTo(double scale, Offset at) {
    final p = _tc.toScene(at);
    _animateTo(clampOffset(at - p * scale, scale), scale);
  }

  /// Double tap: in at [at], or back to 1×.
  void toggle(Offset at) {
    if (_scale > 1.01) {
      _animateTo(Offset.zero, 1);
      return;
    }
    // A long strip opens to the full width of the screen.
    final fill = widget.viewport.width / math.max(1, widget.content.width);
    zoomTo(math.max(2.5, fill).clamp(1.0, widget.maxScale), at);
  }

  /// Back inside the limits.
  void settle() {
    final s = _scale.clamp(1.0, widget.maxScale);
    final t = s == _scale ? _offset : _focal - _tc.toScene(_focal) * s;
    _animateTo(clampOffset(t, s), s);
  }

  void _animateTo(Offset t, double s) {
    stop();
    _tween = Matrix4Tween(begin: _tc.value, end: matrix(t, s));
    _settle.forward(from: 0);
  }

  void _onSettle() {
    final t = _tween;
    if (t != null) {
      _tc.value = t.transform(Curves.easeOutCubic.transform(_settle.value));
    }
  }

  void _onFling() {
    final want = _flingFrom + _flingDir * _fling.value;
    final got = clampOffset(want, _scale);
    _tc.value = matrix(got, _scale);
    // Stopped by the edge on both axes.
    if ((got - want).distance > 0 &&
        (got.dx != want.dx || _flingDir.dx == 0) &&
        (got.dy != want.dy || _flingDir.dy == 0)) {
      _fling.stop();
    }
  }

  void pinchStart(Offset at) {
    stop();
    _raw = _ungive(_scale);
    _focal = at;
  }

  /// Past the limits the image follows a third of the way.
  double _give(double raw) {
    if (raw < 1) return math.pow(raw, 1 / 3).toDouble();
    if (raw > widget.maxScale) {
      return widget.maxScale *
          math.pow(raw / widget.maxScale, 1 / 3).toDouble();
    }
    return raw;
  }

  /// The other way round: an image caught on its way back.
  double _ungive(double shown) {
    if (shown < 1) return math.pow(shown, 3).toDouble();
    if (shown > widget.maxScale) {
      return widget.maxScale * math.pow(shown / widget.maxScale, 3).toDouble();
    }
    return shown;
  }

  void pinchUpdate(PinchStep u) {
    _focal = u.focal;
    final from = u.focal - u.delta;
    final scene = _tc.toScene(from);
    _raw *= u.scale;
    final s = _give(_raw);
    var t = u.focal - scene * s;
    if (u.scale == 1 && _scale > 1) {
      // Panning: stop at the edges, give a third past them.
      final c = clampOffset(t, s);
      final o = _offset;
      if (c.dx != t.dx) t = Offset(o.dx + u.delta.dx / 3, t.dy);
      if (c.dy != t.dy) t = Offset(t.dx, o.dy + u.delta.dy / 3);
    }
    _tc.value = matrix(t, s);
  }

  void pinchEnd(Offset speed) {
    final s = _scale;
    final out = clampOffset(_offset, s) != _offset;
    if (s < 1 || s > widget.maxScale || out || speed.distance < 80) {
      settle();
      return;
    }
    _flingFrom = _offset;
    _flingDir = speed / speed.distance;
    _fling.animateWith(FrictionSimulation(0.02, 0, speed.distance));
  }

  void _onSignal(PointerSignalEvent e) {
    final factor = switch (e) {
      PointerScrollEvent() => math.exp(-e.scrollDelta.dy / 200),
      PointerScaleEvent() => e.scale,
      _ => 1.0,
    };
    if (factor == 1) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (e) {
      stop();
      final s = (_scale * factor).clamp(1.0, widget.maxScale);
      final p = _tc.toScene(e.position);
      _tc.value = matrix(clampOffset(e.position - p * s, s), s);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: _onSignal,
      child: ValueListenableBuilder<Matrix4>(
        valueListenable: _tc,
        builder: (context, m, child) => Transform(transform: m, child: child),
        child: widget.child,
      ),
    );
  }
}
