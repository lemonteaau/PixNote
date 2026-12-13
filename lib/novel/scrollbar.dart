import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import 'reader_settings.dart';

/// The reader's scroll thumb on the right edge.
///
/// Its position is the reading progress by text offset ([percent]), not by
/// pixels: the page lays out only what is near the screen, so pixel extents
/// are estimates that drift, while the text offset is exact. Dragging it
/// calls [onSeek] with a 0–1 fraction of the text and shows that fraction
/// beside the thumb.
///
/// It shows while the page moves, while the bars are up ([bars]) and while
/// it is held, then fades out, like the iOS scroll indicator.
class ReaderScrollbar extends StatefulWidget {
  const ReaderScrollbar({
    super.key,
    required this.palette,
    required this.percent,
    required this.bars,
    required this.onSeek,
    this.onSeekStart,
    this.onSeekEnd,
  });

  final ReaderPalette palette;

  /// 0–1, or negative in the header (drawn at the top).
  final ValueListenable<double> percent;
  final Animation<double> bars;
  final ValueChanged<double> onSeek;
  final VoidCallback? onSeekStart;
  final VoidCallback? onSeekEnd;

  static const thumbHeight = 44.0;

  /// Touch width of the thumb; wider than it looks so a thumb can find it.
  static const hitWidth = 36.0;

  @override
  State<ReaderScrollbar> createState() => _ReaderScrollbarState();
}

class _ReaderScrollbarState extends State<ReaderScrollbar> {
  static const _linger = Duration(milliseconds: 1200);
  static const _fade = Duration(milliseconds: 200);

  final _track = GlobalKey();
  Timer? _hide;
  bool _active = false;
  bool _dragging = false;

  /// Where the finger put the thumb; the page's own progress catches up a
  /// frame later and would make the thumb jitter if it led.
  double? _dragFraction;

  @override
  void initState() {
    super.initState();
    widget.percent.addListener(_poke);
    widget.bars.addListener(_onBars);
  }

  @override
  void didUpdateWidget(ReaderScrollbar old) {
    super.didUpdateWidget(old);
    if (old.percent != widget.percent) {
      old.percent.removeListener(_poke);
      widget.percent.addListener(_poke);
    }
    if (old.bars != widget.bars) {
      old.bars.removeListener(_onBars);
      widget.bars.addListener(_onBars);
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.percent.removeListener(_poke);
    widget.bars.removeListener(_onBars);
    super.dispose();
  }

  bool get _barsUp => widget.bars.value > 0.5;
  bool get _shown => _active || _dragging || _barsUp;

  void _onBars() {
    final up = _barsUp;
    if (up != _lastBarsUp) {
      _lastBarsUp = up;
      if (mounted) setState(() {});
    }
  }

  late bool _lastBarsUp = _barsUp;

  /// The page moved: show, and fade out a moment after it stops.
  void _poke() {
    _hide?.cancel();
    _hide = Timer(_linger, () {
      if (mounted) setState(() => _active = false);
    });
    if (!_active && mounted) setState(() => _active = true);
  }

  double _fractionAt(Offset global) {
    final box = _track.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 0;
    final y = box.globalToLocal(global).dy;
    final room = box.size.height - ReaderScrollbar.thumbHeight;
    if (room <= 0) return 0;
    return ((y - ReaderScrollbar.thumbHeight / 2) / room).clamp(0.0, 1.0);
  }

  void _start(DragStartDetails d) {
    HapticFeedback.selectionClick();
    widget.onSeekStart?.call();
    _hide?.cancel();
    setState(() {
      _dragging = true;
      _dragFraction = _fractionAt(d.globalPosition);
    });
    widget.onSeek(_dragFraction!);
  }

  void _update(DragUpdateDetails d) {
    final f = _fractionAt(d.globalPosition);
    if (f == _dragFraction) return;
    setState(() => _dragFraction = f);
    widget.onSeek(f);
  }

  void _end() {
    if (!_dragging) return;
    setState(() {
      _dragging = false;
      _dragFraction = null;
    });
    widget.onSeekEnd?.call();
    _poke();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return LayoutBuilder(
      key: _track,
      builder: (context, box) {
        final room = _nonNeg(box.maxHeight - ReaderScrollbar.thumbHeight);
        return ValueListenableBuilder<double>(
          valueListenable: widget.percent,
          builder: (context, percent, _) {
            final f = _dragFraction ?? percent.clamp(0.0, 1.0);
            final top = room * f;
            return IgnorePointer(
              ignoring: !_shown,
              child: AnimatedOpacity(
                opacity: _shown ? 1 : 0,
                duration: _fade,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: top,
                      right: 0,
                      width: ReaderScrollbar.hitWidth,
                      height: ReaderScrollbar.thumbHeight,
                      child: Semantics(
                        slider: true,
                        value: '${(f * 100).round()}%',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragStart: _start,
                          onVerticalDragUpdate: _update,
                          onVerticalDragEnd: (_) => _end(),
                          onVerticalDragCancel: _end,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: AnimatedContainer(
                              duration: _fade,
                              curve: Curves.easeOut,
                              width: _dragging ? 7 : 4,
                              height: ReaderScrollbar.thumbHeight,
                              margin: const EdgeInsets.only(right: 3),
                              decoration: BoxDecoration(
                                color: _dragging
                                    ? Palette.accent
                                    : p.text(_barsUp ? 2 : 3),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_dragging)
                      Positioned(
                        top: top + ReaderScrollbar.thumbHeight / 2 - 15,
                        right: ReaderScrollbar.hitWidth + 4,
                        height: 30,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            '${(f * 100).round()}%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.text(0),
                              fontFeatures: tabular,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

double _nonNeg(double v) => v < 0 ? 0 : v;
