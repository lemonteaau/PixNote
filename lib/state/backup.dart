import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../novel/books.dart';
import '../novel/progress.dart';
import '../novel/reader_settings.dart';
import '../novel/replace_store.dart';
import '../search/search_history.dart';
import 'blocked.dart';
import 'history.dart';
import 'settings.dart';

/// The file isn't a PixNote backup, or a newer PixNote made it.
class BadBackup implements Exception {
  const BadBackup({this.tooNew = false});
  final bool tooNew;
}

/// What the user made on this device, as one JSON file: settings, books,
/// replacements, reading progress, blocked things, browsing and search
/// history.
///
/// Only the keys listed here go in or out. The sign-in lives in the secure
/// storage and is never part of it.
abstract final class Backup {
  static const _app = 'pixnote';
  static const _format = 1;

  static const _prefixes = ['settings.', 'novel.reader.'];
  static const _keys = {
    'novel.books.v1',
    'novel.replace.v1',
    'novel.progress.v1',
    'history.v1',
    Blocked.storageKey,
    PrefsHistoryStore.key,
  };

  static bool _covers(String key) =>
      _keys.contains(key) || _prefixes.any(key.startsWith);

  static bool _storable(Object? v) =>
      v is bool ||
      v is num ||
      v is String ||
      (v is List && v.every((e) => e is String));

  /// `pixnote-backup-20261222.json`.
  static String fileName(DateTime now) {
    String two(int n) => '$n'.padLeft(2, '0');
    return 'pixnote-backup-${now.year}${two(now.month)}${two(now.day)}.json';
  }

  static Future<Uint8List> export() async {
    await _settle();
    final json = jsonEncode({
      'app': _app,
      'format': _format,
      'created': DateTime.now().toUtc().toIso8601String(),
      'data': await _current(SharedPreferencesAsync()),
    });
    return utf8.encode(json);
  }

  /// The entries of a backup file, checked, without changing anything yet.
  static Map<String, Object> read(List<int> bytes) {
    final Object? j;
    try {
      j = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const BadBackup();
    }
    if (j is! Map || j['app'] != _app) throw const BadBackup();
    final format = j['format'], data = j['data'];
    if (format is! int || data is! Map) throw const BadBackup();
    if (format > _format) throw const BadBackup(tooNew: true);
    return {
      for (final MapEntry(:key, :value) in data.entries)
        if (key is String && _covers(key) && _storable(value))
          key: value is List ? value.cast<String>() : value as Object,
    };
  }

  /// Puts [data] in place of what is here now, and shows it at once. When
  /// writing fails, what was there before comes back.
  static Future<void> restore(Map<String, Object> data) async {
    await _settle();
    final prefs = SharedPreferencesAsync();
    final before = await _current(prefs);
    try {
      await _replace(prefs, data);
    } catch (_) {
      await _replace(prefs, before);
      rethrow;
    } finally {
      await _reload();
    }
  }

  static Future<Map<String, Object>> _current(
    SharedPreferencesAsync prefs,
  ) async {
    final all = await prefs.getAll();
    return {
      for (final MapEntry(:key, :value) in all.entries)
        if (_covers(key) && value != null) key: value,
    };
  }

  static Future<void> _replace(
    SharedPreferencesAsync prefs,
    Map<String, Object> data,
  ) async {
    for (final key in await prefs.getKeys()) {
      if (_covers(key) && !data.containsKey(key)) await prefs.remove(key);
    }
    for (final MapEntry(:key, :value) in data.entries) {
      await switch (value) {
        final bool v => prefs.setBool(key, v),
        final int v => prefs.setInt(key, v),
        final double v => prefs.setDouble(key, v),
        final String v => prefs.setString(key, v),
        final List v => prefs.setStringList(key, v.cast<String>()),
        _ => Future<void>.value(),
      };
    }
  }

  /// Waits for writes under way: one landing after a restore would undo it.
  static Future<void> _settle() => Future.wait([
    History.instance.flush(),
    NovelProgressStore.instance.flush(),
    BookStore.instance.flush(),
    ReplaceStore.instance.flush(),
    Blocked.instance.flush(),
  ]);

  static Future<void> _reload() => Future.wait([
    Settings.instance.load(),
    ReaderSettings.instance.reload(),
    History.instance.reload(),
    NovelProgressStore.instance.reload(),
    BookStore.instance.reload(),
    ReplaceStore.instance.reload(),
    Blocked.instance.load(),
    SearchHistory.instance.reload(),
  ]);
}
