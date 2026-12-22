import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where recent searches are kept.
abstract class HistoryStore {
  Future<List<String>> read();
  Future<void> write(List<String> words);
}

/// On the device, under `search.history`.
class PrefsHistoryStore implements HistoryStore {
  static const key = 'search.history';
  SharedPreferencesAsync? _prefs;

  // Created on first use: there is no platform instance in widget tests.
  SharedPreferencesAsync get _p => _prefs ??= SharedPreferencesAsync();

  @override
  Future<List<String>> read() async {
    try {
      return await _p.getStringList(key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> write(List<String> words) async {
    try {
      await _p.setStringList(key, words);
    } catch (_) {
      // Losing history is not worth an error message.
    }
  }
}

/// For tests.
class MemoryHistoryStore implements HistoryStore {
  MemoryHistoryStore([List<String> words = const []]) : words = [...words];
  List<String> words;

  @override
  Future<List<String>> read() async => [...words];

  @override
  Future<void> write(List<String> words) async => this.words = [...words];
}

/// Recent searches, newest first, at most [max].
class SearchHistory {
  SearchHistory({HistoryStore? store}) : _store = store ?? PrefsHistoryStore();

  /// Replaced in tests.
  static SearchHistory instance = SearchHistory();

  static const max = 20;

  final HistoryStore _store;
  final words = ValueNotifier<List<String>>(const []);
  Future<void>? _loading;

  /// Reads the saved list once; later calls wait for the same read.
  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    final saved = await _store.read();
    // Anything added before the read finished stays in front.
    final merged = [...words.value];
    for (final w in saved) {
      if (!merged.contains(w)) merged.add(w);
    }
    words.value = merged.take(max).toList();
  }

  /// Drops what is in memory and reads the storage again (after a restore).
  Future<void> reload() {
    words.value = const [];
    return _loading = _read();
  }

  Future<void> add(String word) async {
    final w = word.trim();
    if (w.isEmpty) return;
    words.value = [w, ...words.value.where((e) => e != w)].take(max).toList();
    await _save();
  }

  Future<void> remove(String word) async {
    await load();
    words.value = words.value.where((e) => e != word).toList();
    await _save();
  }

  Future<void> clear() async {
    await load();
    words.value = const [];
    await _save();
  }

  Future<void> _save() async {
    await load();
    await _store.write(words.value);
  }
}
