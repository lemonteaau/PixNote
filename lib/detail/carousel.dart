import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import '../widgets/heart.dart';
import 'detail_route.dart';
import 'pager_controls.dart';
import 'ugoira_view.dart';

/// Hero tag of page [i] of a work whose card tag is [heroTag]. Page 0 shares
/// the card's tag so the card → detail zoom lands on it.
String pageHeroTag(String heroTag, int i) => i == 0 ? heroTag : '$heroTag/p$i';

/// The phone carousel's box for a first page of [aspect] (height / width):
/// full width, as tall as the image, but no shorter than 3:4 and no taller
/// than [maxHeight], the room between the top bar and the action bar. A long
/// image fills that whole room, cropped from the top, as on Xiaohongshu
/// (iPhone Air, 2026-12-06); [fillsView] says it does.
({Size size, bool fillsView}) carouselBox(
  double aspect, {
  required double width,
  required double maxHeight,
}) {
  final minH = width * 0.75;
  final cap = math.max(minH, maxHeight);
  final h = width * aspect;
  if (h >= cap) return (size: Size(width, cap), fillsView: true);
  return (size: Size(width, math.max(h, minH)), fillsView: false);
}

/// The page a pinch lifts out of the carousel, in screen coordinates.
class CarouselTarget {
  const CarouselTarget({
    required this.page,
    required this.urls,
    required this.box,
    required this.image,
  });

  final int page;
  final ImageUrls urls;

  /// The carousel's box.
  final Rect box;

  /// The whole image, also what the box crops off.
  final Rect image;
}

/// The multi-page image carousel (§8 多页作品).
///
/// The pager has no drag recognizer of its own: the detail route's
/// full-screen horizontal drag decides first whether a sideways drag is a
/// back swipe or a page turn (first page + rightwards = back), and hands
/// page turns to this pager through [SideDragClaimer]. Pages snap on
/// `carouselSpring`; a flick over 300/s turns the page.
///
/// That drag is for touch, pens and trackpads. A mouse drags the pages
/// itself (never back), turns them with the wheel, and gets arrow buttons
/// while it is over the carousel ([PagerControls], [PagerArrows]).
class IllustCarousel extends StatefulWidget {
  const IllustCarousel({
    super.key,
    required this.illust,
    required this.heroTag,
    required this.size,
    this.fitAll = false,
    this.onTapPage,
    this.onLongPressPage,
    this.onDoubleTap,
    this.showDots = true,
    this.alwaysShowArrows = false,
  });

  final Illust illust;
  final String heroTag;

  /// The carousel's box.
  final Size size;

  /// Wide layout: every page (including the first) is fitted whole.
  /// Narrow layout: the first page covers the box from the top, like the
  /// card, so the zoom lands without a jump.
  final bool fitAll;

  final ValueChanged<int>? onTapPage;

  /// Long press or right click on page n.
  final ValueChanged<int>? onLongPressPage;

  /// Local position of a double tap (bookmark with a big heart).
  final ValueChanged<Offset>? onDoubleTap;
  final bool showDots;

  /// Previous / next buttons without a mouse over the carousel too (the
  /// wide panel); otherwise they only come with a mouse.
  final bool alwaysShowArrows;

  @override
  State<IllustCarousel> createState() => IllustCarouselState();
}

class IllustCarouselState extends State<IllustCarousel>
    implements SideDragClaimer {
  final _pc = PageController();
  late final _controls = PagerControls(_pc);
  final page = ValueNotifier<int>(0);
  final _chip = ValueNotifier<bool>(false);

  /// The page is up in a pinch's overlay (`PinchOpen`): its place is empty.
  final lifted = ValueNotifier<bool>(false);
  Timer? _chipTimer;
  DetailScope? _scope;
  Offset _doubleTapAt = Offset.zero;
  final _hearts = GlobalKey<HeartBurstLayerState>();

  /// The plain mouse wheel turns pages: no vertical scroll view around the
  /// carousel wants it (the wide panel). In the phone layout the wheel
  /// scrolls the page; sideways and shift + wheel still turn pages.
  bool _wheelPages = true;

  int get _count => math.max(1, widget.illust.pages.length);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = DetailScope.maybeOf(context);
    if (s != _scope) {
      _scope?.removeClaimer(this);
      _scope = s;
      s?.addClaimer(this);
    }
    _wheelPages = Scrollable.maybeOf(context, axis: Axis.vertical) == null;
  }

  @override
  void dispose() {
    _scope?.removeClaimer(this);
    _chipTimer?.cancel();
    _controls.dispose();
    _pc.dispose();
    page.dispose();
    _chip.dispose();
    lifted.dispose();
    super.dispose();
  }

  @override
  Drag? claim(DragStartDetails start, double firstDx) {
    if (_count <= 1 || !_pc.hasClients) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    final local = box.globalToLocal(start.globalPosition);
    if (!(Offset.zero & box.size).contains(local)) return null;
    final p = _pc.page ?? 0;
    // First page, dragging right: that's going back.
    if (p < 0.5 && firstDx > 0) return null;
    _showChip();
    return _pc.position.drag(start, () {});
  }

  /// Keyboard, arrow buttons and the mouse wheel.
  void go(int delta) {
    if (!_controls.turn(page.value, _count, delta)) return;
    _showChip();
    _hideChipLater();
  }

  /// Keeps the carousel on the page the viewer is showing, so the Hero
  /// flies back to the right place.
  void jumpTo(int i) {
    if (_pc.hasClients && i != page.value) _pc.jumpToPage(i);
  }

  /// What a pinch over the carousel zooms; null before there is an image.
  CarouselTarget? pinchTarget() {
    final render = context.findRenderObject() as RenderBox?;
    final p = page.value;
    if (render == null || !render.attached) return null;
    if (p >= widget.illust.pages.length) return null;
    final box = render.localToGlobal(Offset.zero) & widget.size;
    final (:size, :aspect, :cover) = _layout(p);
    var whole = size;
    if (cover && aspect != null && aspect > 0) {
      final w = math.max(size.width, size.height / aspect);
      whole = Size(w, w * aspect);
    }
    final at = cover
        ? Offset(box.center.dx - whole.width / 2, box.top)
        : box.center - whole.center(Offset.zero);
    return CarouselTarget(
      page: p,
      urls: widget.illust.pages[p],
      box: box,
      image: at & whole,
    );
  }

  /// How page [p] sits in the carousel's box: covering it from the top, or
  /// fitted whole.
  ({Size size, double? aspect, bool cover}) _layout(int p) {
    final box = widget.size;
    final urls = widget.illust.pages[p];
    final aspect =
        (urls.width != null && urls.height != null && urls.width! > 0)
        ? urls.height! / urls.width!
        : (p == 0 ? widget.illust.aspect : null);
    if (p == 0 && !widget.fitAll) return (size: box, aspect: aspect, cover: true);
    if (aspect == null) return (size: box, aspect: null, cover: false);
    final w = math.min(box.width, box.height / aspect);
    return (size: Size(w, w * aspect), aspect: aspect, cover: false);
  }

  void showHeart(Offset at) => _hearts.currentState?.add(at);

  void _showChip() {
    _chipTimer?.cancel();
    _chip.value = true;
  }

  void _hideChipLater() {
    _chipTimer?.cancel();
    _chipTimer = Timer(Motion.pageChipHold, () => _chip.value = false);
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.illust;
    final size = widget.size;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget pager = PageView.builder(
      controller: _pc,
      physics: const _CarouselPhysics(),
      // The spring physics pick the target page; PageView's own snapping
      // would wrap them and override that choice.
      pageSnapping: false,
      itemCount: _count,
      onPageChanged: (p) => page.value = p,
      itemBuilder: (context, p) => _page(context, i, p, dpr),
    );
    pager = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth != 0) return false;
        if (n is ScrollStartNotification) _showChip();
        if (n is ScrollEndNotification) _hideChipLater();
        return false;
      },
      child: pager,
    );
    pager = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: _count > 1
          ? _controls.mouseDrag(slop: Motion.mousePageSlop)
          : const <Type, GestureRecognizerFactory>{},
      child: pager,
    );

    final multi = i.pageCount > 1 || _count > 1;
    final body = SizedBox(
      width: size.width,
      height: size.height,
      child: Listener(
        onPointerDown: (_) {
          if (multi) _showChip();
        },
        onPointerUp: (_) {
          if (multi) _hideChipLater();
        },
        onPointerSignal: (e) => _controls.wheel(
          e,
          page: page.value,
          count: _count,
          vertical: _wheelPages,
          onTurn: go,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTapPage == null
              ? null
              : () => widget.onTapPage!(page.value),
          onLongPress: widget.onLongPressPage == null
              ? null
              : () => widget.onLongPressPage!(page.value),
          onSecondaryTap: widget.onLongPressPage == null
              ? null
              : () => widget.onLongPressPage!(page.value),
          onDoubleTapDown: widget.onDoubleTap == null
              ? null
              : (d) => _doubleTapAt = d.localPosition,
          onDoubleTap: widget.onDoubleTap == null
              ? null
              : () => widget.onDoubleTap!(_doubleTapAt),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ValueListenableBuilder<bool>(
                  valueListenable: lifted,
                  builder: (context, up, child) =>
                      Opacity(opacity: up ? 0 : 1, child: child),
                  child: pager,
                ),
              ),
              Positioned.fill(child: HeartBurstLayer(key: _hearts)),
              if (multi)
                Positioned(
                  top: 12,
                  right: 12,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _chip,
                    builder: (context, show, child) => AnimatedOpacity(
                      opacity: show ? 1 : 0,
                      duration: show ? Motion.pageChipIn : Motion.pageChipOut,
                      child: child,
                    ),
                    child: ValueListenableBuilder<int>(
                      valueListenable: page,
                      builder: (context, p, _) => _PageChip(
                        '${p + 1}/${math.max(i.pageCount, _count)}',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return ValueListenableBuilder<int>(
      valueListenable: page,
      child: body,
      builder: (context, p, body) => PagerArrows(
        page: p,
        count: _count,
        always: widget.alwaysShowArrows,
        onTurn: go,
        child: body!,
      ),
    );
  }

  Widget _page(BuildContext context, Illust i, int p, double dpr) {
    final urls = p < i.pages.length ? i.pages[p] : null;
    if (urls == null) return const SizedBox.shrink();
    final first = p == 0;
    final (size: imageSize, :aspect, :cover) = _layout(p);
    final large = pixivImage(
      urls.regular,
      logicalWidth: imageSize.width,
      dpr: dpr,
    );
    final fit = cover || aspect != null ? BoxFit.cover : BoxFit.contain;
    final align = cover ? Alignment.topCenter : Alignment.center;
    final image = Stack(
      fit: StackFit.expand,
      children: [
        NetImage(
          thumbImage(urls.thumb),
          fit: fit,
          alignment: align,
          fade: !first,
          placeholder: first ? null : Colors.transparent,
        ),
        NetImage(
          large,
          fit: fit,
          alignment: align,
          placeholder: Colors.transparent,
        ),
        // The still above is the first frame; the animation takes over
        // once its frames are in.
        if (first && i.isUgoira)
          UgoiraView(illust: i, fit: fit, alignment: align),
      ],
    );
    return Center(
      child: SizedBox(
        width: imageSize.width,
        height: imageSize.height,
        child: Hero(
          tag: pageHeroTag(widget.heroTag, p),
          curve: Motion.openDetailCurve,
          reverseCurve: Motion.closeDetailCurve.flipped,
          createRectTween: (a, b) => RectTween(begin: a, end: b),
          child: image,
        ),
      ),
    );
  }
}

/// No drag recognizer and no wheel (drags arrive through [SideDragClaimer],
/// a mouse goes through [PagerControls]); spring snapping with the
/// carousel's numbers.
class _CarouselPhysics extends SpringPagePhysics {
  const _CarouselPhysics({super.parent})
    : super(pageSpring: Motion.carouselSpring);

  @override
  _CarouselPhysics applyTo(ScrollPhysics? ancestor) =>
      _CarouselPhysics(parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => false;
}

class _PageChip extends StatelessWidget {
  const _PageChip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFeatures: tabular,
        ),
      ),
    );
  }
}

/// Dots under the carousel: 6 across, 6 apart, accent for the current page;
/// at most 7 shown, the window slides and the edge dots shrink (§8).
/// [onImage]: drawn over the picture (a long image that fills the screen),
/// so the other dots are translucent white with a faint shadow.
class CarouselDots extends StatelessWidget {
  const CarouselDots({
    super.key,
    required this.page,
    required this.count,
    this.onImage = false,
  });
  final ValueListenable<int> page;
  final int count;
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox(height: 18);
    const maxDots = 7;
    final off = onImage
        ? Colors.white.withValues(alpha: 0.7)
        : Palette.text(context, 3);
    final shadow = onImage
        ? const [BoxShadow(color: Color(0x40000000), blurRadius: 2)]
        : null;
    return SizedBox(
      height: 18,
      child: ValueListenableBuilder<int>(
        valueListenable: page,
        builder: (context, p, _) {
          final n = math.min(count, maxDots);
          var start = p - n ~/ 2;
          start = start.clamp(0, count - n);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = start; k < start + n; k++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Container(
                    width: _dotSize(k, start, n),
                    height: _dotSize(k, start, n),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: k == p ? Palette.accent : off,
                      boxShadow: shadow,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  double _dotSize(int k, int start, int n) {
    if (count <= 7) return 6;
    final atStartEdge = k == start && start > 0;
    final atEndEdge = k == start + n - 1 && start + n < count;
    return atStartEdge || atEndEdge ? 4 : 6;
  }
}
