import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/home/home_page.dart';

void main() {
  testWidgets('wide windows: 刷新 sits at the right edge, clear of the tabs', (
    tester,
  ) async {
    // A landscape tablet: wide enough for the rail, so 刷新 shows.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const Scaffold(body: HomePage(initialPage: 0)),
      ),
    );
    await tester.pump();

    final refresh = tester.getRect(find.byIcon(Icons.refresh_rounded));
    expect(refresh.right, greaterThan(1280 - 32));
    for (final tab in ['图片', '小说', '关注']) {
      final r = tester.getRect(find.text(tab).first);
      expect(r.overlaps(refresh), isFalse, reason: '$tab under 刷新');
    }
    // The tabs stay centred.
    final mid =
        (tester.getRect(find.text('图片').first).left +
            tester.getRect(find.text('关注').first).right) /
        2;
    expect(mid, closeTo(640, 2));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
