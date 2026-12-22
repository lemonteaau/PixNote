import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/theme.dart';
import '../l10n/l10n.dart';

/// Reading background presets (spec §12: 白 / 米 / 夜, plus a green and
/// "follow the app").
enum ReaderBg { auto, white, sepia, green, dark }

/// What the reader can change in the settings sheet. Immutable.
@immutable
class ReaderPrefs {
  const ReaderPrefs({
    this.fontSize = 18,
    this.lineHeight = 1.8,
    this.fontWeight = defaultWeight,
    this.paragraphSpacing = 0.5,
    this.bg = ReaderBg.auto,
    this.ruby = true,
    this.autoSpeed = 3,
    this.autoNextDelay = defaultNextDelay,
  });

  /// Body text size, [minFont]–[maxFont].
  final double fontSize;

  /// Line height multiplier, [minLine]–[maxLine].
  final double lineHeight;

  /// Body text weight as a CSS-style number, one of [weights].
  final int fontWeight;

  /// Space between paragraphs in lines, [minPara]–[maxPara].
  final double paragraphSpacing;
  final ReaderBg bg;

  /// Show furigana above the text.
  final bool ruby;

  /// Auto-scroll speed level, 1–10.
  final int autoSpeed;

  /// Seconds auto-scroll waits at the end of a chapter before opening the
  /// next one; 0 stops at the end instead. One of [nextDelays].
  final int autoNextDelay;

  static const minFont = 14.0;
  static const maxFont = 28.0;
  static const minLine = 1.4;
  static const maxLine = 2.2;

  /// The choices for [fontWeight], lightest first.
  static const weights = [300, 400, 500, 600, 700];
  static const defaultWeight = 400;

  /// The [weights] entry [steps] away from [current], stopping at either end.
  static int stepWeight(int current, int steps) {
    final i = (weights.indexOf(_nearestWeight(current)) + steps).clamp(
      0,
      weights.length - 1,
    );
    return weights[i];
  }

  static int _nearestWeight(int v) {
    var best = weights.first;
    for (final w in weights) {
      if ((w - v).abs() < (best - v).abs()) best = w;
    }
    return best;
  }

  /// [fontWeight] as a Flutter [FontWeight].
  FontWeight get weight =>
      FontWeight.values[(fontWeight ~/ 100 - 1).clamp(0, 8)];

  static const minPara = 0.0;
  static const maxPara = 1.5;

  static const minSpeed = 1;
  static const maxSpeed = 10;

  /// The choices for [autoNextDelay], 0 being off.
  static const nextDelays = [0, 3, 5, 10, 15, 30];
  static const defaultNextDelay = 5;

  /// The [nextDelays] entry [steps] away from [current] (which need not be
  /// one of them), stopping at either end.
  static int stepNextDelay(int current, int steps) {
    final at = _nearestDelay(current);
    final i = (nextDelays.indexOf(at) + steps).clamp(0, nextDelays.length - 1);
    return nextDelays[i];
  }

  /// The closest of [nextDelays]; on a tie, the shorter one.
  static int _nearestDelay(int v) {
    var best = nextDelays.first;
    for (final d in nextDelays) {
      if ((d - v).abs() < (best - v).abs()) best = d;
    }
    return best;
  }

  /// Auto-scroll speed in logical pixels per second.
  double get autoPixelsPerSecond => autoSpeed * 8.0;

  ReaderPrefs copyWith({
    double? fontSize,
    double? lineHeight,
    int? fontWeight,
    double? paragraphSpacing,
    ReaderBg? bg,
    bool? ruby,
    int? autoSpeed,
    int? autoNextDelay,
  }) => ReaderPrefs(
    fontSize: (fontSize ?? this.fontSize).clamp(minFont, maxFont),
    lineHeight: _round1(
      (lineHeight ?? this.lineHeight).clamp(minLine, maxLine),
    ),
    fontWeight: _nearestWeight(fontWeight ?? this.fontWeight),
    paragraphSpacing: _round1(
      (paragraphSpacing ?? this.paragraphSpacing).clamp(minPara, maxPara),
    ),
    bg: bg ?? this.bg,
    ruby: ruby ?? this.ruby,
    autoSpeed: (autoSpeed ?? this.autoSpeed).clamp(minSpeed, maxSpeed),
    autoNextDelay: _nearestDelay(autoNextDelay ?? this.autoNextDelay),
  );

  /// True when [other] lays text out differently (needs re-anchoring).
  bool relayoutFrom(ReaderPrefs other) =>
      fontSize != other.fontSize ||
      lineHeight != other.lineHeight ||
      fontWeight != other.fontWeight ||
      paragraphSpacing != other.paragraphSpacing ||
      ruby != other.ruby;

  @override
  bool operator ==(Object other) =>
      other is ReaderPrefs &&
      other.fontSize == fontSize &&
      other.lineHeight == lineHeight &&
      other.fontWeight == fontWeight &&
      other.paragraphSpacing == paragraphSpacing &&
      other.bg == bg &&
      other.ruby == ruby &&
      other.autoSpeed == autoSpeed &&
      other.autoNextDelay == autoNextDelay;

  @override
  int get hashCode => Object.hash(
    fontSize,
    lineHeight,
    fontWeight,
    paragraphSpacing,
    bg,
    ruby,
    autoSpeed,
    autoNextDelay,
  );
}

double _round1(double v) => (v * 10).roundToDouble() / 10;

/// Reader preferences, loaded once and saved key by key with
/// SharedPreferencesAsync (keys start with `novel.reader.`).
class ReaderSettings {
  ReaderSettings._();
  static final instance = ReaderSettings._();

  static const _kFont = 'novel.reader.fontSize';
  static const _kLine = 'novel.reader.lineHeight';
  static const _kWeight = 'novel.reader.fontWeight';
  static const _kPara = 'novel.reader.paragraphSpacing';
  static const _kBg = 'novel.reader.background';
  static const _kRuby = 'novel.reader.ruby';
  static const _kSpeed = 'novel.reader.autoScrollSpeed';
  static const _kNextDelay = 'novel.reader.autoNextDelay';

  final prefs = ValueNotifier<ReaderPrefs>(const ReaderPrefs());

  SharedPreferencesAsync? _store;
  Future<void>? _loading;

  /// Loads once; later calls return the same future.
  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final s = _store ??= SharedPreferencesAsync();
      final all = await s.getAll(
        allowList: {
          _kFont,
          _kLine,
          _kWeight,
          _kPara,
          _kBg,
          _kRuby,
          _kSpeed,
          _kNextDelay,
        },
      );
      final bgName = all[_kBg];
      final bg = ReaderBg.values.where((e) => e.name == bgName).firstOrNull;
      prefs.value = prefs.value.copyWith(
        fontSize: (all[_kFont] as num?)?.toDouble(),
        lineHeight: (all[_kLine] as num?)?.toDouble(),
        fontWeight: (all[_kWeight] as num?)?.toInt(),
        paragraphSpacing: (all[_kPara] as num?)?.toDouble(),
        bg: bg,
        ruby: all[_kRuby] as bool?,
        autoSpeed: (all[_kSpeed] as num?)?.toInt(),
        autoNextDelay: (all[_kNextDelay] as num?)?.toInt(),
      );
    } catch (_) {
      // No plugin (tests) or unreadable values: keep the defaults.
    }
  }

  /// Reads the storage again (after a restore); what isn't there goes back
  /// to its default.
  Future<void> reload() {
    prefs.value = const ReaderPrefs();
    return _loading = _load();
  }

  void update(ReaderPrefs next) {
    final old = prefs.value;
    if (next == old) return;
    prefs.value = next;
    _save(old, next);
  }

  Future<void> _save(ReaderPrefs old, ReaderPrefs p) async {
    try {
      final s = _store ??= SharedPreferencesAsync();
      if (old.fontSize != p.fontSize) await s.setDouble(_kFont, p.fontSize);
      if (old.lineHeight != p.lineHeight) {
        await s.setDouble(_kLine, p.lineHeight);
      }
      if (old.fontWeight != p.fontWeight) {
        await s.setInt(_kWeight, p.fontWeight);
      }
      if (old.paragraphSpacing != p.paragraphSpacing) {
        await s.setDouble(_kPara, p.paragraphSpacing);
      }
      if (old.bg != p.bg) await s.setString(_kBg, p.bg.name);
      if (old.ruby != p.ruby) await s.setBool(_kRuby, p.ruby);
      if (old.autoSpeed != p.autoSpeed) await s.setInt(_kSpeed, p.autoSpeed);
      if (old.autoNextDelay != p.autoNextDelay) {
        await s.setInt(_kNextDelay, p.autoNextDelay);
      }
    } catch (_) {}
  }
}

/// Colours of one background preset. The page and its sheets use these
/// instead of the app theme, so a dark reader inside a light app (or the
/// other way round) is still consistent.
@immutable
class ReaderPalette {
  const ReaderPalette({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.dark,
    required this.link,
  });

  final Color bg;

  /// Cards, the sheet and skeleton blocks: a step away from [bg].
  final Color surface;

  /// Body text colour; the four UI text levels derive from it.
  final Color ink;
  final bool dark;
  final Color link;

  /// Text levels like [Palette.text]: 0 strongest … 3 faintest.
  Color text(int level) {
    const light = [0.80, 0.62, 0.45, 0.27];
    const night = [0.84, 0.56, 0.36, 0.21];
    final a = (dark ? night : light)[level.clamp(0, 3)];
    return (dark ? Colors.white : const Color(0xFF000000)).withValues(alpha: a);
  }

  Color get divider => dark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.08);

  Color get skeleton => dark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.055);

  static ReaderPalette of(ReaderBg bg, Brightness app) {
    final b = bg == ReaderBg.auto
        ? (app == Brightness.dark ? ReaderBg.dark : ReaderBg.white)
        : bg;
    return switch (b) {
      ReaderBg.dark => const ReaderPalette(
        bg: Color(0xFF141418),
        surface: Color(0xFF1E1E23),
        ink: Color(0xB8FFFFFF),
        dark: true,
        link: Color(0xFF8DB4E2),
      ),
      ReaderBg.sepia => const ReaderPalette(
        bg: Color(0xFFF5EEDC),
        surface: Color(0xFFEDE4CE),
        ink: Color(0xFF3B3024),
        dark: false,
        link: Color(0xFF3F6A93),
      ),
      ReaderBg.green => const ReaderPalette(
        bg: Color(0xFFE2EEDA),
        surface: Color(0xFFD6E5CC),
        ink: Color(0xFF263022),
        dark: false,
        link: Color(0xFF34668F),
      ),
      _ => const ReaderPalette(
        bg: Color(0xFFFFFFFF),
        surface: Color(0xFFF4F4F6),
        ink: Color(0xD6000000),
        dark: false,
        link: Color(0xFF2F5F95),
      ),
    };
  }

  /// Swatch shown in the settings sheet.
  static Color swatch(ReaderBg bg) => switch (bg) {
    ReaderBg.auto => Palette.feedBg,
    ReaderBg.white => const Color(0xFFFFFFFF),
    ReaderBg.sepia => const Color(0xFFF5EEDC),
    ReaderBg.green => const Color(0xFFE2EEDA),
    ReaderBg.dark => const Color(0xFF141418),
  };

  static String label(ReaderBg bg) => switch (bg) {
    ReaderBg.auto => l10n.bgAuto,
    ReaderBg.white => l10n.bgWhite,
    ReaderBg.sepia => l10n.bgSepia,
    ReaderBg.green => l10n.bgGreen,
    ReaderBg.dark => l10n.bgDark,
  };
}

/// Everything the body widgets need to draw text: resolved once per
/// settings change, shared by every paragraph.
@immutable
class ReaderLook {
  ReaderLook({
    required this.prefs,
    required this.palette,
    required this.japanese,
  }) : body = TextStyle(
         fontSize: prefs.fontSize,
         height: prefs.lineHeight,
         fontWeight: prefs.weight,
         color: palette.ink,
         leadingDistribution: TextLeadingDistribution.even,
         locale: japanese ? const Locale('ja') : null,
       ),
       strut = StrutStyle(
         fontSize: prefs.fontSize,
         height: prefs.lineHeight,
         fontWeight: prefs.weight,
         leadingDistribution: TextLeadingDistribution.even,
         forceStrutHeight: true,
       );

  final ReaderPrefs prefs;
  final ReaderPalette palette;
  final bool japanese;
  final TextStyle body;

  /// Every line the same height (fallback fonts, ruby) for an even rhythm.
  final StrutStyle strut;

  double get linePx => prefs.fontSize * prefs.lineHeight;

  /// Space between paragraphs: half a line by default (§12), adjustable.
  double get paragraphGap => (linePx * prefs.paragraphSpacing).roundToDouble();

  TextStyle get chapter => body.copyWith(
    fontSize: prefs.fontSize + 3,
    // Headings stay a clear step above the body, whatever its weight.
    fontWeight: FontWeight
        .values[(math.max(prefs.fontWeight + 200, 600) ~/ 100 - 1).clamp(0, 8)],
    height: 1.5,
    color: palette.text(0),
  );

  TextStyle get link => body.copyWith(
    color: palette.link,
    decoration: TextDecoration.underline,
    decorationColor: palette.link.withValues(alpha: 0.4),
  );

  /// `[b:]` text: a clear step above the body, whatever its weight.
  FontWeight get boldWeight =>
      FontWeight.values[(math.max(prefs.fontWeight + 300, 700) ~/ 100 - 1)
          .clamp(0, 8)];

  /// Emphasis marks (傍点): half the body size, in the text colour.
  TextStyle get emphasisMark => body.copyWith(
    fontSize: prefs.fontSize * 0.5,
    height: 1.0,
    fontWeight: FontWeight.w400,
  );

  /// Furigana: half the body size, a little lighter than the text.
  TextStyle get ruby => body.copyWith(
    fontSize: prefs.fontSize * 0.5,
    height: 1.0,
    color: palette.ink.withValues(alpha: palette.ink.a * 0.78),
  );
}
