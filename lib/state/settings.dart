import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

/// App preferences. main.dart listens to [themeMode], [accent] and
/// [language].
///
/// Stored with SharedPreferencesAsync under `settings.*` keys. Assigning a
/// notifier's value is enough: the change is written in the background.
class Settings {
  Settings._() {
    themeMode.addListener(_saveThemeMode);
    accent.addListener(_saveAccent);
    directConnect.addListener(_saveDirectConnect);
    cacheLimitMB.addListener(_saveCacheLimit);
    illustR18Badge.addListener(_saveIllustR18Badge);
    novelR18Badge.addListener(_saveNovelR18Badge);
    hideAi.addListener(_saveHideAi);
    hideUnavailable.addListener(_saveHideUnavailable);
    illustCardText.addListener(_saveIllustCardText);
    hideBarsOnScroll.addListener(_saveHideBarsOnScroll);
    autoCheckUpdates.addListener(_saveAutoCheckUpdates);
    language.addListener(_saveLanguage);
    novelMinChars.addListener(_saveNovelMinChars);
    novelMinBookmarks.addListener(_saveNovelMinBookmarks);
    playerInterval.addListener(_savePlayerInterval);
    playerWaitForLoad.addListener(_savePlayerWaitForLoad);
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

  /// Settings → 存储 → 缓存上限, in MB; `ImageFetcher` trims to it.
  static const cacheLimitChoices = [256, 512, 1024, 2048, 5120];
  static const defaultCacheLimitMB = 1024;
  final cacheLimitMB = ValueNotifier<int>(defaultCacheLimitMB);

  /// Settings → R-18 角标: which rating pills the feed cards show, set apart
  /// for illustrations and novels. Detail pages keep their rating tags.
  final illustR18Badge = ValueNotifier<R18Badge>(R18Badge.all);
  final novelR18Badge = ValueNotifier<R18Badge>(R18Badge.all);

  /// Settings → 浏览 → 隐藏 AI 生成的作品; off by default. Lists filter on
  /// it (`hidesWork` in feed.dart) and searches send it to Pixiv.
  final hideAi = ValueNotifier<bool>(false);

  /// Settings → 浏览 → 隐藏失效作品; off by default. Every list, the user's
  /// bookmarks included, leaves out works Pixiv no longer shows
  /// (`hidesUnavailable` in feed.dart).
  final hideUnavailable = ValueNotifier<bool>(false);

  /// Settings → 插画卡片: how much text an illustration card shows under
  /// its picture. [CardText.none] makes a feed pure pictures.
  final illustCardText = ValueNotifier<CardText>(CardText.all);

  /// Settings → 外观 → 滚动时收起顶栏和底栏; off by default. See `Bars`.
  final hideBarsOnScroll = ValueNotifier<bool>(false);

  /// Settings → 关于 → 自动检查更新; on by default. `UpdateChecker.autoCheck`
  /// reads it at start-up.
  final autoCheckUpdates = ValueNotifier<bool>(true);

  /// Settings → 语言; follows the device by default.
  final language = ValueNotifier<AppLanguage>(AppLanguage.system);

  /// 搜索 → 小说 → 筛选: novels shorter than this many characters, or with
  /// fewer bookmarks, are left out of novel search results. 0 is no limit.
  /// Pixiv's search can't filter on either, so the list filters what it
  /// loads (`hidesNovelSearch` in feed.dart).
  static const novelMinCharsChoices = [0, 1000, 5000, 10000, 30000, 100000];
  static const novelMinBookmarksChoices = [0, 50, 100, 500, 1000, 5000];
  final novelMinChars = ValueNotifier<int>(0);
  final novelMinBookmarks = ValueNotifier<int>(0);

  /// 图片播放: seconds each image stays on screen in the player. The
  /// settings page offers [playerIntervalChoices]; anything from 1 to 60 is
  /// kept.
  static const playerIntervalChoices = [3, 5, 8, 10, 15, 30];
  static const defaultPlayerInterval = 5;
  final playerInterval = ValueNotifier<int>(defaultPlayerInterval);

  /// 图片播放: when the time is up and the next image hasn't loaded, wait for
  /// it (on) or skip to one that has (off).
  final playerWaitForLoad = ValueNotifier<bool>(true);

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
      cacheLimitMB.value = parseCacheLimit(
        await prefs.getInt('${_prefix}cacheLimitMB'),
      );
      illustR18Badge.value = R18Badge.parse(
        await prefs.getString('${_prefix}illustR18Badge'),
      );
      novelR18Badge.value = R18Badge.parse(
        await prefs.getString('${_prefix}novelR18Badge'),
      );
      hideAi.value = await prefs.getBool('${_prefix}hideAi') ?? false;
      hideUnavailable.value =
          await prefs.getBool('${_prefix}hideUnavailable') ?? false;
      illustCardText.value = CardText.parse(
        await prefs.getString('${_prefix}illustCardText'),
      );
      hideBarsOnScroll.value =
          await prefs.getBool('${_prefix}hideBarsOnScroll') ?? false;
      autoCheckUpdates.value =
          await prefs.getBool('${_prefix}autoCheckUpdates') ?? true;
      language.value = AppLanguage.parse(
        await prefs.getString('${_prefix}language'),
      );
      novelMinChars.value = parseChoice(
        await prefs.getInt('${_prefix}novelMinChars'),
        novelMinCharsChoices,
      );
      novelMinBookmarks.value = parseChoice(
        await prefs.getInt('${_prefix}novelMinBookmarks'),
        novelMinBookmarksChoices,
      );
      playerInterval.value = parsePlayerInterval(
        await prefs.getInt('${_prefix}playerInterval'),
      );
      playerWaitForLoad.value =
          await prefs.getBool('${_prefix}playerWaitForLoad') ?? true;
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

  void _saveCacheLimit() {
    if (_loading) return;
    final mb = cacheLimitMB.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setInt(
          '${_prefix}cacheLimitMB',
          mb,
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

  void _saveHideUnavailable() {
    if (_loading) return;
    final on = hideUnavailable.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}hideUnavailable',
          on,
        );
      } catch (_) {}
    }());
  }

  void _saveAutoCheckUpdates() {
    if (_loading) return;
    final on = autoCheckUpdates.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}autoCheckUpdates',
          on,
        );
      } catch (_) {}
    }());
  }

  void _saveNovelMinChars() {
    if (_loading) return;
    unawaited(_writeInt('novelMinChars', novelMinChars.value));
  }

  void _saveNovelMinBookmarks() {
    if (_loading) return;
    unawaited(_writeInt('novelMinBookmarks', novelMinBookmarks.value));
  }

  void _savePlayerInterval() {
    if (_loading) return;
    unawaited(_writeInt('playerInterval', playerInterval.value));
  }

  void _savePlayerWaitForLoad() {
    if (_loading) return;
    final on = playerWaitForLoad.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}playerWaitForLoad',
          on,
        );
      } catch (_) {}
    }());
  }

  Future<void> _writeInt(String key, int value) async {
    try {
      await (_prefs ??= SharedPreferencesAsync()).setInt('$_prefix$key', value);
    } catch (_) {}
  }

  void _saveLanguage() {
    if (_loading) return;
    unawaited(_write('language', language.value.name));
  }

  void _saveHideBarsOnScroll() {
    if (_loading) return;
    final on = hideBarsOnScroll.value;
    unawaited(() async {
      try {
        await (_prefs ??= SharedPreferencesAsync()).setBool(
          '${_prefix}hideBarsOnScroll',
          on,
        );
      } catch (_) {}
    }());
  }

  void _saveIllustCardText() {
    if (_loading) return;
    unawaited(_write('illustCardText', illustCardText.value.name));
  }

  void _saveIllustR18Badge() {
    if (_loading) return;
    unawaited(_write('illustR18Badge', illustR18Badge.value.name));
  }

  void _saveNovelR18Badge() {
    if (_loading) return;
    unawaited(_write('novelR18Badge', novelR18Badge.value.name));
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

  /// A stored limit that is no longer offered falls back to the default.
  @visibleForTesting
  static int parseCacheLimit(int? v) =>
      cacheLimitChoices.contains(v) ? v! : defaultCacheLimitMB;

  /// A stored choice that is no longer offered means no limit.
  @visibleForTesting
  static int parseChoice(int? v, List<int> choices) =>
      choices.contains(v) ? v! : 0;

  /// A stored interval outside 1–60 s falls back to the default.
  @visibleForTesting
  static int parsePlayerInterval(int? v) =>
      v != null && v >= 1 && v <= 60 ? v : defaultPlayerInterval;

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

/// What an illustration card shows under its picture.
enum CardText {
  /// Title, author and bookmarks.
  all,

  /// Author and bookmarks.
  noTitle,

  /// Nothing: the picture alone.
  none;

  static CardText parse(String? v) =>
      values.firstWhere((c) => c.name == v, orElse: () => all);
}

/// Which rating pills a feed card shows.
enum R18Badge {
  /// R-18 and R-18G.
  all,

  /// Only R-18G (the gore rating), as a warning.
  r18gOnly,

  /// Neither.
  none;

  static R18Badge parse(String? v) =>
      values.firstWhere((b) => b.name == v, orElse: () => all);

  /// The pill for a work with pixiv's `x_restrict` [x] (0 all ages,
  /// 1 R-18, 2 R-18G), or null when this mode hides it.
  String? label(int x) {
    if (x <= 0 || this == R18Badge.none) return null;
    if (x == 1) return this == R18Badge.all ? 'R-18' : null;
    return 'R-18G';
  }
}
