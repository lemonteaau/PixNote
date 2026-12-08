import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../widgets/format.dart';
import '../l10n/l10n.dart';

/// The bookmark heart (§16), drawn in code:
/// - on: the old outline shrinks to 0.3 in 100 ms, then the filled heart
///   pops 0.3 → 1.13 → 0.95 → 1.01 → 1.0 (167 / 116 / 117 / 67 ms), with a
///   ring that grows to 1.25× and thins out, and 7 particles flying out;
/// - off: 300 ms, a small bump to 1.08 and back, grey again.
class HeartIcon extends StatefulWidget {
  const HeartIcon({super.key, required this.on, this.size = 24, this.offColor});

  final bool on;
  final double size;
  final Color? offColor;

  @override
  State<HeartIcon> createState() => _HeartIconState();
}

const _ease = Cubic(.33, 0, .67, 1);
const _shrink = Cubic(.75, 0, .65, 1);

class _HeartIconState extends State<HeartIcon> with TickerProviderStateMixin {
  late final _on = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );
  late final _off = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );

  /// 0.3 → 1.13 → 0.95 → 1.01 → 1.0 after the first 100 ms.
  static final _popIn = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 0.3, end: 1.13).chain(CurveTween(curve: _ease)),
      weight: 167,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.13, end: 0.95).chain(CurveTween(curve: _ease)),
      weight: 116,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 0.95, end: 1.01).chain(CurveTween(curve: _ease)),
      weight: 117,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.01, end: 1.0).chain(CurveTween(curve: _ease)),
      weight: 67,
    ),
  ]);

  static final _bump = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 1.08).chain(CurveTween(curve: _ease)),
      weight: 100,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.08, end: 1.0).chain(CurveTween(curve: _ease)),
      weight: 200,
    ),
  ]);

  @override
  void didUpdateWidget(HeartIcon old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) {
      if (widget.on) {
        _off.value = 1;
        _on.forward(from: 0);
      } else {
        _on.value = 1;
        _off.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _on.dispose();
    _off.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offColor = widget.offColor ?? Palette.text(context, 0);
    return AnimatedBuilder(
      animation: Listenable.merge([_on, _off]),
      builder: (context, _) {
        final size = widget.size;
        if (!widget.on) {
          return Transform.scale(
            scale: _bump.transform(_off.value),
            child: Icon(
              Icons.favorite_border_rounded,
              size: size,
              color: offColor,
            ),
          );
        }
        final ms = _on.value * 620;
        Widget heart;
        if (ms < 100) {
          heart = Transform.scale(
            scale: 1 - 0.7 * _shrink.transform(ms / 100),
            child: Icon(
              Icons.favorite_border_rounded,
              size: size,
              color: offColor,
            ),
          );
        } else {
          final t = ((ms - 100) / 467).clamp(0.0, 1.0);
          heart = Transform.scale(
            scale: _popIn.transform(t),
            child: Icon(
              Icons.favorite_rounded,
              size: size,
              color: Palette.accent,
            ),
          );
        }
        if (_on.value >= 1) return heart;
        return CustomPaint(
          painter: _BurstPainter(ms: ms, color: Palette.accent),
          child: heart,
        );
      },
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.ms, required this.color});
  final double ms;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Ring: 100–400 ms, grows to 1.25× and thins to nothing.
    if (ms >= 100 && ms <= 400) {
      final p = (ms - 100) / 300;
      final e = Curves.easeOut.transform(p);
      canvas.drawCircle(
        c,
        r * (0.6 + 0.65 * e),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.01, 2.2 * (1 - p))
          ..color = color.withValues(alpha: 0.8 * (1 - p)),
      );
    }
    // Particles: from 120 ms, about 500 ms, out and smaller.
    if (ms >= 120) {
      final p = ((ms - 120) / 500).clamp(0.0, 1.0);
      if (p < 1) {
        final e = Curves.easeOut.transform(p);
        final paint = Paint()..color = color.withValues(alpha: 1 - p * 0.6);
        for (var k = 0; k < 7; k++) {
          final a = -math.pi / 2 + k * 2 * math.pi / 7;
          final d = r * (0.9 + 0.8 * e);
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * d,
            math.max(0.0, 2.0 * (1 - p)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.ms != ms;
}

/// Heart + count used in action bars. [initial] is what the server said;
/// [state] is the live toggle from [Toggles]. Long press opens the
/// public / private choice when [onLongPress] is given.
class HeartAction extends StatelessWidget {
  const HeartAction({
    super.key,
    required this.state,
    required this.initial,
    required this.count,
    required this.onTap,
    this.onLongPress,
    this.size = 24,
    this.vertical = false,
  });

  final ValueNotifier<bool> state;
  final bool initial;
  final int? count;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double size;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: state,
      builder: (context, on, _) {
        final base = count;
        final shown = base == null
            ? null
            : base + (on == initial ? 0 : (on ? 1 : -1));
        final label = Text(
          shown == null || shown <= 0 ? l10n.bookmark : compactCount(shown),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Palette.text(context, 1),
            fontFeatures: tabular,
          ),
        );
        final icon = HeartIcon(on: on, size: size);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: onLongPress == null
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  onLongPress!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: vertical
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [icon, const SizedBox(height: 2), label],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [icon, const SizedBox(width: 4), label],
                  ),
          ),
        );
      },
    );
  }
}

/// Big hearts that pop where the user double-tapped (§16): 1.5 s each,
/// 0–167 ms up to 1.12, back to 1.0 by 267 ms, then 417–1000 ms float up,
/// shrink and fade; a little tilt each. Several can overlap.
class HeartBurstLayer extends StatefulWidget {
  const HeartBurstLayer({super.key, this.size = 96});
  final double size;

  @override
  State<HeartBurstLayer> createState() => HeartBurstLayerState();
}

class HeartBurstLayerState extends State<HeartBurstLayer>
    with TickerProviderStateMixin {
  final _bursts = <_Burst>[];
  final _rnd = math.Random();

  void add(Offset at) {
    final c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    final b = _Burst(at, c, (-11 + _rnd.nextDouble() * 17) * math.pi / 180);
    setState(() => _bursts.add(b));
    c.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _bursts.remove(b));
      c.dispose();
    });
  }

  /// [add] at a position in global coordinates.
  void addGlobal(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    add(box.globalToLocal(global));
  }

  @override
  void dispose() {
    for (final b in _bursts) {
      b.c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final b in _bursts)
            AnimatedBuilder(
              animation: b.c,
              builder: (context, _) {
                final ms = b.c.value * 1000;
                double scale;
                double dy = 0;
                double opacity = 1;
                if (ms < 167) {
                  scale = 0.6 + 0.52 * Curves.easeOut.transform(ms / 167);
                } else if (ms < 267) {
                  scale =
                      1.12 -
                      0.12 * Curves.easeInOut.transform((ms - 167) / 100);
                } else if (ms < 417) {
                  scale = 1.0;
                } else {
                  final p = Curves.easeIn.transform((ms - 417) / 583);
                  scale = 1.0 - 0.45 * p;
                  dy = -s * 0.9 * p;
                  opacity = 1 - p;
                }
                return Positioned(
                  left: b.at.dx - s / 2,
                  top: b.at.dy - s / 2 + dy,
                  width: s,
                  height: s,
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: b.angle,
                      child: Transform.scale(
                        scale: scale,
                        child: Icon(
                          Icons.favorite_rounded,
                          size: s,
                          color: Palette.accent,
                          shadows: const [
                            Shadow(color: Color(0x33000000), blurRadius: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Burst {
  _Burst(this.at, this.c, this.angle);
  final Offset at;
  final AnimationController c;
  final double angle;
}

/// The small heart under a feed card: a thin outline, or filled when
/// bookmarked. Measured on Xiaohongshu's feed (iPhone Air, 2026-12-06):
/// about 12 × 11 pt of heart in a 16 pt box, a 1.2 pt line, straight sides
/// meeting in a point.
class CardHeart extends StatelessWidget {
  const CardHeart({
    super.key,
    required this.filled,
    required this.color,
    this.size = 16,
  });

  final bool filled;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _CardHeartPainter(filled: filled, color: color),
    );
  }
}

class _CardHeartPainter extends CustomPainter {
  const _CardHeartPainter({required this.filled, required this.color});

  final bool filled;
  final Color color;

  /// On a 24-unit grid: 20 wide (2–22), 18 tall (3–21), centred on 12, 12.
  static final _path = Path()
    ..moveTo(12, 21)
    ..lineTo(3.6, 12.9)
    ..cubicTo(2.5, 11.8, 2, 10.3, 2, 8.6)
    ..cubicTo(2, 5.5, 4.4, 3, 7.4, 3)
    ..cubicTo(9.3, 3, 11, 4, 12, 5.6)
    ..cubicTo(13, 4, 14.7, 3, 16.6, 3)
    ..cubicTo(19.6, 3, 22, 5.5, 22, 8.6)
    ..cubicTo(22, 10.3, 21.5, 11.8, 20.4, 12.9)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    // The heart's own width is 3/4 of the box.
    final s = size.width * 0.75 / 20;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(s)
      ..translate(-12, -12);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    if (filled) {
      paint.style = PaintingStyle.fill;
    } else {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.075 / s
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(_path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardHeartPainter old) =>
      old.filled != filled || old.color != color;
}

/// Calls [onDoubleTap] (with the global position) for two quick taps close
/// together anywhere over [child], blank space included. It only listens to
/// pointers and never joins the gesture arena, so single taps on tags and
/// links inside still fire at once; a DoubleTapGestureRecognizer would hold
/// every tap for 300 ms first. Xiaohongshu likes a note on a double tap
/// over its text as well as its images.
class DoubleTapCatcher extends StatefulWidget {
  const DoubleTapCatcher({
    super.key,
    required this.onDoubleTap,
    required this.child,
  });

  final ValueChanged<Offset> onDoubleTap;
  final Widget child;

  @override
  State<DoubleTapCatcher> createState() => _DoubleTapCatcherState();
}

class _DoubleTapCatcherState extends State<DoubleTapCatcher> {
  int? _pointer;
  Offset _downAt = Offset.zero;
  Duration _downTime = Duration.zero;
  bool _moved = false;
  Offset? _lastTapAt;
  Duration? _lastTapTime;

  void _down(PointerDownEvent e) {
    if (_pointer != null) {
      // A second finger: not a tap.
      _pointer = null;
      _lastTapTime = null;
      return;
    }
    _pointer = e.pointer;
    _downAt = e.position;
    _downTime = e.timeStamp;
    _moved = false;
    if (_lastTapTime != null &&
        e.timeStamp - _lastTapTime! > kDoubleTapTimeout) {
      _lastTapTime = null;
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer == _pointer && (e.position - _downAt).distance > kTouchSlop) {
      _moved = true;
    }
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final tap = !_moved && e.timeStamp - _downTime < kLongPressTimeout;
    if (!tap) {
      _lastTapTime = null;
      return;
    }
    final last = _lastTapTime;
    if (last != null &&
        e.timeStamp - last <= kDoubleTapTimeout &&
        (e.position - _lastTapAt!).distance <= kDoubleTapSlop) {
      _lastTapTime = null;
      widget.onDoubleTap(e.position);
    } else {
      _lastTapTime = e.timeStamp;
      _lastTapAt = e.position;
    }
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _lastTapTime = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _cancel,
    child: widget.child,
  );
}
