import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';
import 'books.dart';
import 'replace.dart';

/// The book whose replacements apply to [novel]: the book the user put it
/// in, its series, or else the novel on its own.
String bookKeyOf(Novel novel, {BookStore? books}) {
  final book = (books ?? BookStore.instance).bookOf(novel.id);
  if (book != null) return 'book:${book.id}';
  final series = novel.seriesId;
  return series != null ? 'series:$series' : 'novel:${novel.id}';
}

/// The word replacements of each book, keyed by [bookKeyOf].
///
/// Kept in memory and written to SharedPreferencesAsync as one JSON object
/// after every change (rules are few and change rarely). Nothing is written
/// until [load] has run, so tests and the memory store never touch storage.
class ReplaceStore extends ChangeNotifier {
  ReplaceStore._({this.persist = true});
  static final instance = ReplaceStore._();

  /// A store that never touches storage.
  @visibleForTesting
  factory ReplaceStore.memory() => ReplaceStore._(persist: false);

  static const _key = 'novel.replace.v1';

  final bool persist;
  final _rules = <String, List<ReplaceRule>>{};
  final _replacers = <String, TextReplacer>{};
  var _nextId = 1;

  SharedPreferencesAsync? _prefs;
  Future<void> _writing = Future.value();

  /// Awaited at start-up.
  Future<void> load() async {
    if (!persist) return;
    final prefs = _prefs = SharedPreferencesAsync();
    try {
      final raw = await prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final m = jsonDecode(raw);
      if (m is! Map) return;
      final saved = <String, List<ReplaceRule>>{};
      m.forEach((book, list) {
        if (book is! String || list is! List) return;
        final loaded = [for (final e in list) ?ReplaceRule.fromJson(e)];
        if (loaded.isNotEmpty) saved[book] = loaded;
      });
      if (saved.isEmpty) return;
      final added = Map.of(_rules);
      _rules.clear();
      for (final e in saved.entries) {
        _rules[e.key] = List.unmodifiable(e.value);
        for (final r in e.value) {
          if (r.id >= _nextId) _nextId = r.id + 1;
        }
      }
      // Rules added before loading finished go after the saved ones, with
      // ids that cannot clash.
      added.forEach((book, list) {
        final taken = {for (final r in rules(book)) r.from};
        _rules[book] = List.unmodifiable([
          ...rules(book),
          for (final r in list)
            if (taken.add(r.from)) r.copyWithId(_nextId++),
        ]);
      });
      _replacers.clear();
      notifyListeners();
    } catch (_) {
      // Unreadable: start empty rather than fail start-up.
    }
  }

  /// Done when every change so far is written.
  Future<void> flush() => _writing;

  /// Drops what is in memory and reads the storage again (after a restore).
  Future<void> reload() async {
    _rules.clear();
    _replacers.clear();
    await load();
    notifyListeners();
  }

  /// The replacements of [book], oldest first.
  List<ReplaceRule> rules(String book) => _rules[book] ?? const [];

  /// Applies the enabled replacements of [book]. The same object comes back
  /// until the replacements of [book] change, so callers can compare.
  TextReplacer replacer(String book) =>
      _replacers.putIfAbsent(book, () => TextReplacer(rules(book)));

  ReplaceRule add(String book, String from, String to) {
    final rule = ReplaceRule(id: _nextId++, from: from, to: to);
    _set(book, [...rules(book), rule]);
    return rule;
  }

  /// Adds copies of [incoming] to [book], leaving out words [book] already
  /// replaces (the rule already there wins).
  void addAll(String book, Iterable<ReplaceRule> incoming) {
    final current = rules(book);
    final taken = {for (final r in current) r.from};
    final added = [
      for (final r in incoming)
        if (taken.add(r.from)) r.copyWithId(_nextId++),
    ];
    if (added.isNotEmpty) _set(book, [...current, ...added]);
  }

  void update(String book, ReplaceRule rule) {
    _set(book, [for (final r in rules(book)) r.id == rule.id ? rule : r]);
  }

  void remove(String book, ReplaceRule rule) {
    _set(book, [
      for (final r in rules(book))
        if (r.id != rule.id) r,
    ]);
  }

  /// Deletes every replacement of [book].
  void removeBook(String book) {
    if (rules(book).isEmpty) return;
    _set(book, const []);
  }

  void _set(String book, List<ReplaceRule> list) {
    if (list.isEmpty) {
      _rules.remove(book);
    } else {
      _rules[book] = List.unmodifiable(list);
    }
    _replacers.remove(book);
    notifyListeners();
    _save();
  }

  void _save() {
    final prefs = _prefs;
    if (!persist || prefs == null) return;
    final json = jsonEncode({
      for (final e in _rules.entries)
        e.key: [for (final r in e.value) r.toJson()],
    });
    final empty = _rules.isEmpty;
    // One write at a time, in order.
    _writing = _writing
        .then((_) => empty ? prefs.remove(_key) : prefs.setString(_key, json))
        .catchError((Object _) {});
  }
}
