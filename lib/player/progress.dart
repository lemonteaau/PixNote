import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One bar per image of a multi-image work along the bottom. While playing,
/// the current bar fills as its time runs; browsing by hand (paused), every
/// bar up to the image on screen is lit.
class SegmentedProgress extends StatefulWidget {
  const SegmentedProgress({
    super.key,
    required this.count,
    required this.current,
    required this.countdown,
    required this.paused,
    required this.loading,
  });

  final int count;
  final int current;
  final Animation<double> countdown;
  final bool paused;
  final bool loading;

  @override
  State<SegmentedProgress> createState() => _SegmentedProgressState();
}

class _SegmentedProgressState extends State<SegmentedProgress>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _syncSweep();
  }

  @override
  void didUpdateWidget(SegmentedProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSweep();
  }

  void _syncSweep() {
    if (widget.loading && !_sweep.isAnimating) {
      _sweep.repeat();
    } else if (!widget.loading && _sweep.isAnimating) {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${widget.current + 1} / ${widget.count}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxVisible = (constraints.maxWidth / 28).floor().clamp(5, 12);
          return AnimatedBuilder(
            animation: Listenable.merge([widget.countdown, _sweep]),
            builder: (context, _) => CustomPaint(
              key: const ValueKey('player-segments'),
              size: Size(constraints.maxWidth, 3),
              painter: SegmentsPainter(
                count: widget.count,
                current: widget.current,
                progress: widget.loading ? 0 : widget.countdown.value,
                paused: widget.paused,
                sweep: widget.loading ? _sweep.value : null,
                maxVisible: maxVisible,
              ),
            ),
          );
        },
      ),
    );
  }
}

class SegmentsPainter extends CustomPainter {
  const SegmentsPainter({
    required this.count,
    required this.current,
    required this.progress,
    this.paused = false,
    this.sweep,
    this.maxVisible = 12,
  });

  final int count;
  final int current;
  final double progress;
  final bool paused;

  /// The phase of the loading sweep on the current bar, while it loads.
  final double? sweep;
  final int maxVisible;

  static const _gap = 4.0;

  /// The bars on screen: image index, width weight and opacity. With more
  /// images than fit, a window around the current one shows, and the two
  /// bars at an edge with more beyond it shrink and fade.
  List<(int index, double weight, double opacity)> get visibleBars {
    if (count <= maxVisible) {
      return [for (var i = 0; i < count; i++) (i, 1.0, 1.0)];
    }
    final start = (current - maxVisible ~/ 2)
        .clamp(0, count - maxVisible)
        .toInt();
    final end = start + maxVisible;
    int fromHiddenEdge(int i) => math.min(
      start > 0 ? i - start : maxVisible,
      end < count ? end - 1 - i : maxVisible,
    );
    return [
      for (var i = start; i < end; i++)
        switch (fromHiddenEdge(i)) {
          0 => (i, 0.45, 0.35),
          1 => (i, 0.75, 0.65),
          _ => (i, 1.0, 1.0),
        },
    ];
  }

  /// How full the bar of image [index] is.
  double fillOf(int index) {
    if (index < current) return 1;
    if (index > current) return 0;
    return paused ? 1 : progress.clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bars = visibleBars;
    final totalWeight = bars.fold(0.0, (sum, bar) => sum + bar.$2);
    final width = size.width - _gap * (bars.length - 1);
    final radius = Radius.circular(size.height / 2);
    const fill = Color(0xF2FFFFFF);
    var left = 0.0;
    for (final (index, weight, opacity) in bars) {
      final barWidth = width * weight / totalWeight;
      final rect = Rect.fromLTWH(left, 0, barWidth, size.height);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(rect, radius));
      canvas.drawRect(
        rect,
        Paint()..color = Color.fromRGBO(255, 255, 255, 0.3 * opacity),
      );
      final amount = fillOf(index);
      if (amount > 0) {
        canvas.drawRect(
          Rect.fromLTWH(left, 0, barWidth * amount, size.height),
          Paint()..color = fill.withValues(alpha: fill.a * opacity),
        );
      }
      final t = sweep;
      if (index == current && t != null) {
        final half = barWidth / 2 * Curves.easeOut.transform(t);
        final center = left + barWidth / 2;
        canvas.drawRect(
          Rect.fromLTRB(center - half, 0, center + half, size.height),
          Paint()..color = Color.fromRGBO(255, 255, 255, 0.8 * (1 - t)),
        );
      }
      canvas.restore();
      left += barWidth + _gap;
    }
  }

  @override
  bool shouldRepaint(SegmentsPainter old) =>
      old.count != count ||
      old.current != current ||
      old.progress != progress ||
      old.paused != paused ||
      old.sweep != sweep ||
      old.maxVisible != maxVisible;
}

/// A single image's time: a thin line across the bottom.
class ProgressPainter extends CustomPainter {
  const ProgressPainter(this.progress, {this.paused = false});

  final double progress;
  final bool paused;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x33FFFFFF),
    );
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * p, size.height),
      Paint()..color = paused ? const Color(0x99FFFFFF) : const Color(0xE6FFFFFF),
    );
  }

  @override
  bool shouldRepaint(ProgressPainter old) =>
      old.progress != progress || old.paused != paused;
}

/// The bottom line while the next image loads: a pulse sweeping out from
/// the middle.
class LoadingLine extends StatefulWidget {
  const LoadingLine({super.key});

  @override
  State<LoadingLine> createState() => _LoadingLineState();
}

class _LoadingLineState extends State<LoadingLine>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(
        painter: _SweepPainter(_c.value),
        size: Size.infinite,
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  const _SweepPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x33FFFFFF),
    );
    final half = size.width / 2 * Curves.easeOut.transform(t);
    final c = size.width / 2;
    canvas.drawRect(
      Rect.fromLTRB(c - half, 0, c + half, size.height),
      Paint()..color = Color.fromRGBO(255, 255, 255, 0.8 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_SweepPainter old) => old.t != t;
}
