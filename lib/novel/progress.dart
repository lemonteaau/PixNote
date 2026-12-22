import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the reader stopped in a novel. Stored by text position (character
/// offset into the raw text), not by pixels, so a different font size still
/// lands on the same paragraph (spec §12).
class ReadingProgress {
  final int offset;
  final double percent;
  final DateTime updated;

  const ReadingProgress(this.offset, this.percent, this.updated);

  Map<String, dynamic> toJson() => {
    'o': offset,
    'p': percent,
    't': updated.millisecondsSinceEpoch,
  };

  factory ReadingProgress.fromJson(Map<String, dynamic> j) => ReadingProgress(
    (j['o'] as num?)?.toInt() ?? 0,
    (j['p'] as num?)?.toDouble() ?? 0,
    DateTime.fromMillisecondsSinceEpoch((j['t'] as num?)?.toInt() ?? 0),
  );
}

/// Reading progress for every novel, kept in memory and written to disk
/// asynchronously in one batch (no sync IO on the UI isolate).
class NovelProgressStore {
  NovelProgressStore._();
  static final instance = NovelProgressStore._();

  static const _key = 'novel.progress.v1';
  final _map = <int, ValueNotifier<ReadingProgress?>>{};
  SharedPreferencesAsync? _prefs;
  Timer? _saveTimer;

  Future<void> load() async {
    _prefs = SharedPreferencesAsync();
    final raw = await _prefs!.getString(_key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      m.forEach((k, v) {
        final id = int.tryParse(k);
        if (id != null) {
          of(id).value = ReadingProgress.fromJson(v as Map<String, dynamic>);
        }
      });
    } catch (_) {}
  }

  /// Drops what is in memory and reads the storage again (after a restore).
  Future<void> reload() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    for (final p in _map.values) {
      p.value = null;
    }
    await load();
  }

  ValueNotifier<ReadingProgress?> of(int novelId) =>
      _map.putIfAbsent(novelId, () => ValueNotifier(null));

  void save(int novelId, int offset, double percent) {
    final p = ReadingProgress(offset, percent.clamp(0, 1), DateTime.now());
    // The reader saves once more from dispose(), which runs while the frame
    // is tearing the tree down; cards listening here can't rebuild then, so
    // hand them the new value once the frame is done.
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => of(novelId).value = p);
    } else {
      of(novelId).value = p;
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), flush);
  }

  /// Writes a pending change now.
  Future<void> flush() async {
    if (_saveTimer == null) return;
    _saveTimer?.cancel();
    _saveTimer = null;
    final m = <String, dynamic>{};
    _map.forEach((k, v) {
      final p = v.value;
      if (p != null) m['$k'] = p.toJson();
    });
    await _prefs?.setString(_key, jsonEncode(m));
  }
}
