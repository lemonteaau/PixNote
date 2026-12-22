import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../state/session.dart';
import 'books.dart';
import 'markup.dart';
import 'offline.dart';

/// A chapter of a book with its parsed text (no replacements applied).
class BookChapter {
  const BookChapter(this.index, this.novel, this.doc);

  /// Position in the book, from 0.
  final int index;
  final Novel novel;
  final NovelDoc doc;
}

/// Every novel of series [seriesId] in reading order. When a later page
/// fails, the chapters loaded until then are returned; when the first does,
/// the ones saved for offline reading, if any.
Future<List<Novel>> allSeriesNovels(PixivSource src, int seriesId) async {
  try {
    return await _seriesNovels(src, seriesId);
  } catch (_) {
    final saved = OfflineNovels.instance.shelf(
      OfflineShelf.seriesKey(seriesId),
    );
    if (saved == null) rethrow;
    return saved.novels;
  }
}

/// Every novel of series [seriesId], or an error: a list with its end
/// missing must not pass for the whole series.
Future<List<Novel>> wholeSeries(PixivSource src, int seriesId) =>
    _seriesNovels(src, seriesId, partly: false);

Future<List<Novel>> _seriesNovels(
  PixivSource src,
  int seriesId, {
  bool partly = true,
}) async {
  final all = <Novel>[];
  String? next;
  // The cap guards against a paging loop.
  for (var i = 0; i < 50; i++) {
    final PageOf<Novel> page;
    try {
      page = await src.novelSeries(seriesId, next: next);
    } catch (_) {
      if (all.isEmpty || !partly) rethrow;
      break;
    }
    all.addAll(page.items);
    next = page.next;
    if (next == null || next.isEmpty) break;
  }
  return all;
}

/// The chapters of the book [novel] is read in: the book the user put it
/// in, its whole series, or just the novel.
Future<List<Novel>> bookChaptersOf(Novel novel, PixivSource src) async {
  final book = BookStore.instance.bookOf(novel.id);
  if (book != null) return book.chapters;
  final series = novel.seriesId;
  if (series == null) return [novel];
  final all = await allSeriesNovels(src, series);
  return all.isEmpty ? [novel] : all;
}

/// Loads the text of every chapter of a book, for searching all of it.
/// Three chapters download at a time; texts are kept in a small shared
/// cache so searching the same book again does not download it again.
class BookText extends ChangeNotifier {
  BookText({
    required Future<List<Novel>> Function() chapters,
    required this._fetch,
  }) : _list = chapters;

  /// The book [novel] is read in, from the signed-in source.
  factory BookText.of(Novel novel, {PixivSource? src}) {
    final s = src ?? source;
    return BookText(
      chapters: () => bookChaptersOf(novel, s),
      fetch: (id) async =>
          (await OfflineNovels.instance.text(id) ?? await s.novelText(id)).text,
    );
  }

  final Future<List<Novel>> Function() _list;
  final Future<String> Function(int id) _fetch;

  static const _parallel = 3;
  static const _maxCached = 8 * 1024 * 1024;
  static final _cache = <int, String>{};
  static var _cachedLength = 0;

  /// Keeps a text the reader already has, so it is not downloaded again.
  static void remember(int id, String raw) {
    final had = _cache.remove(id);
    if (had != null) _cachedLength -= had.length;
    _cache[id] = raw;
    _cachedLength += raw.length;
    while (_cachedLength > _maxCached && _cache.length > 1) {
      _cachedLength -= _cache.remove(_cache.keys.first)!.length;
    }
  }

  @visibleForTesting
  static void clearCache() {
    _cache.clear();
    _cachedLength = 0;
  }

  List<Novel>? _novels;
  final _chapters = <int, BookChapter>{};
  final _failed = <int>{};
  bool _loading = false;
  bool _disposed = false;

  /// Why the list of chapters could not be loaded.
  Object? error;

  bool get isLoading => _loading;

  /// The chapters of the book, once known.
  List<Novel>? get novels => _novels;

  int get total => _novels?.length ?? 0;
  int get loadedCount => _chapters.length;
  int get failedCount => _failed.length;
  bool get isComplete => _novels != null && _chapters.length == total;

  /// The chapters loaded so far, in order.
  Iterable<BookChapter> get chapters sync* {
    for (var i = 0; i < total; i++) {
      final c = _chapters[i];
      if (c != null) yield c;
    }
  }

  /// Loads whatever is not loaded yet; again after a failure retries.
  Future<void> load() async {
    if (_loading || _disposed || isComplete) return;
    _loading = true;
    error = null;
    _failed.clear();
    _notify();
    if (_novels == null) {
      try {
        _novels = await _list();
      } catch (e) {
        if (_disposed) return;
        error = e;
        _loading = false;
        _notify();
        return;
      }
      if (_disposed) return;
    }
    final novels = _novels!;
    final pending = [
      for (var i = 0; i < novels.length; i++)
        if (!_chapters.containsKey(i)) i,
    ];
    var next = 0;
    Future<void> worker() async {
      while (next < pending.length && !_disposed) {
        final i = pending[next++];
        try {
          final raw = await _text(novels[i].id);
          final doc = await parseNovelAsync(raw);
          if (_disposed) return;
          _chapters[i] = BookChapter(i, novels[i], doc);
        } catch (_) {
          if (_disposed) return;
          _failed.add(i);
        }
        _notify();
      }
    }

    await Future.wait([for (var i = 0; i < _parallel; i++) worker()]);
    if (_disposed) return;
    _loading = false;
    _notify();
  }

  Future<String> _text(int id) async {
    final cached = _cache.remove(id);
    if (cached != null) {
      // Most recently used goes last.
      _cache[id] = cached;
      return cached;
    }
    final raw = await _fetch(id);
    remember(id, raw);
    return raw;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
