import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/theme.dart';
import '../feed/cards.dart';
import '../l10n/l10n.dart';

/// Finds an illust's card inside a [Waterfall] (cards are keyed
/// `ValueKey('i<id>')`). Only built cards (on screen or in the cache band)
/// can be found.
class CardFinder {
  CardFinder(this.root, this.illustId) : _key = ValueKey('i$illustId');

  /// Key of the Waterfall to search.
  final GlobalKey root;
  final int illustId;
  final ValueKey<String> _key;
  Element? _hit;

  RenderBox? box() {
    var e = _hit;
    if (e == null || !e.mounted) e = _hit = _search();
    final r = e?.renderObject;
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  Element? _search() {
    final start = root.currentContext;
    if (start is! Element) return null;
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w.key == _key) {
        found = e;
        return;
      }
      // Cards never contain cards: skip their subtrees.
      if (w is IllustCard || w is NovelCard) return;
      e.visitChildElements(visit);
    }

    start.visitChildElements(visit);
    return found;
  }
}

/// "刚刚看过" (§14) drawn on a card of the waterfall this widget is stacked
/// over (same size and position). The card's place is read at paint time,
/// so the tag moves with the list in the same frame without touching the
/// waterfall. Put it in a RepaintBoundary; it repaints on [repaint].
class SeenMarker extends SingleChildRenderObjectWidget {
  const SeenMarker({
    super.key,
    required this.finder,
    required this.imageAspect,
    required this.repaint,
    required this.hiddenTop,
    required this.screen,
    this.onVisible,
  }) : super(child: const SeenTag());

  final CardFinder finder;

  /// Image height / width on the card; the tag sits at the image's bottom.
  final double imageAspect;
  final Listenable repaint;

  /// Height at the top of this box that is covered (the pinned tab bar).
  final double hiddenTop;

  /// The visible screen area, in global coordinates.
  final Rect screen;

  /// Called after a frame when the card comes on or goes off screen.
  final ValueChanged<bool>? onVisible;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSeenMarker(
    finder: finder,
    imageAspect: imageAspect,
    repaint: repaint,
    hiddenTop: hiddenTop,
    screen: screen,
    onVisible: onVisible,
  );

  @override
  void updateRenderObject(BuildContext context, RenderSeenMarker renderObject) {
    renderObject
      ..finder = finder
      ..imageAspect = imageAspect
      ..repaint = repaint
      ..hiddenTop = hiddenTop
      ..screen = screen
      ..onVisible = onVisible;
  }
}

class RenderSeenMarker extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  RenderSeenMarker({
    required this.finder,
    required this._imageAspect,
    required this._repaint,
    required this.hiddenTop,
    required this.screen,
    this.onVisible,
  });

  CardFinder finder;
  double hiddenTop;
  Rect screen;
  ValueChanged<bool>? onVisible;
  bool? _visible;

  double _imageAspect;
  set imageAspect(double v) {
    if (v == _imageAspect) return;
    _imageAspect = v;
    markNeedsPaint();
  }

  Listenable _repaint;
  set repaint(Listenable v) {
    if (identical(v, _repaint)) return;
    if (attached) {
      _repaint.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _repaint = v;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    child?.layout(constraints.loosen(), parentUsesSize: true);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final tag = child;
    final card = finder.box();
    Rect? r;
    if (card != null) {
      r = globalToLocal(card.localToGlobal(Offset.zero)) & card.size;
    }
    _report(r);
    if (r == null || tag == null) return;
    final imageH = math.min(r.width * _imageAspect, r.height);
    final at = Offset(r.left + 6, r.top + imageH - 6 - tag.size.height);
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (ctx, o) => ctx.paintChild(tag, o + at),
    );
  }

  void _report(Rect? r) {
    var visible = false;
    if (r != null) {
      final origin = localToGlobal(Offset.zero);
      final g = r.shift(origin);
      final top = math.max(origin.dy + hiddenTop, screen.top);
      final bottom = math.min(origin.dy + size.height, screen.bottom);
      visible =
          g.bottom > top + 24 &&
          g.top < bottom - 24 &&
          g.center.dx > screen.left &&
          g.center.dx < screen.right;
    }
    if (visible == _visible) return;
    _visible = visible;
    final cb = onVisible;
    if (cb != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => cb(visible));
    }
  }
}

/// The small pill itself; also used on its own.
class SeenTag extends StatelessWidget {
  const SeenTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Palette.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        l10n.justViewed,
        style: TextStyle(
          color: Palette.onAccent,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );
  }
}
