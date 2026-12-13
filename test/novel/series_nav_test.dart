import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/l10n/app_localizations.dart';
import 'package:pixnote/novel/chrome.dart';
import 'package:pixnote/novel/novel_page.dart';
import 'package:pixnote/novel/scrollbar.dart';
import 'package:pixnote/novel/series_page.dart';
import 'package:pixnote/state/session.dart';

import '../search/fake_source.dart';

Novel _chapter(int i) => Novel(
  id: 100 + i,
  title: '第$i話のタイトル',
  author: testAuthor,
  createDate: DateTime(2024, 1, i),
  textLength: 60000,
  seriesId: 9,
  seriesTitle: '魔法少女の日常',
);

/// Five chapters, served two per page; every chapter has a long text.
class _SeriesSource extends FakeSource {
  final chapters = [for (var i = 1; i <= 5; i++) _chapter(i)];

  @override
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next}) async {
    final from = int.tryParse(next ?? '0') ?? 0;
    final end = (from + 2).clamp(0, chapters.length);
    return PageOf(
      chapters.sublist(from, end),
      end < chapters.length ? '$end' : null,
    );
  }

  @override
  Future<NovelText> novelText(int id) async => NovelText(
    novelId: id,
    text: List.generate(400, (i) => '第$i段。${'とても長い文章が続きます。' * 6}').join('\n'),
  );

  @override
  Future<Novel> novelDetail(int id) async =>
      chapters.firstWhere((n) => n.id == id);
}

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('zh'),
  home: home,
);

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  t.view.padding = const FakeViewPadding(top: 141, bottom: 102);
  addTearDown(t.view.reset);
}

/// Waits for the reader's text, parsed off the UI isolate.
Future<void> _waitForText(WidgetTester t) async {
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
            of: find.byType(NovelPage).first,
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

double _opacity(WidgetTester t) => t
    .widget<Opacity>(
      find
          .descendant(
            of: find.byType(BackToTopButton),
            matching: find.byType(Opacity),
          )
          .first,
    )
    .opacity;

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 3));
}

void main() {
  testWidgets('the series page lists every chapter and marks this one', (
    t,
  ) async {
    final src = _SeriesSource();
    _phone(t);
    await t.pumpWidget(
      _app(
        SeriesPage(
          seriesId: 9,
          title: '魔法少女の日常',
          currentId: 102,
          source: src,
          signedIn: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('魔法少女の日常'), findsOneWidget);
    expect(find.textContaining('· 5 章 ·'), findsOneWidget);
    for (var i = 1; i <= 5; i++) {
      expect(find.text('第$i話のタイトル'), findsOneWidget);
    }
    expect(find.text('第 2 章 · 在读'), findsOneWidget);
    expect(find.text('第 3 章'), findsOneWidget);
  });

  testWidgets('signed out, chapters are not numbered and a note says why', (
    t,
  ) async {
    _phone(t);
    await t.pumpWidget(
      _app(
        SeriesPage(
          seriesId: 9,
          title: '魔法少女の日常',
          currentId: 102,
          source: _SeriesSource(),
          signedIn: false,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('第1話のタイトル'), findsOneWidget);
    expect(find.text('第 1 章'), findsNothing);
    expect(find.text('在读'), findsOneWidget);
    expect(find.text('未登录时只列出能阅读的章节'), findsOneWidget);
  });

  testWidgets('a failed load offers to try again', (t) async {
    final src = _FailingOnce();
    _phone(t);
    await t.pumpWidget(
      _app(SeriesPage(seriesId: 9, title: '魔法少女の日常', source: src)),
    );
    await t.pumpAndSettle();
    expect(find.text('加载失败'), findsOneWidget);
    await t.tap(find.text('重试'));
    await t.pumpAndSettle();
    expect(find.text('第1話のタイトル'), findsOneWidget);
  });

  testWidgets('tapping the series bar opens the chapter list', (t) async {
    Session.instance.debugSource = _SeriesSource();
    _phone(t);
    await t.pumpWidget(
      _app(NovelPage(novel: _chapter(2), heroTag: 'series-test')),
    );
    await _waitForText(t);
    await t.tap(find.text('系列 · 魔法少女の日常'));
    await t.pumpAndSettle();
    expect(find.byType(SeriesPage), findsOneWidget);
    expect(find.text('第5話のタイトル'), findsOneWidget);
    // The chapter being read takes the reader back to it.
    await t.tap(find.text('第2話のタイトル'));
    await t.pumpAndSettle();
    expect(find.byType(SeriesPage), findsNothing);
    expect(find.byType(NovelPage), findsOneWidget);
    await _close(t);
  });

  testWidgets('the back-to-top button shows deep in the text and goes home', (
    t,
  ) async {
    Session.instance.debugSource = _SeriesSource();
    _phone(t);
    await t.pumpWidget(_app(NovelPage(novel: _chapter(1), heroTag: 'top')));
    await _waitForText(t);
    // At the header it stays hidden, even with the bars up.
    expect(_opacity(t), 0);
    for (var i = 0; i < 6; i++) {
      _pos(t).jumpTo(_pos(t).pixels + 2000);
      await t.pump();
    }
    // Scrolling back up a little brings the bars, and the button, back.
    _pos(t).jumpTo(_pos(t).pixels - 200);
    await t.pump();
    await t.pumpAndSettle();
    expect(_opacity(t), 1);
    await t.tap(find.byType(BackToTopButton));
    await t.pumpAndSettle();
    expect(_pos(t).pixels, 0);
    expect(_opacity(t), 0);
    await _close(t);
  });
}

class _FailingOnce extends _SeriesSource {
  bool _failed = false;

  @override
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next}) async {
    if (!_failed) {
      _failed = true;
      throw Exception('offline');
    }
    return super.novelSeries(seriesId, next: next);
  }
}
