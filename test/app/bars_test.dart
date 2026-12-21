import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/bars.dart';
import 'package:pixnote/state/settings.dart';

late BuildContext _context;

/// A vertical scroll that moved by [delta] and is now at [pixels] of a
/// 5000 pt list.
bool _scroll(double pixels, double delta, {Axis axis = Axis.vertical}) =>
    Bars.onScroll(
      ScrollUpdateNotification(
        metrics: FixedScrollMetrics(
          minScrollExtent: 0,
          maxScrollExtent: 5000,
          pixels: pixels,
          viewportDimension: 800,
          axisDirection: axis == Axis.vertical
              ? AxisDirection.down
              : AxisDirection.right,
          devicePixelRatio: 3,
        ),
        context: _context,
        scrollDelta: delta,
      ),
    );

Future<void> _pump(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  _context = t.element(find.byType(SizedBox));
}

void main() {
  final on = Settings.instance.hideBarsOnScroll;
  tearDown(() {
    on.value = false;
    Bars.show();
  });

  testWidgets('nothing happens while the setting is off', (t) async {
    await _pump(t);
    _scroll(1000, 50);
    expect(Bars.hidden.value, isFalse);
  });

  testWidgets('scrolling down hides, a short way back up shows', (t) async {
    await _pump(t);
    on.value = true;
    _scroll(1000, 10);
    expect(Bars.hidden.value, isFalse, reason: 'under the threshold');
    _scroll(1020, 20);
    expect(Bars.hidden.value, isTrue);
    _scroll(1010, -10);
    expect(Bars.hidden.value, isTrue, reason: 'under the threshold');
    _scroll(980, -30);
    expect(Bars.hidden.value, isFalse);
  });

  testWidgets('near the top the bars stay and come back', (t) async {
    await _pump(t);
    on.value = true;
    _scroll(60, 40);
    expect(Bars.hidden.value, isFalse);
    _scroll(1000, 40);
    expect(Bars.hidden.value, isTrue);
    _scroll(50, 5);
    expect(Bars.hidden.value, isFalse);
  });

  testWidgets('sideways scrolls and the end bounce are ignored', (t) async {
    await _pump(t);
    on.value = true;
    _scroll(1000, 40, axis: Axis.horizontal);
    expect(Bars.hidden.value, isFalse);
    _scroll(1000, 40);
    _scroll(5000, -40);
    expect(Bars.hidden.value, isTrue);
  });

  testWidgets('turning the setting off brings the bars back', (t) async {
    await _pump(t);
    on.value = true;
    _scroll(1000, 40);
    expect(Bars.hidden.value, isTrue);
    on.value = false;
    expect(Bars.hidden.value, isFalse);
  });
}
