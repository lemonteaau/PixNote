import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import '../widgets/format.dart';

/// Recently opened works, newest first, at most [maxItems]. Detail pages
/// call [addIllust] / [addNovel] when they open.
///
/// Persisted with SharedPreferencesAsync as one JSON array. Each item keeps
/// only what a card needs (see [encodeWork]); works rebuilt from it are
/// marked incomplete so the detail page loads the rest. Writes are debounced
/// and flushed at once when the app goes to the background; every item's
/// JSON is cached, so a write only joins strings.
class History {
  History._({this.persist = true});
  static final instance = History._();

  /// An in-memory history that never touches storage.
  @visibleForTesting
  factory History.memory() => History._(persist: false);

  static const maxItems = 500;
  static const _key = 'history.v1';
  static const _saveDelay = Duration(seconds: 2);

  /// Parse in a background isolate above this size (about 100 items).
  static const _isolateThreshold = 48 * 1024;

  final bool persist;
  final items = ValueNotifier<List<Work>>(const []);

  SharedPreferencesAsync? _prefs;
  Timer? _timer;
  bool _dirty = false;
  _FlushOnPause? _observer;

  /// Encoded JSON per item, keyed by [_keyOf].
  final _encoded = <String, String>{};

  /// Awaited at start-up.
  Future<void> load() async {
    if (!persist) return;
    try {
      final raw = await (_prefs ??= SharedPreferencesAsync()).getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = raw.length > _isolateThreshold
            ? await Isolate.run(() => decodeHistory(raw))
            : decodeHistory(raw);
        final loaded = <Work>[];
        for (final (w, json) in decoded) {
          _encoded[_keyOf(w)] = json;
          loaded.add(w);
        }
        // Anything opened while loading stays on top.
        final seen = {for (final w in items.value) _keyOf(w)};
        final merged = [
          ...items.value,
          for (final w in loaded)
            if (!seen.contains(_keyOf(w))) w
        ];
        items.value = merged.length > maxItems
            ? merged.sublist(0, maxItems)
            : merged;
      }
    } catch (_) {
      // Unreadable or no storage: start empty rather than fail start-up.
    }
    if (_observer == null) {
      try {
        _observer = _FlushOnPause(flush);
        WidgetsBinding.instance.addObserver(_observer!);
      } catch (_) {}
    }
  }

  /// Drops what is in memory and reads the storage again (after a restore).
  Future<void> reload() async {
    _timer?.cancel();
    _timer = null;
    _dirty = false;
    _encoded.clear();
    items.value = const [];
    await load();
  }

  void addIllust(Illust illust) => _addSafely(IllustWork(illust));
  void addNovel(Novel novel) => _addSafely(NovelWork(novel));

  /// Pages add themselves from initState, i.e. during a build; listeners
  /// (the 我的 tab's feed) must not be notified then, so wait for the frame.
  void _addSafely(Work w) {
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => _add(w));
    } else {
      _add(w);
    }
  }

  void _add(Work w) {
    final key = _keyOf(w);
    final list = [w, ...items.value.where((e) => _keyOf(e) != key)];
    if (persist) _encoded[key] = jsonEncode(encodeWork(w));
    items.value = list.length > maxItems ? list.sublist(0, maxItems) : list;
    _scheduleSave();
  }

  void clear() {
    items.value = const [];
    _encoded.clear();
    _scheduleSave(now: true);
  }

  void _scheduleSave({bool now = false}) {
    if (!persist) return;
    _dirty = true;
    _timer?.cancel();
    _timer = now ? null : Timer(_saveDelay, flush);
    if (now) unawaited(flush());
  }

  /// Writes pending changes now.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (!persist || !_dirty) return;
    _dirty = false;
    final list = items.value;
    final keep = <String, String>{};
    for (final w in list) {
      final key = _keyOf(w);
      keep[key] = _encoded[key] ?? jsonEncode(encodeWork(w));
    }
    _encoded
      ..clear()
      ..addAll(keep);
    try {
      final prefs = _prefs ??= SharedPreferencesAsync();
      if (list.isEmpty) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, '[${keep.values.join(',')}]');
      }
    } catch (_) {}
  }

  static String _keyOf(Work w) => switch (w) {
        IllustWork(:final illust) => 'i${illust.id}',
        NovelWork(:final novel) => 'n${novel.id}',
      };
}

class _FlushOnPause extends WidgetsBindingObserver {
  _FlushOnPause(this.flush);
  final Future<void> Function() flush;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(flush());
    }
  }
}

// ---------------------------------------------------------------------------
// Storage form. Short keys: 500 items are read at every start.

/// Novel captions are kept as plain text, cut to this many characters:
/// enough for a text card (§12).
const _captionChars = 160;

Map<String, dynamic> encodeWork(Work w) => switch (w) {
      IllustWork(:final illust) => _encodeIllust(illust),
      NovelWork(:final novel) => _encodeNovel(novel),
    };

/// Null for an entry this version cannot read.
Work? decodeWork(Map<String, dynamic> j) {
  try {
    return switch (j['k']) {
      'i' => IllustWork(_decodeIllust(j)),
      'n' => NovelWork(_decodeNovel(j)),
      _ => null,
    };
  } catch (_) {
    return null;
  }
}

/// Parses the stored array; each work comes with its own JSON so it does not
/// need encoding again. Runs in a background isolate for large lists.
List<(Work, String)> decodeHistory(String raw) {
  final out = <(Work, String)>[];
  final list = jsonDecode(raw);
  if (list is! List) return out;
  for (final e in list) {
    if (e is! Map<String, dynamic>) continue;
    final w = decodeWork(e);
    if (w != null) out.add((w, jsonEncode(e)));
  }
  return out;
}

Map<String, dynamic> _encodeAuthor(Author a) => {
      'id': a.id,
      'n': a.name,
      if (a.account.isNotEmpty) 'ac': a.account,
      if (a.avatar.isNotEmpty) 'av': a.avatar,
    };

Author _decodeAuthor(Object? v) {
  final j = v is Map ? v : const {};
  return Author(
    id: parseInt(j['id']),
    name: j['n'] as String? ?? '',
    account: j['ac'] as String? ?? '',
    avatar: j['av'] as String? ?? '',
  );
}

List<List<String>> _encodeTags(List<Tag> tags) => [
      for (final t in tags)
        [t.name, if (t.translatedName != null) t.translatedName!]
    ];

List<Tag> _decodeTags(Object? v) => [
      if (v is List)
        for (final t in v)
          if (t is List && t.isNotEmpty)
            Tag(t[0] as String, t.length > 1 ? t[1] as String? : null)
    ];

Map<String, dynamic> _encodeIllust(Illust i) {
  final p = i.pages.isEmpty ? null : i.pages.first;
  return {
    'k': 'i',
    'id': i.id,
    't': i.title,
    if (i.type != WorkType.illust) 'ty': i.type.name,
    'w': i.width,
    'h': i.height,
    if (i.pageCount != 1) 'pc': i.pageCount,
    'th': p?.thumb ?? '',
    if (p != null && p.regular.isNotEmpty) 'rg': p.regular,
    if (p != null && p.original.isNotEmpty) 'or': p.original,
    'a': _encodeAuthor(i.author),
    'd': i.createDate.toIso8601String(),
    if (i.totalBookmarks != null) 'bm': i.totalBookmarks,
    if (i.totalView != null) 'tv': i.totalView,
    if (i.isBookmarked) 'b': 1,
    if (i.isAi) 'ai': 1,
    if (i.xRestrict != 0) 'x': i.xRestrict,
    if (i.seriesId != null) 'si': i.seriesId,
    if (i.seriesTitle != null) 'st': i.seriesTitle,
    if (i.tags.isNotEmpty) 'tg': _encodeTags(i.tags),
  };
}

Illust _decodeIllust(Map<String, dynamic> j) {
  final w = parseInt(j['w']);
  final h = parseInt(j['h']);
  final thumb = j['th'] as String? ?? '';
  return Illust(
    id: parseInt(j['id']),
    title: j['t'] as String? ?? '',
    type: WorkType.values.firstWhere((t) => t.name == j['ty'],
        orElse: () => WorkType.illust),
    pages: [
      ImageUrls(
        thumb: thumb,
        regular: j['rg'] as String? ?? thumb,
        original: j['or'] as String? ?? '',
        width: w,
        height: h,
      ),
    ],
    author: _decodeAuthor(j['a']),
    createDate: DateTime.tryParse(j['d'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    pageCount: parseInt(j['pc'], 1),
    width: w,
    height: h,
    totalBookmarks: j['bm'] as int?,
    totalView: j['tv'] as int?,
    isBookmarked: j['b'] == 1,
    isAi: j['ai'] == 1,
    xRestrict: parseInt(j['x']),
    seriesId: j['si'] as int?,
    seriesTitle: j['st'] as String?,
    tags: _decodeTags(j['tg']),
    // Only the first page and no caption: the detail page loads the rest.
    isComplete: false,
  );
}

Map<String, dynamic> _encodeNovel(Novel n) {
  var caption = plainText(n.caption);
  if (caption.length > _captionChars) {
    caption = caption.substring(0, _captionChars);
  }
  return {
    'k': 'n',
    'id': n.id,
    't': n.title,
    if (caption.isNotEmpty) 'c': caption,
    if (n.cover.isNotEmpty) 'cv': n.cover,
    'd': n.createDate.toIso8601String(),
    if (n.pageCount != 1) 'pc': n.pageCount,
    'tl': n.textLength,
    'a': _encodeAuthor(n.author),
    if (n.seriesId != null) 'si': n.seriesId,
    if (n.seriesTitle != null) 'st': n.seriesTitle,
    if (n.totalBookmarks != null) 'bm': n.totalBookmarks,
    if (n.totalView != null) 'tv': n.totalView,
    if (n.isBookmarked) 'b': 1,
    if (n.isAi) 'ai': 1,
    if (n.isOriginal) 'o': 1,
    if (n.xRestrict != 0) 'x': n.xRestrict,
    if (n.readingTime != null) 'rt': n.readingTime,
    if (n.tags.isNotEmpty) 'tg': _encodeTags(n.tags),
  };
}

Novel _decodeNovel(Map<String, dynamic> j) => Novel(
      id: parseInt(j['id']),
      title: j['t'] as String? ?? '',
      caption: j['c'] as String? ?? '',
      cover: j['cv'] as String? ?? '',
      createDate: DateTime.tryParse(j['d'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pageCount: parseInt(j['pc'], 1),
      textLength: parseInt(j['tl']),
      author: _decodeAuthor(j['a']),
      seriesId: j['si'] as int?,
      seriesTitle: j['st'] as String?,
      totalBookmarks: j['bm'] as int?,
      totalView: j['tv'] as int?,
      isBookmarked: j['b'] == 1,
      isAi: j['ai'] == 1,
      isOriginal: j['o'] == 1,
      xRestrict: parseInt(j['x']),
      readingTime: j['rt'] as int?,
      tags: _decodeTags(j['tg']),
    );
