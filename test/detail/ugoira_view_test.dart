import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/detail/ugoira_view.dart';
import 'package:pixnote/image/ugoira.dart';

import '../search/fake_source.dart' show testIllust;

/// A square PNG [w] pixels wide; frames are told apart by their width.
Future<Uint8List> _png(int w) async {
  final r = ui.PictureRecorder();
  Canvas(r).drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), w.toDouble()),
    Paint()..color = const Color(0xff336699),
  );
  final image = await r.endRecording().toImage(w, w);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Width of the frame on screen, null for none.
int? _shown(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(UgoiraView),
      matching: find.byType(CustomPaint),
    ),
  );
  final image = (paint.painter as dynamic).frame.value as ui.Image?;
  return image?.width;
}

/// Lets the engine decode (real async), pumping zero-length frames so the
/// player sees the results without time passing.
Future<void> _decode(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
}

/// Moves time on in steps short enough not to count as a pause.
Future<void> _play(WidgetTester tester, int ms) async {
  while (ms > 0) {
    final step = ms < 50 ? ms : 50;
    await tester.pump(Duration(milliseconds: step));
    ms -= step;
  }
}

Widget _app(Widget child, {GlobalKey<NavigatorState>? nav}) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Navigator(
      key: nav,
      onGenerateRoute: (_) => PageRouteBuilder<void>(
        pageBuilder: (_, _, _) =>
            Center(child: SizedBox(width: 100, height: 100, child: child)),
      ),
    ),
  ),
);

void main() {
  late List<Uint8List> frames;

  setUpAll(() async {
    frames = [await _png(10), await _png(20), await _png(30)];
  });

  UgoiraView view(UgoiraClip clip) => UgoiraView(
    illust: testIllust(1, type: WorkType.ugoira),
    loadClip: (_) async => clip,
  );

  testWidgets('plays each frame for its own delay, looping', (tester) async {
    final clip = UgoiraClip(frames, UgoiraTimeline([100, 200, 100]));
    await tester.pumpWidget(_app(view(clip)));
    // Nothing over the still until a frame is decoded.
    expect(_shown(tester), isNull);
    await _decode(tester);
    expect(_shown(tester), 10);

    await _play(tester, 90);
    expect(_shown(tester), 10);
    await _play(tester, 20); // 110
    expect(_shown(tester), 20);
    await _play(tester, 180); // 290
    expect(_shown(tester), 20);
    await _play(tester, 20); // 310
    expect(_shown(tester), 30);
    await _play(tester, 100); // 410: round again
    expect(_shown(tester), 10);
  });

  testWidgets('holds while another page is on top, then carries on', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    final clip = UgoiraClip(frames, UgoiraTimeline([100, 100, 100]));
    await tester.pumpWidget(_app(view(clip), nav: nav));
    await _decode(tester);
    expect(_shown(tester), 10);

    // A see-through page over it, like the image viewer.
    nav.currentState!.push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const SizedBox(),
      ),
    );
    await tester.pump();
    await _play(tester, 450);
    expect(_shown(tester), 10);

    nav.currentState!.pop();
    await tester.pump();
    await _play(tester, 110);
    expect(_shown(tester), 20);
  });

  testWidgets('a clip that fails to load leaves the still alone', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        UgoiraView(
          illust: testIllust(1, type: WorkType.ugoira),
          loadClip: (_) async => throw const FormatException('no zip'),
        ),
      ),
    );
    await _decode(tester);
    await _play(tester, 300);
    expect(_shown(tester), isNull);
    expect(tester.takeException(), isNull);
  });
}
