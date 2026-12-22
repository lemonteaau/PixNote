import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

/// Authors, tags and works the user doesn't want to see. Lists leave them
/// out (`workFeed` in feed.dart), except the user's own bookmarks and
/// history. Kept on this device only; Pixiv is not told.
///
/// In memory, written to SharedPreferencesAsync as one JSON object after
/// every change. Nothing is written until [load] has run.
class Blocked extends ChangeNotifier {
  Blocked._({this.persist = true});
  static final instance = Blocked._();

  @visibleForTesting
  factory Blocked.memory() => Blocked._(persist: false);

  static const storageKey = 'blocked.v1';

  final bool persist;

  // Newest last. The names are only for the list in Settings.
  final _authors = <int, String>{};
  final _illusts = <int, String>{};
  final _novels = <int, String>{};

  /// [_fold] of the tag → the tag as it was written.
  final _tags = <String, String>{};

  SharedPreferencesAsync? _prefs;
  Future<void> _writing = Future.value();

  Map<int, String> get authors => Map.unmodifiable(_authors);
  Map<int, String> get illusts => Map.unmodifiable(_illusts);
  Map<int, String> get novels => Map.unmodifiable(_novels);
  List<String> get tags => List.unmodifiable(_tags.values);

  int get count =>
      _authors.length + _illusts.length + _novels.length + _tags.length;

  /// Done when every change so far is written.
  Future<void> flush() => _writing;

  /// Awaited at start-up; again after a backup was restored, when what is
  /// stored replaces what is in memory.
  Future<void> load() async {
    if (!persist) return;
    try {
      final prefs = _prefs ??= SharedPreferencesAsync();
      final raw = await prefs.getString(storageKey);
      _authors.clear();
      _illusts.clear();
      _novels.clear();
      _tags.clear();
      final j = raw == null || raw.isEmpty ? null : jsonDecode(raw);
      if (j is Map) {
        void read(Object? from, Map<int, String> into) {
          if (from is! Map) return;
          from.forEach((k, v) {
            final id = int.tryParse('$k');
            if (id != null) into[id] = '$v';
          });
        }

        read(j['a'], _authors);
        read(j['i'], _illusts);
        read(j['n'], _novels);
        final tags = j['t'];
        if (tags is List) {
          for (final t in tags) {
            _tags[_fold('$t')] = '$t';
          }
        }
      }
    } catch (_) {
      // Unreadable: block nothing rather than fail start-up.
    }
    notifyListeners();
  }

  static String _fold(String tag) => tag.trim().toLowerCase();

  bool hasAuthor(int id) => _authors.containsKey(id);
  bool hasTag(String tag) => _tags.containsKey(_fold(tag));
  bool hasWork(Work w) => _worksOf(w).containsKey(w.id);

  /// Whether lists leave [w] out. On an author's own page [exceptAuthor] is
  /// that author: opening it was a choice.
  bool hides(Work w, {int? exceptAuthor}) {
    if (count == 0) return false;
    if (hasWork(w)) return true;
    final (author, tags) = switch (w) {
      IllustWork(:final illust) => (illust.author.id, illust.tags),
      NovelWork(:final novel) => (novel.author.id, novel.tags),
    };
    if (author != exceptAuthor && _authors.containsKey(author)) return true;
    return _tags.isNotEmpty && tags.any((t) => hasTag(t.name));
  }

  void blockAuthor(Author a) => _change(() => _authors[a.id] = a.name);
  void unblockAuthor(int id) => _change(() => _authors.remove(id));

  void blockTag(String tag) {
    if (_fold(tag).isEmpty) return;
    _change(() => _tags[_fold(tag)] = tag.trim());
  }

  void unblockTag(String tag) => _change(() => _tags.remove(_fold(tag)));

  void blockWork(Work w) => _change(
    () => _worksOf(w)[w.id] = switch (w) {
      IllustWork(:final illust) => illust.title,
      NovelWork(:final novel) => novel.title,
    },
  );
  void unblockWork(Work w) => _change(() => _worksOf(w).remove(w.id));
  void unblockIllust(int id) => _change(() => _illusts.remove(id));
  void unblockNovel(int id) => _change(() => _novels.remove(id));

  Map<int, String> _worksOf(Work w) => w is NovelWork ? _novels : _illusts;

  void _change(void Function() change) {
    change();
    notifyListeners();
    final prefs = _prefs;
    if (!persist || prefs == null) return;
    Map<String, String> ids(Map<int, String> m) => {
      for (final e in m.entries) '${e.key}': e.value,
    };
    final json = jsonEncode({
      'a': ids(_authors),
      'i': ids(_illusts),
      'n': ids(_novels),
      't': _tags.values.toList(),
    });
    final empty = count == 0;
    // One write at a time, in order.
    _writing = _writing
        .then(
          (_) => empty
              ? prefs.remove(storageKey)
              : prefs.setString(storageKey, json),
        )
        .catchError((Object _) {});
  }
}
