import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../image/pixiv_image.dart';
import 'carousel.dart';
import 'detail_route.dart';
import 'pinch.dart';
import 'ugoira_view.dart';
import 'viewer.dart';

/// Spreading two fingers over the detail page's image lifts it off the page:
/// it follows the fingers above everything while the page goes black behind
/// it. Let go zoomed in and that is the full-screen viewer, with the image
/// right where it was left; let go near its own size and it drops back.
///
/// Goes around the page's scroll view, not around the carousel: see
/// [PinchDetector]. Only pinches over the carousel count.
class PinchOpen extends StatefulWidget {
  const PinchOpen({
    super.key,
    required this.carousel,
    required this.illust,
    required this.onOpen,
    required this.child,
    this.scroll,
  });

  final GlobalKey<IllustCarouselState> carousel;
  final Illust illust;

  /// Opens the viewer on a page, from where the image is.
  final void Function(int page, ViewerStart from) onOpen;

  /// The page's scroll view, stopped when a pinch starts.
  final ScrollController? scroll;
  final Widget child;

  @override
  State<PinchOpen> createState() => _PinchOpenState();
}

class _PinchOpenState extends State<PinchOpen>
    with SingleTickerProviderStateMixin {
  /// Let go past this and the viewer opens.
  static const _openAt = 1.12;

  late final _back = AnimationController(
    vsync: this,
    duration: Motion.viewerSnapBack,
  )..addListener(_onBack);

  OverlayEntry? _entry;
  CarouselTarget? _target;
  bool _opening = false;

  // Where the image is: every point of the page's image times [_scale],
  // plus [_offset].
  double _raw = 1;
  double _scale = 1;
  Offset _offset = Offset.zero;
  double _fromScale = 1;
  Offset _fromOffset = Offset.zero;

  double get _backdrop => ((_scale - 1) / 0.6).clamp(0.0, 1.0);

  Rect _place(Rect r) => Rect.fromLTWH(
    r.left * _scale + _offset.dx,
    r.top * _scale + _offset.dy,
    r.width * _scale,
    r.height * _scale,
  );

  @override
  void dispose() {
    _back.dispose();
    _entry?.remove();
    _entry?.dispose();
    super.dispose();
  }

  bool _canStart(Offset focal) {
    if (_opening) return false;
    // Caught on its way back.
    if (_entry != null) return true;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    if (route?.animation?.isCompleted == false) {
      // Fine while a back swipe that barely started gives way (below).
      if (!(DetailScope.maybeOf(context)?.dragging ?? false)) return false;
    }
    final target = widget.carousel.currentState?.pinchTarget();
    if (target == null || !target.box.contains(focal)) return false;
    return DetailScope.maybeOf(context)?.yieldDrag() ?? true;
  }

  void _start(Offset focal) {
    _back.stop();
    final scroll = widget.scroll;
    if (scroll != null &&
        scroll.hasClients &&
        scroll.position.isScrollingNotifier.value) {
      // Ends the drag or fling where it is.
      scroll.jumpTo(scroll.offset);
    }
    if (_entry != null) {
      _raw = _scale;
      return;
    }
    final carousel = widget.carousel.currentState!;
    _target = carousel.pinchTarget();
    _raw = _scale = 1;
    _offset = Offset.zero;
    _entry = OverlayEntry(builder: _overlay);
    Overlay.of(context).insert(_entry!);
    carousel.lifted.value = true;
  }

  void _update(PinchStep u) {
    if (_entry == null) return;
    final to = u.focal;
    final from = to - u.delta;
    final scene = (from - _offset) / _scale;
    _raw *= u.scale;
    // Smaller than on the page, it only gives a little.
    _scale = _raw < 1 ? math.pow(_raw, 1 / 3).toDouble() : math.min(_raw, 6.0);
    _offset = to - scene * _scale;
    _entry!.markNeedsBuild();
  }

  void _end(Offset _) {
    if (_entry == null) return;
    if (_scale < _openAt) {
      _fromScale = _scale;
      _fromOffset = _offset;
      _back.forward(from: 0).then((_) => _drop());
      return;
    }
    _opening = true;
    final t = _target!;
    widget.onOpen(
      t.page,
      ViewerStart(rect: _place(t.image), backdrop: _backdrop),
    );
    // The viewer has the same image in the same place once it has painted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _drop();
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void _onBack() {
    final t = Curves.easeOutCubic.transform(_back.value);
    _scale = lerpDouble(_fromScale, 1, t)!;
    _offset = Offset.lerp(_fromOffset, Offset.zero, t)!;
    _entry?.markNeedsBuild();
  }

  void _drop() {
    _opening = false;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    _target = null;
    widget.carousel.currentState?.lifted.value = false;
  }

  Widget _overlay(BuildContext context) {
    final t = _target!;
    final image = _place(t.image);
    // On the page the image may be cropped to its box; the rest of it comes
    // in as the page goes black.
    final clip = Rect.lerp(_place(t.image.intersect(t.box)), image, _backdrop)!;
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: _backdrop)),
          ),
          Positioned.fill(
            child: ClipRect(
              clipper: _RectClipper(clip),
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: image,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetImage(
                          thumbImage(t.urls.thumb),
                          placeholder: Colors.transparent,
                          fade: false,
                        ),
                        // The viewer's own provider, so it is ready there.
                        NetImage(
                          pixivImage(
                            t.urls.regular,
                            logicalWidth: size.width,
                            dpr: dpr,
                          ),
                          placeholder: Colors.transparent,
                        ),
                        if (t.page == 0 && widget.illust.isUgoira)
                          UgoiraView(illust: widget.illust, fit: BoxFit.cover),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PinchDetector(
      canStart: _canStart,
      onStart: _start,
      onUpdate: _update,
      onEnd: _end,
      child: widget.child,
    );
  }
}

class _RectClipper extends CustomClipper<Rect> {
  const _RectClipper(this.rect);
  final Rect rect;

  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClipper old) => old.rect != rect;
}
