import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/novel/book_text.dart';
import 'package:pixnote/novel/markup.dart';
import 'package:pixnote/novel/replace.dart';
import 'package:pixnote/novel/replace_page.dart';
import 'package:pixnote/novel/replace_store.dart';

import '../search/fake_source.dart';

ReplaceRule _rule(int id, String from, String to, {bool enabled = true}) =>
    ReplaceRule(id: id, from: from, to: to, enabled: enabled);

Novel _novel(int id, {int? seriesId, String? title}) => Novel(
  id: id,
  title: title ?? '第$id话',
  author: testAuthor,
  createDate: DateTime(2024, 1, id),
  seriesId: seriesId,
  seriesTitle: seriesId == null ? null : '魔法少女の日常',
);

/// A source whose series come in pages of two.
class _SeriesSource extends FakeSource {
  _SeriesSource(this.series);
  final List<Novel> series;
  int calls = 0;
  bool failSecondPage = false;

  @override
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next}) async {
    calls++;
    final from = int.tryParse(next ?? '0') ?? 0;
    if (from > 0 && failSecondPage) throw Exception('offline');
    final end = (from + 2).clamp(0, series.length);
    return PageOf(
      series.sublist(from, end),
      end < series.length ? '$end' : null,
    );
  }
}

void main() {
  group('TextReplacer', () {
    test('replaces every rule in one pass', () {
      final r = TextReplacer([
        _rule(1, 'アリス', 'Alice'),
        _rule(2, 'Alice', 'Bob'),
        _rule(3, 'ボブ', ''),
      ]);
      // Text put in by a rule is not replaced again, whatever the order.
      expect(r.apply('アリスとボブとAlice'), 'AliceととBob');
    });

    test('prefers the longest word', () {
      final r = TextReplacer([
        _rule(1, 'アリス', 'A'),
        _rule(2, 'アリスさん', 'Ms. A'),
      ]);
      expect(r.apply('アリスさんとアリス'), 'Ms. AとA');
      expect(r.matches('アリスさんとアリス').map((m) => m.rule.id), [2, 1]);
    });

    test('skips disabled and empty rules and escapes the words', () {
      final r = TextReplacer([
        _rule(1, 'a', 'x', enabled: false),
        _rule(2, '', 'y'),
        _rule(3, '(.*)', 'z'),
      ]);
      expect(r.apply('a (.*) b'), 'a z b');
      expect(r.rules.map((e) => e.id), [3]);
      expect(
        TextReplacer([_rule(1, 'a', 'b', enabled: false)]).isEmpty,
        isTrue,
      );
    });

    test('rules round-trip through JSON', () {
      for (final r in [_rule(4, 'a', ''), _rule(5, 'b', 'c', enabled: false)]) {
        expect(ReplaceRule.fromJson(r.toJson()), r);
      }
      expect(ReplaceRule.fromJson({'i': 'x'}), isNull);
      expect(ReplaceRule.fromJson(null), isNull);
    });
  });

  group('documents', () {
    const raw =
        '[chapter:アリスの話]\n'
        'アリスは[[rb:アリス > ありす]]で[[jumpuri:アリス > https://example.com/アリス]]\n'
        '[uploadedimage:1]';
    final replacer = TextReplacer([_rule(1, 'アリス', 'Alice')]);

    test('replaces the text but leaves markup and offsets alone', () {
      final doc = parseNovel(raw);
      final out = replaceDoc(doc, replacer);

      expect(out.blocks, hasLength(doc.blocks.length));
      for (var i = 0; i < doc.blocks.length; i++) {
        expect(out.blocks[i].start, doc.blocks[i].start);
        expect(out.blocks[i].end, doc.blocks[i].end);
      }
      expect(out.length, doc.length);
      expect((out.blocks[0] as ChapterBlock).title, 'Aliceの話');
      expect(out.chapters.single.title, 'Aliceの話');
      final inlines = blockInlines(out.blocks[1])!;
      expect(inlinesText(inlines), 'AliceはAliceでAlice');
      expect((inlines[1] as InlineRuby).ruby, 'ありす');
      expect((inlines[3] as InlineLink).url, 'https://example.com/アリス');
      expect(identical(out.blocks[2], doc.blocks[2]), isTrue);

      final matches = inlineMatches(
        blockInlines(doc.blocks[1])!,
        replacer,
      ).toList();
      expect(
        [for (final m in matches) (m.start, m.end)],
        [(0, 3), (4, 7), (8, 11)],
      );
      expect(identical(replaceDoc(doc, TextReplacer.empty), doc), isTrue);
    });

    test('blocks nothing changed in stay the same objects', () {
      final doc = parseNovel('アリス\nボブ\nアリス');
      final out = replaceDoc(doc, replacer);
      expect(identical(out.blocks[1], doc.blocks[1]), isTrue);
      expect(identical(out.blocks[0], doc.blocks[0]), isFalse);
      final none = replaceDoc(doc, TextReplacer([_rule(1, 'x', 'y')]));
      expect(identical(none, doc), isTrue);
    });

    test('keeps paragraph spacing', () {
      final doc = parseNovel('アリス\n\n\nアリス');
      final out = replaceDoc(doc, replacer);
      expect(
        (out.blocks[1] as ParagraphBlock).gap,
        (doc.blocks[1] as ParagraphBlock).gap,
      );
    });

    test('long texts are replaced off the UI isolate the same way', () async {
      final long = List.filled(900, 'アリスは森へ行った。').join('\n');
      expect(long.length, greaterThan(8000));
      final doc = await parseNovelReplaced(long, replacer);
      final sync = replaceDoc(parseNovel(long), replacer);
      expect(doc.blocks, hasLength(sync.blocks.length));
      expect(inlinesText(blockInlines(doc.blocks.last)!), 'Aliceは森へ行った。');
      expect(doc.length, long.length);
    });

    test('cuts the text around a match', () {
      final text = '${'a' * 30}MATCH${'b' * 60}';
      final e = textExcerpt(text, 30, 35, before: 5, after: 5);
      expect(e.before, '…aaaaa');
      expect(e.match, 'MATCH');
      expect(e.after, 'bbbbb…');
      final whole = textExcerpt('xMy', 1, 2);
      expect((whole.before, whole.after), ('x', 'y'));
    });
  });

  group('ReplaceStore', () {
    test('keeps rules per book and caches the replacer', () {
      final store = ReplaceStore.memory();
      var notified = 0;
      store.addListener(() => notified++);

      final a = store.add('series:1', 'アリス', 'Alice');
      final r1 = store.replacer('series:1');
      expect(identical(store.replacer('series:1'), r1), isTrue);
      expect(store.rules('novel:2'), isEmpty);

      store.update('series:1', a.copyWith(enabled: false));
      expect(store.rules('series:1').single.enabled, isFalse);
      expect(identical(store.replacer('series:1'), r1), isFalse);
      expect(store.replacer('series:1').isEmpty, isTrue);

      final b = store.add('series:1', 'ボブ', 'Bob');
      expect(b.id, isNot(a.id));
      store.remove('series:1', a);
      expect(store.rules('series:1'), [b]);
      store.removeBook('series:1');
      expect(store.rules('series:1'), isEmpty);
      expect(notified, 5);
    });

    test('addAll leaves out words the book already replaces', () {
      final store = ReplaceStore.memory();
      store.add('book:1', 'x', 'kept');
      store.addAll('book:1', [
        _rule(90, 'x', 'dropped'),
        _rule(91, 'p', 'q', enabled: false),
        _rule(92, 'p', 'twice'),
      ]);
      final rules = store.rules('book:1');
      expect(
        [for (final r in rules) (r.from, r.to, r.enabled)],
        [('x', 'kept', true), ('p', 'q', false)],
      );
      expect(rules.map((r) => r.id).toSet(), hasLength(2));
    });

    test('a novel uses its series, else itself', () {
      expect(bookKeyOf(_novel(3, seriesId: 9)), 'series:9');
      expect(bookKeyOf(_novel(3)), 'novel:3');
    });
  });

  group('BookText', () {
    setUp(BookText.clearCache);

    test(
      'loads every chapter, a few at a time, and retries failures',
      () async {
        final novels = [for (var i = 1; i <= 5; i++) _novel(i)];
        final fetched = <int>[];
        var running = 0, most = 0;
        var failOnce = {3};
        final text = BookText(
          chapters: () async => novels,
          fetch: (id) async {
            running++;
            most = running > most ? running : most;
            await Future<void>.delayed(Duration.zero);
            running--;
            fetched.add(id);
            if (failOnce.remove(id)) throw Exception('offline');
            return 'chapter $id';
          },
        );
        await text.load();
        expect(most, lessThanOrEqualTo(3));
        expect(text.total, 5);
        expect(text.loadedCount, 4);
        expect(text.failedCount, 1);
        expect(text.isComplete, isFalse);

        await text.load();
        expect(text.isComplete, isTrue);
        expect(text.chapters.map((c) => c.novel.id), [1, 2, 3, 4, 5]);
        expect(
          inlinesText(blockInlines(text.chapters.elementAt(2).doc.blocks[0])!),
          'chapter 3',
        );
        expect(fetched.where((id) => id == 3), hasLength(2));
        text.dispose();
      },
    );

    test('texts the reader handed over are not downloaded again', () async {
      BookText.remember(1, 'from the reader');
      final fetched = <int>[];
      final text = BookText(
        chapters: () async => [_novel(1), _novel(2)],
        fetch: (id) async {
          fetched.add(id);
          return 'downloaded';
        },
      );
      await text.load();
      expect(fetched, [2]);
      expect(
        inlinesText(blockInlines(text.chapters.first.doc.blocks[0])!),
        'from the reader',
      );
      text.dispose();
    });

    test('an error listing chapters can be retried', () async {
      var fail = true;
      final text = BookText(
        chapters: () async {
          if (fail) throw Exception('offline');
          return [_novel(1)];
        },
        fetch: (id) async => 'x',
      );
      await text.load();
      expect(text.error, isNotNull);
      fail = false;
      await text.load();
      expect(text.error, isNull);
      expect(text.isComplete, isTrue);
      text.dispose();
    });

    test('a series is listed page by page', () async {
      final series = [for (var i = 1; i <= 5; i++) _novel(i, seriesId: 9)];
      final src = _SeriesSource(series);
      expect((await bookChaptersOf(series[2], src)).map((n) => n.id), [
        1,
        2,
        3,
        4,
        5,
      ]);
      expect(src.calls, 3);

      // A later page failing keeps what came before it.
      src.failSecondPage = true;
      expect(await allSeriesNovels(src, 9), hasLength(2));
      expect((await bookChaptersOf(_novel(7), src)).map((n) => n.id), [7]);
    });
  });

  group('page', () {
    Future<Future<ReplaceJump?> Function()> open(
      WidgetTester tester,
      Widget page,
    ) async {
      final result = Completer<ReplaceJump?>();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async => result.complete(
                  await Navigator.of(
                    context,
                  ).push<ReplaceJump>(MaterialPageRoute(builder: (_) => page)),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      return () => result.future;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('adds, counts, turns off and deletes a rule', (tester) async {
      final store = ReplaceStore.memory();
      final text = BookText(
        chapters: () async => [_novel(40)],
        fetch: (id) async => 'Alice met Bob.\nAlice left.',
      );
      await open(
        tester,
        ReplacePage(novel: _novel(40), store: store, text: text),
      );
      await tester.tap(find.text('open'));
      await settle(tester);

      expect(find.text('还没有替换词'), findsOneWidget);
      expect(find.text('只对这一篇生效'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add_rounded));
      await settle(tester);
      expect(find.text('添加替换词'), findsWidgets);
      await tester.enterText(find.byType(EditableText).at(0), 'Alice');
      await tester.enterText(find.byType(EditableText).at(1), 'アリス');
      await tester.tap(find.text('保存'));
      await settle(tester);

      expect(store.rules('novel:40').single.to, 'アリス');
      expect(find.text('2 处'), findsOneWidget);

      // The same word twice is refused.
      await tester.tap(find.byIcon(Icons.add_rounded));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).at(0), 'Alice');
      await tester.tap(find.text('保存'));
      await tester.pump();
      expect(find.text('这个词已经有替换了'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await settle(tester);

      await tester.tap(find.byType(CupertinoSwitch));
      await settle(tester);
      expect(store.rules('novel:40').single.enabled, isFalse);
      expect(find.text('已停用'), findsOneWidget);

      await tester.longPress(find.text('Alice  →  アリス', findRichText: true));
      await settle(tester);
      await tester.tap(find.text('删除'));
      await settle(tester);
      expect(store.rules('novel:40'), isEmpty);
      expect(find.text('还没有替换词'), findsOneWidget);
    });
  });
}
