import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import '../save/save_sheet.dart';
import 'carousel.dart';
import 'pager_controls.dart';
import 'pinch.dart';
import 'ugoira_view.dart';

/// Full-screen image viewer (§10): black, Hero from the carousel page
/// (`viewerOpen`), pinch / double-tap zoom 1×–4× ([ZoomView]), drag down to close at 1×
/// (image follows the finger and shrinks to max(0.26, 1 − d/340), the black
/// fades as 1 − (d/400)²; past 120 or 800/s it flies back, otherwise snaps
/// back). Single tap closes. ←/→ and PageUp/PageDown turn pages on desktop.
/// A mouse drags the pages sideways, turns them with the sideways wheel
/// (the up / down wheel zooms) and gets arrow buttons while it hovers; when
/// the image is zoomed in a drag pans it instead.
///
/// [from]: opened by a pinch on the detail page. The viewer then starts with
/// the image right where the fingers left it, without a Hero flight.
Future<void> openViewer(
  BuildContext context, {
  required Illust illust,
  required String heroTag,
  required int initialPage,
  ValueChanged<int>? onPageChanged,
  ViewerStart? from,
}) {
  return Navigator.of(context).push(
    _ViewerRoute(
      illust: illust,
      heroTag: heroTag,
      initialPage: initialPage,
      onPageChanged: onPageChanged,
      from: from,
    ),
  );
}

/// Where a pinch on the detail page left the image: its [rect] on the
/// screen (the whole image, also where the page cropped it) and how black
/// the backdrop was.
class ViewerStart {
  const ViewerStart({required this.rect, required this.backdrop});

  final Rect rect;
  final double backdrop;
}

class _ViewerRoute extends PageRoute<void> {
  _ViewerRoute({
    required this.illust,
    required this.heroTag,
    required this.initialPage,
    this.onPageChanged,
    this.from,
  });

  final Illust illust;
  final String heroTag;
  final int initialPage;
  final ValueChanged<int>? onPageChanged;
  final ViewerStart? from;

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
      from == null ? Motion.viewerOpen : Duration.zero;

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
  bool _pinching = false;

  final _zooms = <int, GlobalKey<ZoomViewState>>{};
  GlobalKey<ZoomViewState> _zoomOf(int page) =>
      _zooms.putIfAbsent(page, GlobalKey<ZoomViewState>.new);

  /// The image under the fingers.
  ZoomViewState? _held;

  /// The backdrop and buttons after a pinch brought the viewer in: the route
  /// itself has no transition then.
  late final _enter = AnimationController(
    vsync: this,
    duration: Motion.viewerOpen,
    value: widget.route.from?.backdrop ?? 1,
  );
  late final Animation<double> _chrome = widget.route.from == null
      ? widget.route.animation!
      : _enter;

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
    if (widget.route.from != null) _enter.forward();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _restoreChrome();
    _snap.dispose();
    _enter.dispose();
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

  /// The up / down wheel zooms ([ZoomView]), so only the sideways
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

  /// ⋯ or a long press: save or share the picture.
  void _menu() {
    if (_closing || _pinching || _dragging) return;
    showPictureMenu(context, _illust, page: _page);
  }

  /// Two fingers are on the image. A page turn or a drag-to-close that the
  /// first finger already started gives way.
  void _onPinchStart(Offset at) {
    _held = _zoomOf(_page).currentState;
    _held?.pinchStart(at);
    if (_dragging || _drag != Offset.zero) {
      _dragging = false;
      _pastThreshold = false;
      _snapFrom = _drag;
      _snap.forward(from: 0);
    }
    if (_pinching) return;
    setState(() => _pinching = true);
    // After the pager has let go of the drag.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pc.hasClients) return;
      if (((_pc.page ?? 0) - _page).abs() > 0.001) {
        _pc.animateToPage(
          _page,
          duration: Motion.viewerSnapBack,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _onPinchEnd(Offset speed) {
    _held?.pinchEnd(speed);
    _held = null;
    if (_pinching) setState(() => _pinching = false);
  }

  void _onDragStart(DragStartDetails d) {
    _snap.stop();
    _dragging = true;
    _pastThreshold = false;
    _dragStart = d.globalPosition - _drag;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (!_dragging) return;
    setState(() => _drag = d.globalPosition - _dragStart);
    final past = _drag.dy > Motion.viewerCloseDistance;
    if (past != _pastThreshold) {
      _pastThreshold = past;
      if (past) HapticFeedback.lightImpact();
    }
  }

  void _onDragEnd(DragEndDetails d) {
    if (!_dragging) return;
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

    // The image under the fingers is not a page to turn or to drag away.
    final held = _zoomed || _pinching;

    final pager = PageView.builder(
      controller: _pc,
      physics: held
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
        onLongPress: _menu,
        zoom: _zoomOf(p),
        start: p == route.initialPage ? route.from?.rect : null,
        current: p == _page,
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
            animation: Listenable.merge([route.animation!, _enter]),
            builder: (context, _) => ColoredBox(
              color: Colors.black.withValues(
                alpha: bg * route.animation!.value * _enter.value,
              ),
            ),
          ),
          PagerArrows(
            page: _page,
            count: _count,
            onTurn: _go,
            hidden: !chromeVisible,
            opacity: _chrome,
            child: GestureDetector(
              onVerticalDragStart: held ? null : _onDragStart,
              onVerticalDragUpdate: held ? null : _onDragUpdate,
              onVerticalDragEnd: held ? null : _onDragEnd,
              // Around the pager, so a second finger counts while it moves.
              child: PinchDetector(
                pan: _zoomed,
                canStart: (_) => !_closing,
                onStart: _onPinchStart,
                onUpdate: (u) => _held?.pinchUpdate(u),
                onEnd: _onPinchEnd,
                child: pager,
              ),
            ),
          ),
          // Close button and page number.
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 8,
            right: 8,
            child: FadeTransition(
              opacity: _chrome,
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
                    _RoundButton(icon: Icons.more_horiz_rounded, onTap: _menu),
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
    required this.onLongPress,
    required this.zoom,
    required this.current,
    required this.mouseDrag,
    required this.onWheel,
    this.start,
    this.transform,
  });

  final Illust illust;
  final int index;
  final String heroTag;
  final Size size;
  final ValueChanged<bool> onZoomChanged;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final GlobalKey<ZoomViewState> zoom;

  /// Where a pinch on the detail page left the image ([ViewerStart]).
  final Rect? start;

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

class _ViewerPageState extends State<_ViewerPage> {
  final _tc = TransformationController();
  GlobalKey<ZoomViewState> get _zoom => widget.zoom;
  Offset _tapAt = Offset.zero;
  bool _zoomed = false;
  bool _wantOriginal = false;

  /// Zoom changes the viewer is not told about.
  bool _quiet = false;

  @override
  void initState() {
    super.initState();
    final start = widget.start;
    if (start != null) {
      final at = widget.size.center(Offset.zero) & Size.zero;
      final fitted = Rect.fromCenter(
        center: at.topLeft,
        width: _fitted.width,
        height: _fitted.height,
      );
      final s = start.width / fitted.width;
      _tc.value = ZoomViewState.matrix(start.topLeft - fitted.topLeft * s, s);
      _zoomed = s > 1.01;
      _wantOriginal = s > 1.6;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_zoomed) widget.onZoomChanged(true);
        _zoom.currentState?.settle();
      });
    }
    _tc.addListener(_onTransform);
  }

  @override
  void didUpdateWidget(_ViewerPage old) {
    super.didUpdateWidget(old);
    // Turned away from while zoomed in (a key, an arrow): back to 1×. The
    // viewer already takes the new page to be at 1×.
    if (old.current && !widget.current && _zoomed) {
      _zoom.currentState?.stop();
      _quiet = true;
      _tc.value = Matrix4.identity();
      _quiet = false;
    }
  }

  @override
  void dispose() {
    _tc.dispose();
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

  ImageUrls? get _urls {
    final pages = widget.illust.pages;
    return widget.index < pages.length ? pages[widget.index] : null;
  }

  double? get _aspect {
    final urls = _urls;
    if (urls?.width != null && urls?.height != null && urls!.width! > 0) {
      return urls.height! / urls.width!;
    }
    return widget.index == 0 ? widget.illust.aspect : null;
  }

  /// The image's size on the screen at 1×.
  Size get _fitted {
    final aspect = _aspect;
    if (aspect == null || aspect <= 0) return widget.size;
    final w = math.min(widget.size.width, widget.size.height / aspect);
    return Size(w, w * aspect);
  }

  /// 4×, or more for a long strip: far enough to fill the screen's width
  /// and half as much again.
  double get _maxScale =>
      math.max(4, widget.size.width / math.max(1, _fitted.width) * 1.5);

  @override
  Widget build(BuildContext context) {
    final i = widget.illust;
    final urls = _urls;
    if (urls == null) return const SizedBox.shrink();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final size = widget.size;
    final aspect = _aspect;
    final fitted = _fitted;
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
            pixivImage(
              urls.original,
              logicalWidth: fitted.width * _maxScale,
              dpr: dpr,
            ),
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
      onLongPress: widget.onLongPress,
      onSecondaryTap: widget.onLongPress,
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: () => _zoom.currentState?.toggle(_tapAt),
      child: ZoomView(
        key: _zoom,
        controller: _tc,
        viewport: size,
        content: fitted,
        maxScale: _maxScale,
        // Inside the ZoomView, so the sideways wheel turns pages before
        // the zoom or the pager can take it.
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
