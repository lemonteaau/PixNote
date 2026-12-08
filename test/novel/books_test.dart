import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/novel/book_page.dart';
import 'package:pixnote/novel/books.dart';
import 'package:pixnote/novel/replace_store.dart';

import '../search/fake_source.dart';

Novel _novel(int id, {String? title, int day = 0, int? seriesId}) => Novel(
  id: id,
  title: title ?? '物語 $id',
  author: testAuthor,
  createDate: DateTime(2024, 1, day == 0 ? id : day),
  textLength: 1000 * id,
  seriesId: seriesId,
);

void main() {
  group('defaultBookTitle', () {
    test('keeps what the titles start with, without numbers', () {
      expect(defaultBookTitle([_novel(1), _novel(2)]), '物語');
      expect(
        defaultBookTitle([
          _novel(1, title: '星の海（前編）'),
          _novel(2, title: '星の海（後編）'),
        ]),
        '星の海',
      );
      expect(
        defaultBookTitle([
          _novel(1, title: '夏天的故事 第一章'),
          _novel(2, title: '夏天的故事 第二章'),
        ]),
        '夏天的故事',
      );
    });

    test('falls back to the first title', () {
      expect(
        defaultBookTitle([_novel(1, title: 'Alpha'), _novel(2, title: 'Beta')]),
        'Alpha',
      );
    });
  });

  group('BookStore', () {
    test('a new book is ordered by publish date', () {
      final books = BookStore.memory();
      final b = books.merge([_novel(3), _novel(1), _novel(2, day: 9)])!;
      expect(b.chapters.map((n) => n.id), [1, 3, 2]);
      expect(b.title, '物語');
      expect(books.bookOf(3)?.id, b.id);
      expect(b.after(1)?.id, 3);
      expect(b.before(1), isNull);
      expect(b.after(2), isNull);
    });

    test('one novel is not a book', () {
      final books = BookStore.memory();
      expect(books.merge([_novel(1)]), isNull);
      expect(books.bookOf(1), isNull);
    });

    test('merging with a novel in a book adds to it and takes in others', () {
      final books = BookStore.memory();
      final a = books.merge([_novel(1), _novel(2)])!;
      final b = books.merge([_novel(5), _novel(6)])!;
      books.reorder(a.id, 1, 0);
      final c = books.merge([_novel(2), _novel(9), _novel(5)])!;
      expect(c.id, a.id);
      // The book keeps its order; what comes in goes after by date.
      expect(c.chapters.map((n) => n.id), [2, 1, 5, 6, 9]);
      expect(books.byId(b.id), isNull);
      expect(books.bookOf(6)?.id, a.id);
    });

    test('reorder, take out, split', () {
      final books = BookStore.memory();
      final b = books.merge([_novel(1), _novel(2), _novel(3)])!;
      books.reorder(b.id, 0, 2);
      expect(books.byId(b.id)!.chapters.map((n) => n.id), [2, 3, 1]);
      expect(books.remove(3), isFalse);
      expect(books.bookOf(3), isNull);
      // One chapter left: the book comes apart.
      expect(books.remove(1), isTrue);
      expect(books.byId(b.id), isNull);
      expect(books.bookOf(2), isNull);

      final again = books.merge([_novel(1), _novel(2)])!;
      books.split(again.id);
      expect(books.books, isEmpty);
    });

    test('remembers the last chapter read and what the reader learnt', () {
      final books = BookStore.memory();
      final b = books.merge([_novel(1), _novel(2)])!;
      books.markRead(2);
      expect(books.byId(b.id)!.lastRead, 2);
      books.refresh(
        Novel(
          id: 2,
          title: '物語 2 改',
          author: testAuthor,
          createDate: DateTime(2024),
          textLength: 777,
        ),
      );
      final c = books.byId(b.id)!.chapters.last;
      expect((c.title, c.textLength), ('物語 2 改', 777));
    });

    test('round-trips through JSON', () {
      final books = BookStore.memory();
      final b = books.merge([_novel(1), _novel(2)])!;
      books.markRead(1);
      final back = NovelBook.fromJson(books.byId(b.id)!.toJson())!;
      expect(back.id, b.id);
      expect(back.title, b.title);
      expect(back.lastRead, 1);
      expect(back.chapters.map((n) => (n.id, n.title, n.textLength)), [
        (1, '物語 1', 1000),
        (2, '物語 2', 2000),
      ]);
      expect(back.chapters.first.createDate, DateTime(2024, 1, 1));
      expect(back.chapters.first.author.id, testAuthor.id);
    });
  });

  group('replacements', () {
    test('a book has its own key; parts carry theirs over', () {
      final books = BookStore.memory();
      final rules = ReplaceStore.memory();
      rules.add('novel:1', 'Alice', 'アリス');
      rules.add('novel:2', 'Alice', '爱丽丝');
      rules.add('novel:2', 'Bob', 'ボブ');
      final b = mergeIntoBook(
        [_novel(2), _novel(1)],
        books: books,
        rules: rules,
      )!;
      expect(bookKeyOf(_novel(1), books: books), 'book:${b.id}');
      // The earlier chapter wins.
      expect(rules.rules('book:${b.id}').map((r) => '${r.from}→${r.to}'), [
        'Alice→アリス',
        'Bob→ボブ',
      ]);

      // A book taken in brings its replacements and is gone.
      final other = mergeIntoBook(
        [_novel(5), _novel(6)],
        books: books,
        rules: rules,
      )!;
      rules.add('book:${other.id}', 'Carol', 'キャロル');
      mergeIntoBook([_novel(1), _novel(5)], books: books, rules: rules);
      expect(rules.rules('book:${other.id}'), isEmpty);
      expect(rules.rules('book:${b.id}').map((r) => r.from), [
        'Alice',
        'Bob',
        'Carol',
      ]);

      splitBook(b.id, books: books, rules: rules);
      expect(rules.rules('book:${b.id}'), isEmpty);
      expect(bookKeyOf(_novel(1), books: books), 'novel:1');
    });

    test('taking out the second-last chapter deletes them too', () {
      final books = BookStore.memory();
      final rules = ReplaceStore.memory();
      final b = mergeIntoBook(
        [_novel(1), _novel(2)],
        books: books,
        rules: rules,
      )!;
      rules.add('book:${b.id}', 'x', 'y');
      removeFromBook(1, books: books, rules: rules);
      expect(books.byId(b.id), isNull);
      expect(rules.rules('book:${b.id}'), isEmpty);
    });
  });

  group('pages', () {
    Widget app(Widget home) =>
        MaterialApp(theme: buildTheme(Brightness.light), home: home);

    testWidgets('pick: series are left out, two picks make a book', (
      tester,
    ) async {
      final books = BookStore.memory();
      final src = FakeSource()
        ..userNovelList = [
          _novel(3),
          _novel(2),
          _novel(8, title: '別の連載', seriesId: 4),
          _novel(1),
        ];
      await tester.pumpWidget(
        app(
          BookPickPage(
            author: testAuthor,
            initial: _novel(1),
            books: books,
            src: src,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('別の連載'), findsNothing);
      expect(find.text('至少选两篇'), findsOneWidget);
      await tester.tap(find.text('物語 3'));
      await tester.pump();
      expect(find.text('合并 2 篇'), findsOneWidget);
      await tester.tap(find.text('合并 2 篇'));
      await tester.pump();
      final b = books.bookOf(1)!;
      expect(b.chapters.map((n) => n.id), [1, 3]);
      // Let the toast go away.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('pick: says so when there is nothing else to merge', (
      tester,
    ) async {
      final src = FakeSource()
        ..userNovelList = [_novel(8, title: '別の連載', seriesId: 4), _novel(1)];
      await tester.pumpWidget(
        app(
          BookPickPage(
            author: testAuthor,
            initial: _novel(1),
            books: BookStore.memory(),
            src: src,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('物語 1'), findsOneWidget);
      expect(find.text('${testAuthor.name} 没有别的单篇小说可以合并'), findsOneWidget);
    });

    testWidgets('book page lists the chapters and where reading stopped', (
      tester,
    ) async {
      final books = BookStore.memory();
      final b = books.merge([_novel(1), _novel(2), _novel(3)])!;
      books.markRead(2);
      await tester.pumpWidget(app(BookPage(bookId: b.id, books: books)));
      expect(find.text('物語'), findsOneWidget);
      expect(find.text('第 3 章'), findsOneWidget);
      expect(find.text('继续读第 2 章'), findsOneWidget);
      expect(find.textContaining('3 章 · 6000 字'), findsOneWidget);

      books.split(b.id);
      await tester.pump();
      expect(find.text('这本书已经拆开了'), findsOneWidget);
    });
  });
}
