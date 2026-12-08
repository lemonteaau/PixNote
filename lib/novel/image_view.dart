import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/motion.dart';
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
  Offset? _doubleTapAt;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_zoomChanged);
  }

  @override
  void dispose() {
    _zoom.removeListener(_zoomChanged);
    _zoom.dispose();
    _dy.dispose();
    _back.dispose();
    super.dispose();
  }

  void _zoomChanged() {
    final z = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (z != _zoomed) setState(() => _zoomed = z);
  }

  void _close() => Navigator.of(context).maybePop();

  void _toggleZoom() {
    if (_zoomed) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final at = _doubleTapAt ?? context.size!.center(Offset.zero);
    const s = 2.5;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-at.dx * (s - 1), -at.dy * (s - 1), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  void _dragUpdate(DragUpdateDetails d) {
    _back.stop();
    _dy.value += d.delta.dy;
  }

  void _dragEnd(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond.dy;
    if (_dy.value.abs() > Motion.viewerCloseDistance ||
        v.abs() > Motion.viewerCloseVelocity) {
      _close();
      return;
    }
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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final pad = MediaQuery.paddingOf(context);
    final image = Image(
      image: pixivImage(
        widget.url,
        logicalWidth: math.max(size.width, size.height),
        dpr: dpr,
      ),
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
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
            onDoubleTap: _toggleZoom,
            onVerticalDragUpdate: _zoomed ? null : _dragUpdate,
            onVerticalDragEnd: _zoomed ? null : _dragEnd,
            child: InteractiveViewer(
              transformationController: _zoom,
              minScale: 1,
              maxScale: 5,
              panEnabled: _zoomed,
              child: SizedBox.expand(child: image),
            ),
          ),
        ),
      ),
    );
  }
}
