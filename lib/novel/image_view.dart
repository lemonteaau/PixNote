import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/motion.dart';
import '../detail/pinch.dart';
import '../image/pixiv_image.dart';
import '../l10n/l10n.dart';

/// A plain full-screen view for an illustration inside a novel: black
/// background, pinch or double-tap to zoom, tap / drag down / Esc to close.
Future<void> openNovelImage(BuildContext context, String url) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: null,
      transitionDuration: Motion.viewerOpen,
      reverseTransitionDuration: Motion.viewerFlyBack,
      pageBuilder: (context, animation, secondary) => _ImageView(url: url),
      transitionsBuilder: (context, animation, secondary, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Motion.openDetailCurve,
          reverseCurve: Motion.closeDetailCurve.flipped,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class _ImageView extends StatefulWidget {
  const _ImageView({required this.url});
  final String url;

  @override
  State<_ImageView> createState() => _ImageViewState();
}

class _ImageViewState extends State<_ImageView>
    with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  final _dy = ValueNotifier<double>(0);
  late final _back = AnimationController(
    vsync: this,
    duration: Motion.viewerSnapBack,
  );
  final _view = GlobalKey<ZoomViewState>();
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;
  bool _pinching = false;

  /// The picture's own size once it has loaded; the zoom keeps the picture,
  /// not the black around it, on the screen.
  Size? _natural;
  ImageStream? _stream;
  late final _listener = ImageStreamListener((info, _) {
    final size = Size(
      info.image.width.toDouble(),
      info.image.height.toDouble(),
    );
    info.dispose();
    if (mounted && size != _natural) setState(() => _natural = size);
  }, onError: (_, _) {});

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_zoomChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = _provider.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  ImageProvider get _provider {
    final size = MediaQuery.sizeOf(context);
    return pixivImage(
      widget.url,
      logicalWidth: math.max(size.width, size.height),
      dpr: MediaQuery.devicePixelRatioOf(context),
    );
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _zoom.removeListener(_zoomChanged);
    _zoom.dispose();
    _dy.dispose();
    _back.dispose();
    super.dispose();
  }

  void _zoomChanged() {
    final z = _zoom.value.storage[0] > 1.01;
    if (z != _zoomed) setState(() => _zoomed = z);
  }

  void _close() => Navigator.of(context).maybePop();

  void _pinchStart(Offset at) {
    _view.currentState?.pinchStart(at);
    if (_dy.value != 0) _snapBack();
    if (!_pinching) setState(() => _pinching = true);
  }

  void _pinchEnd(Offset speed) {
    _view.currentState?.pinchEnd(speed);
    if (_pinching) setState(() => _pinching = false);
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_pinching) return;
    _back.stop();
    _dy.value += d.delta.dy;
  }

  void _dragEnd(DragEndDetails d) {
    if (_pinching) return;
    final v = d.velocity.pixelsPerSecond.dy;
    if (_dy.value.abs() > Motion.viewerCloseDistance ||
        v.abs() > Motion.viewerCloseVelocity) {
      _close();
      return;
    }
    _snapBack();
  }

  void _snapBack() {
    final from = _dy.value;
    final anim = CurvedAnimation(parent: _back, curve: Curves.easeOutCubic);
    void tick() => _dy.value = from * (1 - anim.value);
    _back
      ..addListener(tick)
      ..forward(from: 0).whenCompleteOrCancel(() {
        _back.removeListener(tick);
        anim.dispose();
      });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final natural = _natural;
    final image = Image(
      image: _provider,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white54,
                ),
              ),
            ),
      errorBuilder: (context, error, stack) => Center(
        child: Text(
          l10n.imageLoadFailed,
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _close,
        const SingleActivator(LogicalKeyboardKey.backspace): _close,
      },
      child: Focus(
        autofocus: true,
        child: ValueListenableBuilder<double>(
          valueListenable: _dy,
          builder: (context, dy, child) {
            final p = (dy.abs() / (size.height * 0.5)).clamp(0.0, 1.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Colors.black.withValues(alpha: 1 - p * 0.8)),
                Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(scale: 1 - p * 0.15, child: child),
                ),
                Positioned(
                  top: pad.top + 8,
                  left: 8,
                  child: Opacity(
                    opacity: 1 - p,
                    child: IconButton(
                      onPressed: _close,
                      tooltip: l10n.close,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: PinchDetector(
            pan: _zoomed,
            onStart: _pinchStart,
            onUpdate: (u) => _view.currentState?.pinchUpdate(u),
            onEnd: _pinchEnd,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _close,
              onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
              onDoubleTap: () => _view.currentState?.toggle(_doubleTapAt),
              onVerticalDragUpdate: _zoomed ? null : _dragUpdate,
              onVerticalDragEnd: _zoomed ? null : _dragEnd,
              child: ZoomView(
                key: _view,
                controller: _zoom,
                viewport: size,
                content: natural == null
                    ? size
                    : applyBoxFit(BoxFit.contain, natural, size).destination,
                maxScale: 5,
                child: SizedBox.expand(child: image),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
