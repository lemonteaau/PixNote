import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/settings.dart';

/// Colours and sizes (interaction spec §2.4).
abstract final class Palette {
  /// The accent the user picked (default #FF8E00, Settings → 主题色).
  /// Not a constant: main.dart rebuilds every widget when it changes, so
  /// reading it in build() is enough.
  static Color get accent => Settings.instance.accent.value;

  /// Text and icons drawn on the accent: white, or near-black when the
  /// accent is light (a custom yellow, say).
  static Color get onAccent =>
      accent.computeLuminance() > 0.6 ? const Color(0xE6000000) : Colors.white;

  static const feedBg = Color(0xFFF9F9F9);
  static const cardBg = Color(0xFFFDFDFD);
  static const feedBgDark = Color(0xFF111116);
  static const cardBgDark = Color(0xFF19191E);

  static const skeleton = Color(0xFFEFEFF1);
  static const skeletonDark = Color(0xFF24242A);

  /// Text levels: 80 / 62 / 45 / 27 % black, 84 / 56 / 36 / 21 % white.
  static Color text(BuildContext context, int level) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const light = [0.80, 0.62, 0.45, 0.27];
    const night = [0.84, 0.56, 0.36, 0.21];
    final a = (dark ? night : light)[level.clamp(0, 3)];
    return (dark ? Colors.white : Colors.black).withValues(alpha: a);
  }

  static Color feed(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? feedBgDark : feedBg;

  static Color card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? cardBgDark : cardBg;

  static Color skeletonOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? skeletonDark : skeleton;

  static Color divider(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.08);
}

abstract final class Sizes {
  static const cardRadius = 4.0;
  static const gap = 5.0;
  static const gapWide = 8.0;
  static const pageMargin = 16.0;
  static const radius = 12.0;
  static const cardTextHeight = 65.0;
}

const tabular = [FontFeature.tabularFigures()];

final _kana = RegExp(r'[\u3040-\u30FF]');

/// Weight for a Medium title. iOS draws kana in Hiragino Sans, which has W3
/// and W6 and nothing between, so Medium kana come out as W3, a shade
/// lighter than the Chinese around them. A title with kana on iOS takes
/// Semibold (W6) instead; elsewhere PingFang or Noto have a real Medium.
FontWeight titleWeight(String text) =>
    defaultTargetPlatform == TargetPlatform.iOS && _kana.hasMatch(text)
    ? FontWeight.w600
    : FontWeight.w500;

/// Chinese and kana in PingFang where the name resolves (macOS). On iOS 26
/// PingFang is a private system font that Flutter can't open by name; there
/// the system's own fallback supplies it for Chinese, which is what
/// Xiaohongshu shows. Latin stays in the system font: Xiaohongshu's Latin is
/// PingFang's, but that isn't reachable from Flutter on iOS.
/// The fallback follows the interface language, so CJK text takes that
/// language's glyph forms: Traditional Chinese in PingFang TC, Japanese in
/// Hiragino, Korean in Apple SD Gothic Neo, with PingFang SC after them for
/// characters they lack.
List<String> get cjkFallback => cjkFallbackFor(
  L10n.isTraditional
      ? L10n.zhHant
      : L10n.isJapanese
      ? const Locale('ja')
      : L10n.isKorean
      ? const Locale('ko')
      : L10n.zhHans,
);

/// [cjkFallback] for text in [locale] whatever the app's language, such as
/// each language's own name in Settings → 语言.
List<String> cjkFallbackFor(Locale locale) => switch (locale.languageCode) {
  'ja' => const ['Hiragino Sans', 'PingFang SC'],
  'ko' => const ['Apple SD Gothic Neo', 'PingFang SC'],
  'zh' when locale.scriptCode == 'Hant' => const ['PingFang TC', 'PingFang SC'],
  _ => const ['PingFang SC'],
};

/// Material's text theme with the CJK fallback and no extra tracking:
/// Material2021 spaces letters out (0.25 on body text); iOS text has none.
TextTheme _textTheme(Color color) {
  final t = Typography.material2021(platform: TargetPlatform.iOS).black.apply(
    bodyColor: color,
    displayColor: color,
    fontFamilyFallback: cjkFallback,
  );
  TextStyle? flat(TextStyle? s) => s?.copyWith(letterSpacing: 0);
  return TextTheme(
    displayLarge: flat(t.displayLarge),
    displayMedium: flat(t.displayMedium),
    displaySmall: flat(t.displaySmall),
    headlineLarge: flat(t.headlineLarge),
    headlineMedium: flat(t.headlineMedium),
    headlineSmall: flat(t.headlineSmall),
    titleLarge: flat(t.titleLarge),
    titleMedium: flat(t.titleMedium),
    titleSmall: flat(t.titleSmall),
    bodyLarge: flat(t.bodyLarge),
    bodyMedium: flat(t.bodyMedium),
    bodySmall: flat(t.bodySmall),
    labelLarge: flat(t.labelLarge),
    labelMedium: flat(t.labelMedium),
    labelSmall: flat(t.labelSmall),
  );
}

/// The same for Cupertino widgets (CupertinoButton sets its own text style).
CupertinoTextThemeData _cupertinoText() {
  final base = CupertinoTextThemeData(primaryColor: Palette.accent);
  return CupertinoTextThemeData(
    primaryColor: Palette.accent,
    textStyle: base.textStyle.copyWith(fontFamilyFallback: cjkFallback),
    actionTextStyle: base.actionTextStyle.copyWith(
      fontFamilyFallback: cjkFallback,
    ),
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Palette.accent,
        brightness: brightness,
      ).copyWith(
        primary: Palette.accent,
        surface: dark ? Palette.feedBgDark : Colors.white,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? Palette.feedBgDark : Colors.white,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    hoverColor: Colors.transparent,
    // Same physics and transitions on every platform (§0-6).
    platform: TargetPlatform.iOS,
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: Palette.accent,
      textTheme: _cupertinoText(),
    ),
    dividerColor: dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08),
    textTheme: _textTheme(dark ? Colors.white : Colors.black),
  );
}
