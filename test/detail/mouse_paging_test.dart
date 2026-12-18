import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/routes.dart';
import 'package:pixnote/detail/carousel.dart';
import 'package:pixnote/detail/detail_route.dart';
import 'package:pixnote/detail/viewer.dart';

import '../search/fake_source.dart';

/// A mouse on an Android phone or tablet (or anywhere): it drags, wheels
/// and clicks through a work's pages; touch keeps working as before.

final _android = TargetPlatformVariant.only(TargetPlatform.android);

/// A three-page work.
final _work = Illust(
  id: 7,
  title: '三页',
  type: WorkType.illust,
  pages: const [
    ImageUrls(thumb: '', regular: '', width: 1000, height: 1000),
    ImageUrls(thumb: '', regular: '', width: 1000, height: 1000),
    ImageUrls(thumb: '', regular: '', width: 1000, height: 1000),
  ],
  author: testAuthor,
  createDate: DateTime.utc(2025, 1, 1),
  pageCount: 3,
  width: 1000,
  height: 1000,
);

const _box = Size(402, 500);

class _Harness {
  final taps = <int>[];
  late NavigatorState nav;
  ScrollController? scroll;

  /// Pointer-signal events nobody inside the page took.
  int unclaimedWheel = 0;
}

/// The carousel on a detail page, the way the app shows it: [narrow] in a
/// vertically scrolling page (the phone layout), otherwise on its own (the
/// wide panel). [alwaysArrows]: the wide panel's always-on arrows.
Future<_Harness> _openCarousel(
  WidgetTester tester, {
  bool narrow = false,
  bool alwaysArrows = false,
}) async {
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final h = _Harness();
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: key,
      onGenerateRoute: (s) => PixPageRoute<void>(
        settings: s,
        builder: (_) => const Scaffold(body: Center(child: Text('home'))),
      ),
    ),
  );
  final carousel = IllustCarousel(
    illust: _work,
    heroTag: 'w7',
    size: _box,
    alwaysShowArrows: alwaysArrows,
    onTapPage: h.taps.add,
  );
  h.scroll = narrow ? ScrollController() : null;
  key.currentState!.push(
    DetailRoute<void>(
      builder: (_) => Scaffold(
        body: Listener(
          // Takes any wheel event that reaches it unclaimed.
          onPointerSignal: (e) => GestureBinding.instance.pointerSignalResolver
              .register(e, (_) => h.unclaimedWheel++),
          child: narrow
              ? CustomScrollView(
                  controller: h.scroll,
                  slivers: [
                    SliverToBoxAdapter(child: carousel),
                    const SliverToBoxAdapter(child: SizedBox(height: 2000)),
                  ],
                )
              : Align(alignment: Alignment.topCenter, child: carousel),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  h.nav = key.currentState!;
  return h;
}

IllustCarouselState _state(WidgetTester tester) =>
    tester.state<IllustCarouselState>(find.byType(IllustCarousel));

int _page(WidgetTester tester) => _state(tester).page.value;

double _pixels(WidgetTester tester) => tester
    .widget<PageView>(find.byType(PageView).first)
    .controller!
    .position
    .pixels;

Offset get _mid => Offset(_box.width / 2, _box.height / 2);

/// Opacity the arrow with [icon] is heading for.
double _arrow(WidgetTester tester, IconData icon) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

const _next = Icons.chevron_right_rounded;
const _prev = Icons.chevron_left_rounded;

/// A mouse sitting at [at]. Wheel it with [_wheel].
Future<TestGesture> _mouseAt(WidgetTester tester, Offset at) async {
  final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await g.addPointer(location: at);
  addTearDown(g.removePointer);
  await tester.pump();
  return g;
}

/// One wheel notch at [at]: (0, 40) is a notch down.
Future<void> _wheel(WidgetTester tester, Offset at, Offset delta) async {
  final p = TestPointer(9, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(p.addPointer(location: at));
  await tester.sendEventToBinding(p.scroll(delta));
  await tester.sendEventToBinding(p.removePointer());
}

/// A mouse drag by [by] from [from] in 10 steps over 160 ms, with the
/// button held: a brisk sideways flick.
Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset by) async {
  final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
  var t = Duration.zero;
  await g.down(from, timeStamp: t);
  for (var i = 0; i < 10; i++) {
    t += const Duration(milliseconds: 16);
    await g.moveBy(by / 10, timeStamp: t);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up(timeStamp: t);
  await g.removePointer(timeStamp: t);
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('carousel', () {
    testWidgets('a mouse drag follows the pointer and turns the page', (
      tester,
    ) async {
      await _openCarousel(tester);
      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.down(_mid);
      await g.moveBy(const Offset(-10, 0));
      await g.moveBy(const Offset(-110, 0));
      await tester.pump();
      // Counted from the press, like a finger.
      expect(_pixels(tester), moreOrLessEquals(120, epsilon: 0.5));
      // Let go slowly short of half way: back to where it was.
      await g.up();
      await tester.pumpAndSettle();
      expect(_page(tester), 0);
      expect(_pixels(tester), 0);
      await g.removePointer();

      // A flick turns it, on the carousel's spring.
      await _mouseDrag(tester, _mid, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(_pixels(tester), moreOrLessEquals(_box.width, epsilon: 0.5));

      // And back.
      await _mouseDrag(tester, _mid, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(_page(tester), 0);
      await _finish(tester);
    }, variant: _android);

    testWidgets('a mouse drag right on the first page does not go back', (
      tester,
    ) async {
      final h = await _openCarousel(tester);
      await _mouseDrag(tester, _mid, const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(find.byType(IllustCarousel), findsOneWidget);
      expect(h.nav.canPop(), isTrue);
      expect(_page(tester), 0);
      expect(_pixels(tester), 0);
      await _finish(tester);
    }, variant: _android);

    testWidgets('a mouse click is a tap, and does not turn the page', (
      tester,
    ) async {
      final h = await _openCarousel(tester);
      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.down(_mid);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.taps, [0]);
      expect(_page(tester), 0);

      // A click that wobbles a few pixels (a touchpad pressed down).
      await g.down(_mid);
      await g.moveBy(const Offset(-3, 1));
      await g.moveBy(const Offset(-2, 0));
      await tester.pump();
      expect(_pixels(tester), 0);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.taps, [0, 0]);
      expect(_page(tester), 0);
      await g.removePointer();
      await _finish(tester);
    }, variant: _android);

    testWidgets('touch: swipes still turn pages and go back on page one', (
      tester,
    ) async {
      final h = await _openCarousel(tester);
      await tester.timedDragFrom(
        _mid,
        const Offset(-200, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(_page(tester), 1);

      await tester.timedDragFrom(
        _mid,
        const Offset(200, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(_page(tester), 0);

      // First page, rightwards: the back swipe.
      await tester.timedDragFrom(
        _mid,
        const Offset(250, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.byType(IllustCarousel), findsNothing);
      expect(h.nav.canPop(), isFalse);
      await _finish(tester);
    }, variant: _android);

    testWidgets('wide panel: one wheel flick turns one page', (tester) async {
      final h = await _openCarousel(tester);

      // A flick of five notches, 30 ms apart: one page.
      for (var i = 0; i < 5; i++) {
        await _wheel(tester, _mid, const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(h.unclaimedWheel, 0);

      // A pause, then the next flick: the next page.
      await tester.pump(const Duration(milliseconds: 300));
      await _wheel(tester, _mid, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(_page(tester), 2);

      // Past the last page the wheel is left to others.
      await tester.pump(const Duration(milliseconds: 300));
      await _wheel(tester, _mid, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(_page(tester), 2);
      expect(h.unclaimedWheel, 1);

      // Up goes back.
      await _wheel(tester, _mid, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      await tester.pump(const Duration(milliseconds: 300));
      await _finish(tester);
    }, variant: _android);

    testWidgets('phone layout: the wheel scrolls the page; sideways or with '
        'shift it turns pages', (tester) async {
      final h = await _openCarousel(tester, narrow: true);

      await _wheel(tester, _mid, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(_page(tester), 0);
      expect(h.scroll!.offset, greaterThan(0));
      h.scroll!.jumpTo(0);
      await tester.pump(const Duration(milliseconds: 300));

      // A tilt wheel / horizontal scroll.
      await _wheel(tester, _mid, const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(h.scroll!.offset, 0);
      await tester.pump(const Duration(milliseconds: 300));

      // Shift + wheel, as in a sideways scroll view.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _wheel(tester, _mid, const Offset(0, 40));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(_page(tester), 2);
      expect(h.scroll!.offset, 0);
      await tester.pump(const Duration(milliseconds: 300));
      await _finish(tester);
    }, variant: _android);

    testWidgets('arrows fade in under a mouse and turn the page', (
      tester,
    ) async {
      final h = await _openCarousel(tester, narrow: true);
      // No mouse: no arrows, and a tap where one would be is a tap on the
      // image.
      expect(_arrow(tester, _next), 0);
      expect(_arrow(tester, _prev), 0);
      final nextAt = tester.getCenter(find.byIcon(_next));
      await tester.tapAt(nextAt);
      await tester.pumpAndSettle();
      expect(h.taps, [0]);
      expect(_page(tester), 0);

      final g = await _mouseAt(tester, _mid);
      await tester.pumpAndSettle();
      expect(_arrow(tester, _next), 1);
      // Nothing before the first page.
      expect(_arrow(tester, _prev), 0);

      await g.moveTo(nextAt);
      await tester.pump();
      await g.down(nextAt);
      await g.up();
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(h.taps, [0]);
      expect(_arrow(tester, _prev), 1);

      // Two quick clicks add up.
      await tester.tap(find.byIcon(_next), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(_page(tester), 2);
      expect(_arrow(tester, _next), 0);
      await tester.tap(find.byIcon(_prev), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byIcon(_prev), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(_page(tester), 0);

      // The mouse leaves: the arrows go.
      await g.moveTo(const Offset(200, 800));
      await tester.pumpAndSettle();
      expect(_arrow(tester, _next), 0);
      await _finish(tester);
    }, variant: _android);

    testWidgets('wide panel: arrows show without a mouse', (tester) async {
      await _openCarousel(tester, alwaysArrows: true);
      expect(_arrow(tester, _next), 1);
      expect(_arrow(tester, _prev), 0);
      await tester.tap(find.byIcon(_next));
      await tester.pumpAndSettle();
      expect(_page(tester), 1);
      expect(_arrow(tester, _prev), 1);
      await _finish(tester);
    }, variant: _android);
  });

  group('viewer', () {
    Future<void> openIt(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openViewer(
                    context,
                    illust: _work,
                    heroTag: 'w7',
                    initialPage: 0,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
    }

    const center = Offset(201, 437);

    double scale(WidgetTester tester) => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();

    testWidgets('a mouse drag turns the page; a click still closes', (
      tester,
    ) async {
      await openIt(tester);
      await _mouseDrag(tester, center, const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(scale(tester), 1);

      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.down(center);
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsNothing);
      await g.removePointer();
      await _finish(tester);
    }, variant: _android);

    testWidgets('the sideways wheel turns pages, up / down still zooms', (
      tester,
    ) async {
      await openIt(tester);
      await _wheel(tester, center, const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(scale(tester), 1);
      await tester.pump(const Duration(milliseconds: 300));

      await _wheel(tester, center, const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(scale(tester), greaterThan(1.01));
      await _finish(tester);
    }, variant: _android);

    testWidgets('zoomed in, a mouse drag pans instead of turning', (
      tester,
    ) async {
      await openIt(tester);
      for (var i = 0; i < 4; i++) {
        await _wheel(tester, center, const Offset(0, -40));
      }
      await tester.pumpAndSettle();
      expect(scale(tester), greaterThan(1.5));
      final tc = tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!;
      final before = tc.value.getTranslation().x;

      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.down(center);
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(-20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
      expect(tc.value.getTranslation().x, lessThan(before - 50));
      await g.removePointer();
      await _finish(tester);
    }, variant: _android);

    testWidgets('arrows under a mouse turn the page', (tester) async {
      await openIt(tester);
      expect(_arrow(tester, _next), 0);
      await _mouseAt(tester, center);
      await tester.pumpAndSettle();
      expect(_arrow(tester, _next), 1);
      expect(_arrow(tester, _prev), 0);
      await tester.tap(find.byIcon(_next), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      // The viewer is still open: the click went to the arrow, not the
      // image (a tap on the image closes).
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await _finish(tester);
    }, variant: _android);

    testWidgets('turned away from zoomed in, the next page is at 1×', (
      tester,
    ) async {
      await openIt(tester);
      for (var i = 0; i < 4; i++) {
        await _wheel(tester, center, const Offset(0, -40));
      }
      await tester.pumpAndSettle();
      expect(scale(tester), greaterThan(1.5));

      await _mouseAt(tester, center);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(_next), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(scale(tester), 1);

      // So the drags are page turns again, mouse and touch.
      await _mouseDrag(tester, center, const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      await tester.timedDragFrom(
        center,
        const Offset(200, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      await _finish(tester);
    }, variant: _android);

    testWidgets('touch: a swipe still turns the page', (tester) async {
      await openIt(tester);
      await tester.timedDragFrom(
        center,
        const Offset(-200, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      await _finish(tester);
    }, variant: _android);
  });
}
