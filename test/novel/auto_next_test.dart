import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/novel/chrome.dart';
import 'package:pixnote/novel/countdown.dart';
import 'package:pixnote/novel/reader_settings.dart';

void main() {
  group('ReaderPrefs.autoNextDelay', () {
    test('defaults to 5 seconds', () {
      expect(const ReaderPrefs().autoNextDelay, 5);
    });

    test('snaps stored values to the nearest choice', () {
      const p = ReaderPrefs();
      expect(p.copyWith(autoNextDelay: 0).autoNextDelay, 0);
      expect(p.copyWith(autoNextDelay: 4).autoNextDelay, 3);
      expect(p.copyWith(autoNextDelay: 7).autoNextDelay, 5);
      expect(p.copyWith(autoNextDelay: 8).autoNextDelay, 10);
      expect(p.copyWith(autoNextDelay: 99).autoNextDelay, 30);
      expect(p.copyWith(autoNextDelay: -3).autoNextDelay, 0);
    });

    test('steps through the choices and stops at the ends', () {
      expect(ReaderPrefs.stepNextDelay(5, 1), 10);
      expect(ReaderPrefs.stepNextDelay(5, -1), 3);
      expect(ReaderPrefs.stepNextDelay(3, -1), 0);
      expect(ReaderPrefs.stepNextDelay(0, -1), 0);
      expect(ReaderPrefs.stepNextDelay(30, 1), 30);
      expect(ReaderPrefs.stepNextDelay(7, 1), 10);
    });

    test('is part of equality but does not need a relayout', () {
      const a = ReaderPrefs();
      final b = a.copyWith(autoNextDelay: 10);
      expect(a == b, isFalse);
      expect(a.hashCode == b.hashCode, isFalse);
      expect(b.relayoutFrom(a), isFalse);
    });
  });

  group('ChapterCountdown', () {
    testWidgets('counts down once a second, then calls onDone', (t) async {
      var done = 0;
      final c = ChapterCountdown(onDone: () => done++);
      addTearDown(c.dispose);
      c.start(3);
      expect(c.value, 3);
      await t.pump(const Duration(seconds: 1));
      expect(c.value, 2);
      await t.pump(const Duration(seconds: 1));
      expect(c.value, 1);
      expect(done, 0);
      await t.pump(const Duration(seconds: 1));
      expect(c.value, isNull);
      expect(c.running, isFalse);
      expect(done, 1);
      await t.pump(const Duration(seconds: 5));
      expect(done, 1);
    });

    testWidgets('cancel stops without onDone', (t) async {
      var done = 0;
      final c = ChapterCountdown(onDone: () => done++);
      addTearDown(c.dispose);
      c.start(2);
      await t.pump(const Duration(seconds: 1));
      c.cancel();
      await t.pump(const Duration(seconds: 5));
      expect(c.value, isNull);
      expect(done, 0);
    });

    testWidgets('finishNow calls onDone once, only while running', (t) async {
      var done = 0;
      final c = ChapterCountdown(onDone: () => done++);
      addTearDown(c.dispose);
      c.finishNow();
      expect(done, 0);
      c.start(5);
      c.finishNow();
      expect(done, 1);
      expect(c.running, isFalse);
      await t.pump(const Duration(seconds: 10));
      expect(done, 1);
    });

    testWidgets('stands still while paused', (t) async {
      var done = 0;
      final c = ChapterCountdown(onDone: () => done++);
      addTearDown(c.dispose);
      c.start(2);
      c.paused = true;
      await t.pump(const Duration(seconds: 10));
      expect(c.value, 2);
      expect(done, 0);
      c.paused = false;
      await t.pump(const Duration(seconds: 2));
      expect(done, 1);
    });

    testWidgets('restarting replaces the running count', (t) async {
      var done = 0;
      final c = ChapterCountdown(onDone: () => done++);
      addTearDown(c.dispose);
      c.start(2);
      await t.pump(const Duration(seconds: 1));
      c.start(3);
      expect(c.value, 3);
      await t.pump(const Duration(seconds: 2));
      expect(done, 0);
      await t.pump(const Duration(seconds: 1));
      expect(done, 1);
    });
  });

  testWidgets('NextChapterPrompt shows the seconds and the buttons work', (
    t,
  ) async {
    final seconds = ValueNotifier<int?>(5);
    addTearDown(seconds.dispose);
    var now = 0, cancel = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: NextChapterPrompt(
              palette: ReaderPalette.of(ReaderBg.auto, Brightness.light),
              seconds: seconds,
              title: '第二话',
              onNow: () => now++,
              onCancel: () => cancel++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('5 秒后进入下一话'), findsOneWidget);
    expect(find.text('第二话'), findsOneWidget);
    seconds.value = 4;
    await t.pump();
    expect(find.text('4 秒后进入下一话'), findsOneWidget);
    // Keeps the last number while fading out.
    seconds.value = null;
    await t.pump();
    expect(find.text('4 秒后进入下一话'), findsOneWidget);
    await t.tap(find.text('立即'));
    await t.tap(find.text('取消'));
    expect(now, 1);
    expect(cancel, 1);
  });
}
