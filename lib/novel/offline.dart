import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../image/pixiv_image.dart';
import '../state/history.dart' show decodeWork, encodeWork;
import '../state/session.dart';

/// A series, a book the user made or one novel, kept on the device.
class OfflineShelf {
  const OfflineShelf({
    required this.key,
    required this.title,
    required this.novels,
  });

  /// `s<series id>`, `b<book id>` or `n<novel id>`.
  final String key;
  final String title;

  /// In reading order.
  final List<Novel> novels;

  static String seriesKey(int id) => 's$id';
  static String bookKey(int id) => 'b$id';
  static String novelKey(int id) => 'n$id';

  bool get isSeries => key.startsWith('s');
  bool get isBook => key.startsWith('b');
  int get id => int.tryParse(key.substring(1)) ?? 0;
}

/// A download under way.
class OfflineJob {
  OfflineJob(this.key, this.title);
  final String key;
  final String title;
  int done = 0;

  /// 0 until the list of chapters is known.
  int total = 0;
  bool _cancelled = false;
}

/// Novels saved for reading without a network: the text, its illustrations
/// and the cover, under `offline/` in the app's support folder, where the
/// image cache's limit doesn't reach.
///
/// The reader takes a saved text first and checks for a newer one behind it
/// ([refresh]). Downloads run one shelf after another, a chapter at a time:
/// Pixiv turns away clients that ask too fast.
class OfflineNovels extends ChangeNotifier {
  OfflineNovels._();
  static final instance = OfflineNovels._();

  @visibleForTesting
  OfflineNovels.at(
    Directory this._dir, {
    this.retryAfter = const [],
    this.pause = Duration.zero,
    this.fetchImage,
  });

  /// Waits between tries at a chapter that fails.
  List<Duration> retryAfter = const [
    Duration(seconds: 2),
    Duration(seconds: 10),
    Duration(seconds: 30),
  ];
  Duration pause = const Duration(milliseconds: 300);

  /// For tests; [ImageFetcher.fetch] otherwise.
  Future<Uint8List> Function(String url)? fetchImage;

  /// Chapters in a row that may fail before a download gives up.
  static const _maxFailures = 3;

  Directory? _dir;
  final _shelves = <String, OfflineShelf>{};
  final _saved = <int>{};
  final _jobs = <String, OfflineJob>{};
  Future<void> _queue = Future.value();
  Future<void> _writing = Future.value();

  /// Newest last.
  List<OfflineShelf> get shelves => List.unmodifiable(_shelves.values);
  OfflineShelf? shelf(String key) => _shelves[key];
  OfflineJob? job(String key) => _jobs[key];
  Iterable<OfflineJob> get jobs => _jobs.values;

  bool has(int novelId) => _saved.contains(novelId);

  /// How many chapters of [shelf] are here.
  int savedIn(OfflineShelf shelf) =>
      shelf.novels.where((n) => _saved.contains(n.id)).length;

  File _file(String name) => File('${_dir!.path}/$name');
  File _textFile(int id) => _file('text/$id.json');
  File _imageFile(String url) => _file('images/${md5.convert(url.codeUnits)}');

  /// Reads the index. Awaited at start-up.
  Future<void> load() async {
    final dir = _dir ??= Directory(
      '${(await getApplicationSupportDirectory()).path}/offline',
    );
    ImageFetcher.instance.kept = _keptImage;
    final index = File('${dir.path}/index.json');
    if (!await index.exists()) return;
    try {
      final j = jsonDecode(await index.readAsString()) as Map;
      _saved.addAll([for (final id in j['saved'] as List) id as int]);
      for (final s in j['shelves'] as List) {
        final novels = [
          for (final n in (s as Map)['c'] as List)
            if (decodeWork(n as Map<String, dynamic>) case NovelWork(
              :final novel,
            ))
              novel,
        ];
        final key = s['k'] as String;
        _shelves[key] = OfflineShelf(
          key: key,
          title: s['t'] as String? ?? '',
          novels: novels,
        );
      }
      notifyListeners();
    } catch (e) {
      debugPrint('offline index: $e');
    }
  }

  Future<void> _writeIndex() {
    final json = jsonEncode({
      'saved': _saved.toList(),
      'shelves': [
        for (final s in _shelves.values)
          {
            'k': s.key,
            't': s.title,
            'c': [for (final n in s.novels) encodeWork(NovelWork(n))],
          },
      ],
    });
    return _writing = _writing
        .then((_) => _write(_file('index.json'), utf8.encode(json)))
        .catchError((Object e) => debugPrint('offline index: $e'));
  }

  /// Under another name first: a crash never leaves half a file.
  static Future<void> _write(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes);
    await part.rename(file.path);
  }

  Future<Uint8List?> _keptImage(String url) async {
    if (_saved.isEmpty) return null;
    try {
      return await _imageFile(url).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  // ------------------------------------------------------------- reading

  /// The saved text of [novelId], or null.
  Future<NovelText?> text(int novelId) async {
    if (!has(novelId)) return null;
    try {
      final raw = await _textFile(novelId).readAsString();
      final t = _decode(novelId, jsonDecode(raw) as Map);
      return _withNeighbours(t);
    } catch (_) {
      // Gone or damaged: read it online.
      return null;
    }
  }

  /// The last chapter saved didn't know a next one yet; once that is saved
  /// too, the shelf does.
  NovelText _withNeighbours(NovelText t) {
    if (t.nextId != null && t.prevId != null) return t;
    for (final s in _shelves.values) {
      if (!s.isSeries) continue;
      final i = s.novels.indexWhere((n) => n.id == t.novelId);
      if (i < 0) continue;
      final next = i + 1 < s.novels.length ? s.novels[i + 1] : null;
      return NovelText(
        novelId: t.novelId,
        text: t.text,
        images: t.images,
        illusts: t.illusts,
        prevId: t.prevId ?? (i > 0 ? s.novels[i - 1].id : null),
        nextId: t.nextId ?? next?.id,
        nextTitle: t.nextId != null ? t.nextTitle : next?.title,
      );
    }
    return t;
  }

  /// What the shelves know about novel [id].
  Novel? novel(int id) {
    for (final s in _shelves.values) {
      for (final n in s.novels) {
        if (n.id == id) return n;
      }
    }
    return null;
  }

  /// Loads [saved] again from Pixiv and keeps it if the author changed it;
  /// null when that isn't possible now.
  Future<NovelText?> refresh(NovelText saved, {PixivSource? src}) async {
    try {
      final now = await (src ?? source).novelText(saved.novelId);
      if (now.text.isEmpty) return null;
      if (now.text != saved.text || now.nextId != saved.nextId) {
        await _keep(now);
      }
      return now;
    } catch (_) {
      return null;
    }
  }

  // -------------------------------------------------------------- saving

  /// Saves the chapters of a shelf that aren't here yet; [chapters] is asked
  /// for the current list, so this also picks up new ones. Returns how many
  /// could not be saved, or null when it was cancelled.
  Future<int?> save({
    required String key,
    required String title,
    required Future<List<Novel>> Function() chapters,
    PixivSource? src,
  }) {
    if (_jobs.containsKey(key)) return Future.value();
    final job = _jobs[key] = OfflineJob(key, title);
    notifyListeners();
    final done = Completer<int?>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _run(job, chapters, src ?? source));
      } catch (e, s) {
        done.completeError(e, s);
      } finally {
        _jobs.remove(key);
        notifyListeners();
      }
    });
    return done.future;
  }

  void cancel(String key) {
    _jobs[key]?._cancelled = true;
    if (_jobs[key]?.total == 0) notifyListeners();
  }

  Future<int?> _run(
    OfflineJob job,
    Future<List<Novel>> Function() chapters,
    PixivSource src,
  ) async {
    if (job._cancelled) return null;
    final list = await chapters();
    if (list.isEmpty) throw StateError('no chapters');
    if (job._cancelled) return null;
    final before = {
      for (final n in _shelves[job.key]?.novels ?? const <Novel>[])
        n.id: n.cover,
    };
    // On the shelf from the start: what has arrived can be read meanwhile.
    _shelves[job.key] = OfflineShelf(
      key: job.key,
      title: job.title,
      novels: List.unmodifiable(list),
    );
    job
      ..total = list.length
      ..done = list.where((n) => has(n.id)).length;
    notifyListeners();
    await _writeIndex();

    var failed = 0, inARow = 0;
    for (final n in list) {
      if (job._cancelled) return null;
      if (has(n.id)) {
        await _keepCover(n.cover, before[n.id] ?? '');
        continue;
      }
      if (await _saveChapter(job, n, src)) {
        inARow = 0;
        job.done++;
        notifyListeners();
        await _writeIndex();
        if (pause > Duration.zero) await Future<void>.delayed(pause);
      } else {
        if (job._cancelled) return null;
        failed++;
        if (++inARow >= _maxFailures) {
          return list.where((n) => !has(n.id)).length;
        }
      }
    }
    return failed;
  }

  Future<bool> _saveChapter(OfflineJob job, Novel n, PixivSource src) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final text = await src.novelText(n.id);
        await _keep(text, cover: n.cover);
        _saved.add(n.id);
        return true;
      } on NeedLogin {
        rethrow;
      } catch (e) {
        debugPrint('offline ${n.id}: $e');
        if (attempt >= retryAfter.length || job._cancelled) return false;
        await Future<void>.delayed(retryAfter[attempt]);
        if (job._cancelled) return false;
      }
    }
  }

  /// Writes the pictures first, so a saved text always has them. One that
  /// can't be loaded is left out: it may be gone from Pixiv for good.
  Future<void> _keep(NovelText t, {String cover = ''}) async {
    for (final url in {
      if (cover.isNotEmpty) cover,
      ...t.images.values,
      ...t.illusts.values,
    }) {
      await _keepImage(url);
    }
    await _write(_textFile(t.novelId), utf8.encode(jsonEncode(_encode(t))));
  }

  Future<bool> _keepImage(String url) async {
    final file = _imageFile(url);
    if (await file.exists()) return true;
    try {
      final bytes = await (fetchImage ?? ImageFetcher.instance.fetch)(url);
      await _write(file, bytes);
      return true;
    } catch (e) {
      debugPrint('offline image: $e');
      return false;
    }
  }

  /// A saved chapter whose cover has changed since: the new one comes in
  /// for the old.
  Future<void> _keepCover(String cover, String old) async {
    if (cover.isEmpty || !await _keepImage(cover)) return;
    if (old.isEmpty || old == cover) return;
    for (final s in _shelves.values) {
      if (s.novels.any((n) => n.cover == old)) return;
    }
    final file = _imageFile(old);
    if (await file.exists()) await file.delete();
  }

  static Map<String, dynamic> _encode(NovelText t) => {
    't': t.text,
    if (t.images.isNotEmpty) 'im': t.images,
    if (t.illusts.isNotEmpty) 'il': t.illusts,
    if (t.prevId != null) 'p': t.prevId,
    if (t.nextId != null) 'n': t.nextId,
    if (t.nextTitle != null) 'nt': t.nextTitle,
  };

  static NovelText _decode(int id, Map j) {
    Map<String, String> urls(Object? v) => {
      if (v is Map)
        for (final e in v.entries) '${e.key}': '${e.value}',
    };
    return NovelText(
      novelId: id,
      text: j['t'] as String,
      images: urls(j['im']),
      illusts: urls(j['il']),
      prevId: j['p'] as int?,
      nextId: j['n'] as int?,
      nextTitle: j['nt'] as String?,
    );
  }

  // ------------------------------------------------------------ removing

  /// Takes a shelf off the device, with every chapter no other shelf has.
  Future<void> remove(String key) async {
    cancel(key);
    final shelf = _shelves.remove(key);
    if (shelf == null) return;
    final others = {
      for (final s in _shelves.values)
        for (final n in s.novels) n.id,
    };
    final gone = [
      for (final n in shelf.novels)
        if (!others.contains(n.id) && _saved.remove(n.id)) n,
    ];
    notifyListeners();
    await _writeIndex();
    for (final n in gone) {
      final file = _textFile(n.id);
      try {
        final t = _decode(n.id, jsonDecode(await file.readAsString()) as Map);
        for (final url in {n.cover, ...t.images.values, ...t.illusts.values}) {
          final image = _imageFile(url);
          if (await image.exists()) await image.delete();
        }
      } catch (_) {
        // Its pictures can't be told apart any more.
      }
      try {
        await file.delete();
      } on FileSystemException {
        // Already gone.
      }
    }
  }

  /// Bytes on disk, counted in a background isolate.
  Future<int> size() async {
    final path = _dir?.path;
    if (path == null) return 0;
    return Isolate.run(() {
      final dir = Directory(path);
      if (!dir.existsSync()) return 0;
      var total = 0;
      for (final e in dir.listSync(recursive: true, followLinks: false)) {
        if (e is File) total += e.statSync().size;
      }
      return total;
    });
  }
}
