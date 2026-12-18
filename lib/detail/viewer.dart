import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import 'carousel.dart';
import 'pager_controls.dart';
import 'ugoira_view.dart';

/// Full-screen image viewer (§10): black, Hero from the carousel page
/// (`viewerOpen`), pinch / double-tap zoom 1×–4×, drag down to close at 1×
/// (image follows the finger and shrinks to max(0.26, 1 − d/340), the black
/// fades as 1 − (d/400)²; past 120 or 800/s it flies back, otherwise snaps
/// back). Single tap closes. ←/→ and PageUp/PageDown turn pages on desktop.
/// A mouse drags the pages sideways, turns them with the sideways wheel
/// (the up / down wheel zooms) and gets arrow buttons while it hovers; when
/// the image is zoomed in a drag pans it instead.
Future<void> openViewer(
  BuildContext context, {
  required Illust illust,
  required String heroTag,
  required int initialPage,
  ValueChanged<int>? onPageChanged,
}) {
  return Navigator.of(context).push(
    _ViewerRoute(
      illust: illust,
      heroTag: heroTag,
      initialPage: initialPage,
      onPageChanged: onPageChanged,
    ),
  );
}

class _ViewerRoute extends PageRoute<void> {
  _ViewerRoute({
    required this.illust,
    required this.heroTag,
    required this.initialPage,
    this.onPageChanged,
  });

  final Illust illust;
  final String heroTag;
  final int initialPage;
  final ValueChanged<int>? onPageChanged;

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
  Duration get transitionDuration => Motion.viewerOpen;

  @override
  Duration get reverseTransitionDuration => Motion.viewerFlyBack;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _Viewer(route: this);
  }
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.route});
  final _ViewerRoute route;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with TickerProviderStateMixin {
  late final _pc = PageController(initialPage: widget.route.initialPage);
  late final _controls = PagerControls(_pc);
  late int _page = widget.route.initialPage;
  bool _zoomed = false;

  // Drag-to-close state.
  Offset _drag = Offset.zero;
  Offset _dragStart = Offset.zero;
  bool _dragging = false;
  bool _pastThreshold = false;
  late final _snap = AnimationController(
    vsync: this,
    duration: Motion.viewerSnapBack,
  );
  Offset _snapFrom = Offset.zero;

  bool _closing = false;

  Illust get _illust => widget.route.illust;
  int get _count => math.max(1, _illust.pages.length);

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _snap.addListener(() {
      final t = Curves.easeOutCubic.transform(_snap.value);
      setState(() => _drag = Offset.lerp(_snapFrom, Offset.zero, t)!);
    });
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _restoreChrome();
    _snap.dispose();
    _controls.dispose();
    _pc.dispose();
    super.dispose();
  }

  void _restoreChrome() =>
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return false;
    }
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.backspace) {
      _close();
      return true;
    }
    if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.pageDown) {
      _go(1);
      return true;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.pageUp) {
      _go(-1);
      return true;
    }
    return false;
  }

  void _go(int d) => _controls.turn(_page, _count, d);

  /// The up / down wheel zooms ([InteractiveViewer]), so only the sideways
  /// wheel turns pages here.
  void _wheel(PointerSignalEvent e) => _controls.wheel(
    e,
    page: _page,
    count: _count,
    vertical: false,
    shift: false,
    onTurn: _go,
  );

  void _close() {
    if (_closing) return;
    _closing = true;
    _restoreChrome();
    Navigator.of(context).maybePop();
  }

  void _onDragStart(DragStartDetails d) {
    _snap.stop();
    _dragging = true;
    _pastThreshold = false;
    _dragStart = d.globalPosition - _drag;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    setState(() => _drag = d.globalPosition - _dragStart);
    final past = _drag.dy > Motion.viewerCloseDistance;
    if (past != _pastThreshold) {
      _pastThreshold = past;
      if (past) HapticFeedback.lightImpact();
    }
  }

  void _onDragEnd(DragEndDetails d) {
    _dragging = false;
    final v = d.velocity.pixelsPerSecond.dy;
    if (_drag.dy > Motion.viewerCloseDistance ||
        v > Motion.viewerCloseVelocity) {
      _close();
    } else {
      _snapFrom = _drag;
      _snap.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final size = MediaQuery.sizeOf(context);
    final d = math.max(0.0, _drag.dy);
    final scale = math.max(0.26, 1 - d / 340);
    final bg = (1 - math.pow(d / 400, 2)).clamp(0.0, 1.0).toDouble();
    final chromeVisible = !_dragging && _drag == Offset.zero;

    final pager = PageView.builder(
      controller: _pc,
      physics: _zoomed
          ? const NeverScrollableScrollPhysics()
          : const SpringPagePhysics(pageSpring: Motion.carouselSpring),
      // The spring physics pick the target page (see home_page.dart).
      pageSnapping: false,
      itemCount: _count,
      onPageChanged: (p) {
        // A page comes in at 1×, also when it was turned with a key or an
        // arrow while the last one was zoomed.
        setState(() {
          _page = p;
          _zoomed = false;
        });
        route.onPageChanged?.call(p);
      },
      itemBuilder: (context, p) => _ViewerPage(
        illust: _illust,
        index: p,
        heroTag: pageHeroTag(route.heroTag, p),
        size: size,
        onZoomChanged: (z) {
          if (z != _zoomed) setState(() => _zoomed = z);
        },
        onTap: _close,
        current: p == _page,
        // With Flutter's precise-pointer slop, under the InteractiveViewer's
        // own pan slop (2 px), which would otherwise take every mouse drag.
        mouseDrag: _count > 1
            ? _controls.mouseDrag()
            : const <Type, GestureRecognizerFactory>{},
        onWheel: _wheel,
        transform: p == _page
            ? (Matrix4.identity()
                ..translateByDouble(_drag.dx, _drag.dy, 0, 1)
                ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
                ..scaleByDouble(scale, scale, 1, 1)
                ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1))
            : null,
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: route.animation!,
            builder: (context, _) => ColoredBox(
              color: Colors.black.withValues(
                alpha: bg * route.animation!.value,
              ),
            ),
          ),
          PagerArrows(
            page: _page,
            count: _count,
            onTurn: _go,
            hidden: !chromeVisible,
            opacity: route.animation!,
            child: GestureDetector(
              onVerticalDragStart: _zoomed ? null : _onDragStart,
              onVerticalDragUpdate: _zoomed ? null : _onDragUpdate,
              onVerticalDragEnd: _zoomed ? null : _onDragEnd,
              child: pager,
            ),
          ),
          // Close button and page number.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 8,
            right: 8,
            child: FadeTransition(
              opacity: route.animation!,
              child: AnimatedOpacity(
                opacity: chromeVisible ? 1 : 0,
                duration: const Duration(milliseconds: 120),
                child: Row(
                  children: [
                    _RoundButton(icon: Icons.close_rounded, onTap: _close),
                    const Spacer(),
                    if (_count > 1)
                      Text(
                        '${_page + 1} / $_count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          fontFeatures: tabular,
                        ),
                      ),
                    const Spacer(),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _ViewerPage extends StatefulWidget {
  const _ViewerPage({
    required this.illust,
    required this.index,
    required this.heroTag,
    required this.size,
    required this.onZoomChanged,
    required this.onTap,
    required this.current,
    required this.mouseDrag,
    required this.onWheel,
    this.transform,
  });

  final Illust illust;
  final int index;
  final String heroTag;
  final Size size;
  final ValueChanged<bool> onZoomChanged;
  final VoidCallback onTap;

  /// The page the viewer is on.
  final bool current;

  /// Mouse page turns ([PagerControls]), at 1× only: zoomed in, a mouse drag
  /// pans the image.
  final Map<Type, GestureRecognizerFactory> mouseDrag;
  final ValueChanged<PointerSignalEvent> onWheel;

  /// Drag-to-close transform (only on the current page).
  final Matrix4? transform;

  @override
  State<_ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<_ViewerPage>
    with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final _zoomAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  Animation<Matrix4>? _zoomTween;
  Offset _tapAt = Offset.zero;
  bool _zoomed = false;
  bool _wantOriginal = false;

  /// Zoom changes the viewer is not told about.
  bool _quiet = false;

  @override
  void initState() {
    super.initState();
    _tc.addListener(_onTransform);
    _zoomAnim.addListener(() {
      final t = _zoomTween;
      if (t != null) _tc.value = t.value;
    });
  }

  @override
  void didUpdateWidget(_ViewerPage old) {
    super.didUpdateWidget(old);
    // Turned away from while zoomed in (a key, an arrow): back to 1×. The
    // viewer already takes the new page to be at 1×.
    if (old.current && !widget.current && _zoomed) {
      _zoomAnim.stop();
      _quiet = true;
      _tc.value = Matrix4.identity();
      _quiet = false;
    }
  }

  @override
  void dispose() {
    _tc.dispose();
    _zoomAnim.dispose();
    super.dispose();
  }

  void _onTransform() {
    final s = _tc.value.getMaxScaleOnAxis();
    final z = s > 1.01;
    if (z != _zoomed) {
      _zoomed = z;
      if (!_quiet) widget.onZoomChanged(z);
    }
    if (s > 1.6 && !_wantOriginal) setState(() => _wantOriginal = true);
  }

  void _toggleZoom() {
    final s = _tc.value.getMaxScaleOnAxis();
    Matrix4 target;
    if (s > 1.01) {
      target = Matrix4.identity();
    } else {
      const z = 2.5;
      final p = _tapAt;
      target = Matrix4.identity()
        ..translateByDouble(-p.dx * (z - 1), -p.dy * (z - 1), 0, 1)
        ..scaleByDouble(z, z, 1, 1);
    }
    _zoomTween = Matrix4Tween(
      begin: _tc.value,
      end: target,
    ).animate(CurvedAnimation(parent: _zoomAnim, curve: Curves.easeOutCubic));
    _zoomAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.illust;
    final urls = widget.index < i.pages.length ? i.pages[widget.index] : null;
    if (urls == null) return const SizedBox.shrink();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final size = widget.size;
    final aspect =
        (urls.width != null && urls.height != null && urls.width! > 0)
        ? urls.height! / urls.width!
        : (widget.index == 0 ? i.aspect : null);
    Size fitted = size;
    if (aspect != null) {
      final w = math.min(size.width, size.height / aspect);
      fitted = Size(w, w * aspect);
    }
    // Same provider as the phone carousel (decoded at screen width), so the
    // first frame comes from memory.
    final large = pixivImage(urls.regular, logicalWidth: size.width, dpr: dpr);
    final fit = aspect != null ? BoxFit.cover : BoxFit.contain;
    Widget image = Stack(
      fit: StackFit.expand,
      children: [
        NetImage(
          thumbImage(urls.thumb),
          fit: fit,
          placeholder: Colors.transparent,
          fade: false,
        ),
        NetImage(large, fit: fit, placeholder: Colors.transparent),
        if (_wantOriginal && urls.original.isNotEmpty)
          NetImage(
            pixivImage(urls.original, logicalWidth: fitted.width * 4, dpr: dpr),
            fit: fit,
            placeholder: Colors.transparent,
          ),
        // Over the original too: zoomed in, the animation keeps playing.
        if (widget.index == 0 && i.isUgoira) UgoiraView(illust: i, fit: fit),
      ],
    );
    image = Center(
      child: SizedBox(
        width: fitted.width,
        height: fitted.height,
        child: Hero(
          tag: widget.heroTag,
          createRectTween: (a, b) => RectTween(begin: a, end: b),
          child: image,
        ),
      ),
    );
    if (widget.transform != null) {
      image = Transform(transform: widget.transform!, child: image);
    }
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _tc,
        minScale: 1,
        maxScale: 4,
        panEnabled: _zoomed,
        clipBehavior: Clip.none,
        // Inside the InteractiveViewer, so a mouse drag is a page turn
        // before the viewer's own pan / zoom can claim it, and the sideways
        // wheel turns pages before the pager nudges.
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerSignal: _zoomed ? null : widget.onWheel,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: _zoomed
                ? const <Type, GestureRecognizerFactory>{}
                : widget.mouseDrag,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: image,
            ),
          ),
        ),
      ),
    );
  }
}
