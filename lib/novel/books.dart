/// Books: separate novels the user put together to read as one.
///
/// Some authors post one story as separate novels instead of as a series.
/// Put together into a book, they read like a series: previous / next
/// follow the book's order, and word replacements apply to every chapter.
/// Books live on this device only. Ported from the Pixes fork.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

class NovelBook {
  const NovelBook({
    required this.id,
    required this.title,
    required this.chapters,
    this.lastRead,
  });

  final int id;
  final String title;

  /// In reading order; at least two.
  final List<Novel> chapters;

  /// The chapter last opened in the reader.
  final int? lastRead;

  int indexOf(int novelId) => chapters.indexWhere((n) => n.id == novelId);

  Novel? before(int novelId) {
    final i = indexOf(novelId);
    return i > 0 ? chapters[i - 1] : null;
  }

  Novel? after(int novelId) {
    final i = indexOf(novelId);
    return i >= 0 && i + 1 < chapters.length ? chapters[i + 1] : null;
  }

  NovelBook copyWith({String? title, List<Novel>? chapters, int? lastRead}) =>
      NovelBook(
        id: id,
        title: title ?? this.title,
        chapters: chapters ?? this.chapters,
        lastRead: lastRead ?? this.lastRead,
      );

  Map<String, dynamic> toJson() => {
    'i': id,
    't': title,
    'c': [for (final n in chapters) _encode(n)],
    if (lastRead != null) 'r': lastRead,
  };

  /// Null for an entry this version cannot read.
  static NovelBook? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['i'], title = j['t'], list = j['c'];
    if (id is! int || title is! String || list is! List) return null;
    final chapters = [
      for (final e in list)
        if (e is Map) _decode(e),
    ];
    if (chapters.length < 2) return null;
    return NovelBook(
      id: id,
      title: title,
      chapters: List.unmodifiable(chapters),
      lastRead: j['r'] as int?,
    );
  }

  // Only what lists and the reader's first frame need; the reader loads
  // the rest.
  static Map<String, dynamic> _encode(Novel n) => {
    'i': n.id,
    't': n.title,
    if (n.cover.isNotEmpty) 'cv': n.cover,
    'd': n.createDate.millisecondsSinceEpoch,
    if (n.textLength > 0) 'l': n.textLength,
    'a': n.author.id,
    if (n.author.name.isNotEmpty) 'an': n.author.name,
    if (n.isAi) 'ai': 1,
    if (n.xRestrict != 0) 'x': n.xRestrict,
  };

  static Novel _decode(Map j) => Novel(
    id: j['i'] as int? ?? 0,
    title: j['t'] as String? ?? '',
    cover: j['cv'] as String? ?? '',
    createDate: DateTime.fromMillisecondsSinceEpoch(j['d'] as int? ?? 0),
    textLength: j['l'] as int? ?? 0,
    author: Author(id: j['a'] as int? ?? 0, name: j['an'] as String? ?? ''),
    isAi: j['ai'] == 1,
    xRestrict: j['x'] as int? ?? 0,
  );
}

/// What a book's title starts as: what its chapter titles have in common
/// at the start, without trailing numbers and separators, or else the
/// first chapter's title.
String defaultBookTitle(List<Novel> chapters) {
  final titles = [for (final n in chapters) n.title.trim()];
  if (titles.isEmpty) return '';
  var prefix = titles.first;
  for (final t in titles.skip(1)) {
    var i = 0;
    while (i < prefix.length && i < t.length && prefix[i] == t[i]) {
      i++;
    }
    prefix = prefix.substring(0, i);
  }
  // 「物語 1」「物語 2」→「物語」; 「物語（上）」「物語（下）」→「物語」.
  prefix = prefix.replaceFirst(_trailing, '');
  return prefix.length >= 2 ? prefix : titles.first;
}

final _trailing = RegExp(
  r'[\s\d０-９一二三四五六七八九十百第其之前后後上中下篇章话話部巻卷\-–—_~～・·:：#＃.,，、。!！?？()（）\[\]【】「」『』〈〉《》<>]+$',
);

/// The user's books, kept in memory and written to SharedPreferencesAsync
/// as one JSON list after every change. Nothing is written until [load] has
/// run, so tests and the memory store never touch storage.
class BookStore extends ChangeNotifier {
  BookStore._({this.persist = true});
  static final instance = BookStore._();

  @visibleForTesting
  factory BookStore.memory() => BookStore._(persist: false);

  static const _key = 'novel.books.v1';

  final bool persist;
  final _books = <int, NovelBook>{};
  final _byNovel = <int, int>{};
  var _nextId = 1;

  SharedPreferencesAsync? _prefs;
  Future<void> _writing = Future.value();

  Future<void> load() async {
    if (!persist) return;
    final prefs = _prefs = SharedPreferencesAsync();
    try {
      final raw = await prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final e in list) {
        final b = NovelBook.fromJson(e);
        // A novel is in one book at most; books made before loading win.
        if (b == null || b.chapters.any((n) => _byNovel.containsKey(n.id))) {
          continue;
        }
        if (_books.containsKey(b.id)) continue;
        _put(b);
        if (b.id >= _nextId) _nextId = b.id + 1;
      }
      notifyListeners();
    } catch (_) {
      // Unreadable: start empty rather than fail start-up.
    }
  }

  /// Done when every change so far is written.
  Future<void> flush() => _writing;

  /// Drops what is in memory and reads the storage again (after a restore).
  Future<void> reload() async {
    _books.clear();
    _byNovel.clear();
    await load();
    notifyListeners();
  }

  /// Every book, newest first.
  List<NovelBook> get books =>
      _books.values.toList()..sort((a, b) => b.id.compareTo(a.id));

  NovelBook? byId(int id) => _books[id];

  /// The book novel [novelId] is in.
  NovelBook? bookOf(int novelId) {
    final id = _byNovel[novelId];
    return id == null ? null : _books[id];
  }

  /// Puts [novels] together. When some are already in books, the first of
  /// those books takes in the rest and the other books; otherwise a new
  /// book starts, ordered by publish date. Null when that leaves fewer
  /// than two chapters. [onMerged] gets the book and, in reading order,
  /// the books and novels it took in, so their replacements can follow.
  NovelBook? merge(
    Iterable<Novel> novels, {
    void Function(NovelBook book, List<String> from)? onMerged,
  }) {
    final picked = <int, Novel>{for (final n in novels) n.id: n};
    final into = [for (final n in picked.values) ?bookOf(n.id)];
    final keep = into.isEmpty ? null : into.first;
    final absorbed = {
      for (final b in into)
        if (b.id != keep?.id) b.id: b,
    }.values.toList();

    final chapters = <Novel>[...?keep?.chapters];
    final seen = {for (final n in chapters) n.id};
    final added = <Novel>[];
    for (final b in absorbed) {
      for (final n in b.chapters) {
        if (seen.add(n.id)) added.add(n);
      }
    }
    for (final n in picked.values) {
      if (seen.add(n.id)) added.add(n);
    }
    // A book keeps its order; what comes in goes after, by publish date.
    added.sort((a, b) => a.createDate.compareTo(b.createDate));
    chapters.addAll(added);
    if (chapters.length < 2) return null;

    for (final b in absorbed) {
      _drop(b);
    }
    final book = keep == null
        ? NovelBook(
            id: _nextId++,
            title: defaultBookTitle(chapters),
            chapters: List.unmodifiable(chapters),
          )
        : keep.copyWith(chapters: List.unmodifiable(chapters));
    _put(book);
    onMerged?.call(book, [
      if (keep == null) ...[
        for (final n in chapters) 'novel:${n.id}',
      ] else ...[
        for (final b in absorbed) 'book:${b.id}',
        for (final n in added)
          if (!absorbed.any((b) => b.indexOf(n.id) >= 0)) 'novel:${n.id}',
      ],
    ]);
    _changed();
    return book;
  }

  void rename(int bookId, String title) {
    final b = _books[bookId];
    final t = title.trim();
    if (b == null || t.isEmpty || t == b.title) return;
    _put(b.copyWith(title: t));
    _changed();
  }

  /// Moves chapter [from] so that it ends up at [to].
  void reorder(int bookId, int from, int to) {
    final b = _books[bookId];
    if (b == null || from == to) return;
    final list = List.of(b.chapters);
    list.insert(to, list.removeAt(from));
    _put(b.copyWith(chapters: List.unmodifiable(list)));
    _changed();
  }

  /// Takes novel [novelId] out of its book. A book left with one chapter
  /// comes apart; true then.
  bool remove(int novelId) {
    final b = bookOf(novelId);
    if (b == null) return false;
    final list = [
      for (final n in b.chapters)
        if (n.id != novelId) n,
    ];
    _byNovel.remove(novelId);
    if (list.length < 2) {
      _drop(b);
      _changed();
      return true;
    }
    _put(b.copyWith(chapters: List.unmodifiable(list)));
    _changed();
    return false;
  }

  /// Splits [bookId] back into separate novels.
  void split(int bookId) {
    final b = _books[bookId];
    if (b == null) return;
    _drop(b);
    _changed();
  }

  /// Remembers that chapter [novelId] was opened.
  void markRead(int novelId) {
    final b = bookOf(novelId);
    if (b == null || b.lastRead == novelId) return;
    _put(b.copyWith(lastRead: novelId));
    _changed();
  }

  /// Keeps what the reader learnt about a chapter (title, cover, length)
  /// for the book's list.
  void refresh(Novel n) {
    final b = bookOf(n.id);
    if (b == null) return;
    final i = b.indexOf(n.id);
    final had = b.chapters[i];
    if (had.title == n.title &&
        had.cover == n.cover &&
        had.textLength == n.textLength) {
      return;
    }
    final list = List.of(b.chapters);
    list[i] = Novel(
      id: n.id,
      title: n.title.isEmpty ? had.title : n.title,
      cover: n.cover.isEmpty ? had.cover : n.cover,
      createDate: n.createDate.millisecondsSinceEpoch > 0
          ? n.createDate
          : had.createDate,
      textLength: n.textLength > 0 ? n.textLength : had.textLength,
      author: n.author.name.isEmpty ? had.author : n.author,
      isAi: n.isAi,
      xRestrict: n.xRestrict,
    );
    _put(b.copyWith(chapters: List.unmodifiable(list)));
    _changed();
  }

  void _put(NovelBook b) {
    _books[b.id] = b;
    for (final n in b.chapters) {
      _byNovel[n.id] = b.id;
    }
  }

  void _drop(NovelBook b) {
    _books.remove(b.id);
    _byNovel.removeWhere((_, id) => id == b.id);
  }

  void _changed() {
    notifyListeners();
    final prefs = _prefs;
    if (!persist || prefs == null) return;
    final json = jsonEncode([for (final b in _books.values) b.toJson()]);
    final empty = _books.isEmpty;
    _writing = _writing
        .then((_) => empty ? prefs.remove(_key) : prefs.setString(_key, json))
        .catchError((Object _) {});
  }
}
