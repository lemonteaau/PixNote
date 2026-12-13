import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/l10n/app_localizations.dart';
import 'package:pixnote/novel/novel_page.dart';
import 'package:pixnote/novel/scrollbar.dart';
import 'package:pixnote/state/session.dart';

import '../search/fake_source.dart';

final _novel = Novel(
  id: 77,
  title: '長い物語',
  author: testAuthor,
  createDate: DateTime(2024, 1, 1),
  textLength: 60000,
);

class _ReaderSource extends FakeSource {
  @override
  Future<NovelText> novelText(int id) async => NovelText(
    novelId: id,
    text: List.generate(400, (i) => '第$i段。${'とても長い文章が続きます。' * 6}').join('\n'),
  );

  @override
  Future<Novel> novelDetail(int id) async => _novel;
}

Future<void> _open(WidgetTester t) async {
  Session.instance.debugSource = _ReaderSource();
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  t.view.padding = const FakeViewPadding(top: 141, bottom: 102);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      home: NovelPage(novel: _novel, heroTag: 'reader-test'),
    ),
  );
  // The text is parsed off the UI isolate.
  for (
    var i = 0;
    i < 20 && find.byType(ReaderScrollbar).evaluate().isEmpty;
    i++
  ) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await t.pump();
  }
  await t.pump(const Duration(seconds: 1));
  expect(find.byType(ReaderScrollbar), findsOneWidget);
}

ScrollPosition _pos(WidgetTester t) => t
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(NovelPage),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

Future<void> _tapStatusBar(WidgetTester t) async {
  await t.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.statusBar.name,
    SystemChannels.statusBar.codec.encodeMethodCall(
      const MethodCall('handleScrollToTop'),
    ),
    (_) {},
  );
}

void main() {
  testWidgets('a status-bar tap scrolls the reader back to the top', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _open(t);
    final p = _pos(t);
    p.jumpTo(1500);
    await t.pump();
    expect(p.pixels, 1500);
    await _tapStatusBar(t);
    await t.pumpAndSettle();
    expect(_pos(t).pixels, 0);
    await _close(t);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a status-bar tap from deep in the text also gets home', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _open(t);
    // Fling a long way down: many screens.
    for (var i = 0; i < 12; i++) {
      _pos(t).jumpTo(_pos(t).pixels + 2000);
      await t.pump();
    }
    expect(_pos(t).pixels, greaterThan(10000));
    await _tapStatusBar(t);
    await t.pumpAndSettle();
    expect(_pos(t).pixels, 0);
    await _close(t);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('dragging the scrollbar moves through the text', (t) async {
    await _open(t);
    expect(find.byType(ReaderScrollbar), findsOneWidget);
    // The bars are up on open, so the thumb shows and can be grabbed.
    final thumb = find.descendant(
      of: find.byType(ReaderScrollbar),
      matching: find.byType(GestureDetector),
    );
    final g = await t.startGesture(t.getCenter(thumb));
    await t.pump();
    final track = t.getRect(find.byType(ReaderScrollbar));
    await g.moveTo(Offset(t.getCenter(thumb).dx, track.center.dy));
    await t.pump();
    await t.pump();
    expect(find.textContaining('%'), findsWidgets);
    await g.up();
    await t.pumpAndSettle();
    final shown = <int>[
      for (final e
          in find
              .byType(RichText)
              .evaluate()
              .where(
                (e) => t
                    .getRect(find.byElementPredicate((x) => x == e))
                    .top
                    .isFinite,
              ))
        for (final m in RegExp(
          r'第(\d+)段',
        ).allMatches((e.widget as RichText).text.toPlainText()))
          int.parse(m.group(1)!),
    ];
    // Roughly half-way through the 400 paragraphs.
    expect(
      shown.where((n) => n > 150 && n < 250),
      isNotEmpty,
      reason: '$shown',
    );
    await _close(t);
  });
}
