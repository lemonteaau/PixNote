import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App preferences. main.dart listens to [themeMode] and [accent].
///
/// Stored with SharedPreferencesAsync under `settings.*` keys. Assigning a
/// notifier's value is enough: the change is written in the background.
class Settings {
  Settings._() {
    themeMode.addListener(_saveThemeMode);
    accent.addListener(_saveAccent);
    directConnect.addListener(_saveDirectConnect);
    hideAi.addListener(_saveHideAi);
  }
  static final instance = Settings._();

  static const _prefix = 'settings.';

  final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

  /// PixNote's accent (2026-12-06): an orange, not Xiaohongshu's or
  /// TikTok's red.
  static const defaultAccent = Color(0xFFFF8E00);

  /// The accent picked in Settings → 外观 → 主题色; `Palette.accent` reads it.
  final accent = ValueNotifier<Color>(defaultAccent);

  /// Settings → 网络 → 直连（实验性）; read per request by `Direct`.
  final directConnect = ValueNotifier<bool>(false);

  /// Settings → 浏览 → 隐藏 AI 生成的作品; off by default. Lists filter on
  /// it (`hidesWork` in feed.dart) and searches send it to Pixiv.
  final hideAi = ValueNotifier<bool>(false);

  SharedPreferencesAsync? _prefs;
  bool _loading = false;

  /// Awaited at start-up, before the first frame.
  Future<void> load() async {
    _loading = true;
    try {
      final prefs = _prefs ??= SharedPreferencesAsync();
      themeMode.value = parseThemeMode(
        await prefs.getString('${_prefix}themeMode'),
      );
      accent.value =
          parseHex(await prefs.getString('${_prefix}accent')) ?? defaultAccent;
      directConnect.value =
          await prefs.getBool('${_prefix}directConnect') ?? false;
      hideAi.value = await prefs.getBool('${_prefix}hideAi') ?? false;
    } catch (_) {
      // No storage (tests, a broken plugin): keep the defaults.
    } finally {
      _loading = false;
    }
  }

  void _saveThemeMode() {
    if (_loading) return;
    unawaited(_write('themeMode', themeMode.value.name));
  }

  void _saveAccent() {
    if (_loading) return;
    unawaited(_write('accent', hexOf(accent.value)));
  }

  void _saveDirectConnect() {
    if (_loading) return;
    final on = directConnect.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}directConnect',
          on,
        );
      } catch (_) {}
    }());
  }

  void _saveHideAi() {
    if (_loading) return;
    final on = hideAi.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}hideAi',
          on,
        );
      } catch (_) {}
    }());
  }

  Future<void> _write(String key, String value) async {
    try {
      await (_prefs ??= SharedPreferencesAsync()).setString(
        '$_prefix$key',
        value,
      );
    } catch (_) {}
  }

  @visibleForTesting
  static ThemeMode parseThemeMode(String? v) => ThemeMode.values.firstWhere(
    (m) => m.name == v,
    orElse: () => ThemeMode.system,
  );

  /// `FF8E00`, `#ff8e00`, `F80` (CSS shorthand) or `0xFFFF8E00` → an opaque
  /// colour; anything else → null.
  static Color? parseHex(String? v) {
    if (v == null) return null;
    var h = v.trim();
    if (h.startsWith('#')) h = h.substring(1);
    if (h.startsWith('0x') || h.startsWith('0X')) h = h.substring(2);
    if (h.length == 8) h = h.substring(2); // ARGB: the alpha is dropped.
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return null;
    return Color(0xFF000000 | int.parse(h, radix: 16));
  }

  /// `FF8E00`.
  static String hexOf(Color c) =>
      (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
}
