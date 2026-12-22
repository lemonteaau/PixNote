import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/detail/carousel.dart';
import 'package:pixnote/detail/detail_route.dart';
import 'package:pixnote/detail/pinch.dart';
import 'package:pixnote/detail/pinch_open.dart';
import 'package:pixnote/detail/viewer.dart';

import '../search/fake_source.dart';

/// Two-finger zoom the way hands do it: a thumb that stays put, a second
/// finger that lands late. Flutter's own scale gesture lost those to the
/// drags around the image.

final _work = Illust(
  id: 7,
  title: 't',
  type: WorkType.illust,
  pages: const [
    ImageUrls(thumb: '', regular: '', width: 1000, height: 1000),
    ImageUrls(thumb: '', regular: '', width: 1000, height: 1000),
  ],
  author: testAuthor,
  createDate: DateTime.utc(2025),
  pageCount: 2,
  width: 1000,
  height: 1000,
);

const _screen = Size(402, 874);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = _screen * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Finger one moves [lead] steps alone, then both spread for [steps].
Future<(TestGesture, TestGesture)> _pinch(
  WidgetTester tester,
  Offset at, {
  required Offset a,
  required Offset b,
  int lead = 0,
  int steps = 20,
  double gap = 60,
}) async {
  const tick = Duration(milliseconds: 8);
  final g1 = await tester.startGesture(at - Offset(gap / 2, 0), pointer: 11);
  for (var i = 0; i < lead; i++) {
    await g1.moveBy(a);
    await tester.pump(tick);
  }
  final g2 = await tester.startGesture(at + Offset(gap / 2, 0), pointer: 12);
  for (var i = 0; i < steps; i++) {
    await g1.moveBy(a);
    await g2.moveBy(b);
    await tester.pump(tick);
  }
  return (g1, g2);
}

double _scale(WidgetTester tester) => tester
    .widget<ZoomView>(find.byType(ZoomView).first)
    .controller
    .value
    .storage[0];

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('viewer', () {
    Future<void> open(WidgetTester tester) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  openViewer(c, illust: _work, heroTag: 'w', initialPage: 0),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    for (final (name, a, b, lead) in [
      ('sideways', const Offset(-4, 0), const Offset(4, 0), 0),
      ('up and down', const Offset(0, -4), const Offset(0, 4), 0),
      ('with a still thumb', Offset.zero, const Offset(3, -6), 0),
      ('after a page drag began', const Offset(-4, 0), const Offset(4, 0), 6),
      ('after a drag down began', const Offset(0, 4), const Offset(4, -4), 6),
    ]) {
      testWidgets('pinch zooms $name', (tester) async {
        await open(tester);
        final (g1, g2) = await _pinch(
          tester,
          _screen.center(Offset.zero),
          a: a,
          b: b,
          lead: lead,
        );
        expect(_scale(tester), greaterThan(1.5));
        await g1.up();
        await g2.up();
        await tester.pumpAndSettle();
        // Still open, on the same page, still zoomed.
        expect(find.text('1 / 2'), findsOneWidget);
        expect(_scale(tester), greaterThan(1.5));
        await _finish(tester);
      });
    }

    testWidgets('pinching in below 1× comes back, and pages still turn', (
      tester,
    ) async {
      await open(tester);
      final (g1, g2) = await _pinch(
        tester,
        _screen.center(Offset.zero),
        a: const Offset(4, 0),
        b: const Offset(-4, 0),
        gap: 240,
      );
      expect(_scale(tester), inExclusiveRange(0.4, 0.95));
      await g1.up();
      await g2.up();
      await tester.pumpAndSettle();
      expect(_scale(tester), moreOrLessEquals(1, epsilon: 1e-6));
      await tester.timedDragFrom(
        _screen.center(Offset.zero),
        const Offset(-200, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await _finish(tester);
    });

    testWidgets('a zoomed image cannot be dragged off the screen', (
      tester,
    ) async {
      await open(tester);
      final (g1, g2) = await _pinch(
        tester,
        _screen.center(Offset.zero),
        a: const Offset(-4, 0),
        b: const Offset(4, 0),
      );
      await g1.up();
      await g2.up();
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.timedDragFrom(
          _screen.center(Offset.zero),
          const Offset(300, 380),
          const Duration(milliseconds: 100),
        );
        await tester.pumpAndSettle();
      }
      final s = _scale(tester);
      final t = tester
          .widget<ZoomView>(find.byType(ZoomView).first)
          .controller
          .value
          .getTranslation();
      // The image's left and top edges are at the screen's edges.
      expect(t.x, moreOrLessEquals(0, epsilon: 0.5));
      expect(
        t.y + s * (_screen.height - _screen.width) / 2,
        moreOrLessEquals(0, epsilon: 0.5),
      );
      await _finish(tester);
    });
  });

  group('detail page', () {
    final carousel = GlobalKey<IllustCarouselState>();
    late ScrollController scroll;

    Future<void> open(WidgetTester tester) async {
      _phone(tester);
      scroll = ScrollController();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );
      nav.currentState!.push(
        DetailRoute<void>(
          builder: (context) => Scaffold(
            body: PinchOpen(
              carousel: carousel,
              illust: _work,
              scroll: scroll,
              onOpen: (p, from) => openViewer(
                context,
                illust: _work,
                heroTag: 'w',
                initialPage: p,
                from: from,
              ),
              child: CustomScrollView(
                controller: scroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: IllustCarousel(
                      key: carousel,
                      illust: _work,
                      heroTag: 'w',
                      size: const Size(402, 402),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 2000)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (name, a, lead) in [
      ('', const Offset(-4, 0), 0),
      (' after scrolling began', const Offset(0, -4), 6),
      (' after a back swipe began', const Offset(4, 0), 6),
      (' after a page turn began', const Offset(-4, 0), 6),
    ]) {
      testWidgets('spreading two fingers opens the viewer$name', (
        tester,
      ) async {
        await open(tester);
        final (g1, g2) = await _pinch(
          tester,
          const Offset(201, 200),
          a: a,
          b: -a,
          lead: lead,
          gap: a.dx > 0 ? -60 : 60,
        );
        // Lifted, not opened yet: the fingers are still down.
        expect(find.byType(ZoomView), findsNothing);
        expect(carousel.currentState!.lifted.value, isTrue);
        final at = scroll.offset;
        await g1.up();
        await g2.up();
        await tester.pump();
        expect(_scale(tester), greaterThan(1.3));
        await tester.pumpAndSettle();
        expect(find.text('1 / 2'), findsOneWidget);
        expect(_scale(tester), greaterThan(1.3));
        expect(carousel.currentState!.lifted.value, isFalse);
        expect(scroll.offset, at);
        await _finish(tester);
      });
    }

    testWidgets('let go near its own size, the image drops back', (
      tester,
    ) async {
      await open(tester);
      final (g1, g2) = await _pinch(
        tester,
        const Offset(201, 200),
        a: const Offset(-1, 0),
        b: const Offset(1, 0),
        steps: 2,
      );
      await g1.up();
      await g2.up();
      await tester.pumpAndSettle();
      expect(find.byType(ZoomView), findsNothing);
      expect(carousel.currentState!.lifted.value, isFalse);
      await _finish(tester);
    });

    testWidgets('a pinch below the image does nothing', (tester) async {
      await open(tester);
      final (g1, g2) = await _pinch(
        tester,
        const Offset(201, 650),
        a: const Offset(-4, 0),
        b: const Offset(4, 0),
      );
      await g1.up();
      await g2.up();
      await tester.pumpAndSettle();
      expect(find.byType(ZoomView), findsNothing);
      await _finish(tester);
    });
  });
}
