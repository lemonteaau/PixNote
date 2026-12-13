import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/routes.dart';
import 'package:pixnote/detail/detail_route.dart';

/// Counts how often the detail page's state is created, to catch a back
/// swipe rebuilding the page from scratch.
class _Probe extends StatefulWidget {
  const _Probe();
  static int created = 0;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    _Probe.created++;
  }

  @override
  Widget build(BuildContext context) => const Text('detail');
}

Future<NavigatorState> _openDetail(WidgetTester tester) async {
  // A phone: 402 pt wide.
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  _Probe.created = 0;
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
  key.currentState!.push(
    DetailRoute<void>(
      builder: (_) => const Scaffold(body: Center(child: _Probe())),
    ),
  );
  await tester.pumpAndSettle();
  return key.currentState!;
}

void main() {
  testWidgets('the page follows the finger and the page below slides back', (
    tester,
  ) async {
    final nav = await _openDetail(tester);
    final detailX = tester.getCenter(find.text('detail')).dx;
    final homeX = tester.getCenter(find.text('home')).dx;

    final g = await tester.startGesture(const Offset(100, 400));
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(90, 0));
    await tester.pump();

    // Counted from the touch-down point, so no lag behind the finger.
    expect(
      tester.getCenter(find.text('detail')).dx - detailX,
      moreOrLessEquals(120, epsilon: 0.5),
    );
    // 30 % left at the start, home when the detail is gone: linear between.
    expect(
      tester.getCenter(find.text('home')).dx - homeX,
      moreOrLessEquals(-0.3 * (402 - 120), epsilon: 0.5),
    );
    expect(nav.userGestureInProgress, isTrue);

    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsOneWidget);
    expect(tester.getCenter(find.text('detail')).dx, detailX);
    expect(nav.userGestureInProgress, isFalse);
    expect(_Probe.created, 1, reason: 'a drag must not rebuild the page');
  });

  testWidgets('released before halfway, slowly: springs back', (tester) async {
    final nav = await _openDetail(tester);
    await tester.timedDragFrom(
      const Offset(100, 400),
      const Offset(180, 0),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsOneWidget);
    expect(nav.canPop(), isTrue);
    expect(nav.userGestureInProgress, isFalse);
  });

  testWidgets('released past halfway: leaves', (tester) async {
    final nav = await _openDetail(tester);
    await tester.timedDragFrom(
      const Offset(60, 400),
      const Offset(230, 0),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsNothing);
    expect(nav.canPop(), isFalse);
    expect(nav.userGestureInProgress, isFalse);
    expect(tester.getCenter(find.text('home')).dx, 201);
  });

  testWidgets('a short fling right leaves', (tester) async {
    final nav = await _openDetail(tester);
    await tester.flingFrom(const Offset(100, 400), const Offset(80, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsNothing);
    expect(nav.userGestureInProgress, isFalse);
  });

  testWidgets('pushed pages swipe back the same way', (tester) async {
    final nav = await _openDetail(tester);
    nav.pop();
    await tester.pumpAndSettle();
    pushPage<void>(
      nav.context,
      (_) => const Scaffold(body: Center(child: Text('author'))),
    );
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      const Offset(100, 400),
      const Offset(180, 0),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(find.text('author'), findsOneWidget);
    await tester.flingFrom(const Offset(100, 400), const Offset(80, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('author'), findsNothing);
    expect(nav.userGestureInProgress, isFalse);
  });
}
