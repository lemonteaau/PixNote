/// The app's strings, in the language picked in Settings → 语言.
///
/// Widgets read [l10n] directly, not through `AppLocalizations.of`, so code
/// without a BuildContext (enum labels, toasts, API errors) can use it too.
/// When the language changes, main.dart rebuilds every widget, the same way
/// it does for a new accent colour.
library;

import 'dart:ui' show Locale, PlatformDispatcher;

import 'app_localizations.dart';
import 'app_localizations_zh.dart';

export 'app_localizations.dart';

/// The strings in the current language. Simplified Chinese until main.dart
/// sets it, which is also what tests see unless they set it themselves.
AppLocalizations get l10n => L10n.current;

/// The interface language picked in Settings. [system] follows the device.
enum AppLanguage {
  system,
  zhHans,
  zhHant,
  en,
  ja,
  ko;

  static AppLanguage parse(String? v) =>
      values.firstWhere((x) => x.name == v, orElse: () => system);

  /// The language's own name, the same in every interface language; null
  /// for [system], whose label is translated.
  String? get nativeName => switch (this) {
    system => null,
    zhHans => '简体中文',
    zhHant => '繁體中文',
    en => 'English',
    ja => '日本語',
    ko => '한국어',
  };

  Locale? get locale => switch (this) {
    system => null,
    zhHans => L10n.zhHans,
    zhHant => L10n.zhHant,
    en => const Locale('en'),
    ja => const Locale('ja'),
    ko => const Locale('ko'),
  };
}

abstract final class L10n {
  static const zhHans = Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hans',
  );

  /// Taiwan's usage: Material's own strings come from zh_Hant_TW too.
  static const zhHant = Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hant',
    countryCode: 'TW',
  );

  static AppLocalizations current = AppLocalizationsZh();

  /// The locale for [lang]; for [AppLanguage.system], the first of the
  /// device's [preferred] languages that PixNote has. Traditional Chinese
  /// is a script (zh-Hant) or a region (zh-TW, zh-HK, zh-MO) that some
  /// systems send without the script. When none of the device's languages
  /// is here, English: someone who reads none of the five reads English
  /// more likely than Chinese.
  static Locale resolve(AppLanguage lang, List<Locale> preferred) {
    final picked = lang.locale;
    if (picked != null) return picked;
    for (final l in preferred) {
      switch (l.languageCode) {
        case 'zh':
          final hant =
              l.scriptCode == 'Hant' ||
              (l.scriptCode == null &&
                  const {'TW', 'HK', 'MO'}.contains(l.countryCode));
          return hant ? zhHant : zhHans;
        case 'en':
          return const Locale('en');
        case 'ja':
          return const Locale('ja');
        case 'ko':
          return const Locale('ko');
      }
    }
    return const Locale('en');
  }

  static Locale resolveForDevice(AppLanguage lang) =>
      resolve(lang, PlatformDispatcher.instance.locales);

  /// Sets [current] for [locale]. Returns whether it changed.
  static bool use(Locale locale) {
    final next = lookupAppLocalizations(locale);
    if (next.localeName == current.localeName) return false;
    current = next;
    return true;
  }

  /// Which family of the five [current] is, for code that formats numbers
  /// or picks fonts rather than looking up a string.
  static bool get isEnglish => current.localeName.startsWith('en');
  static bool get isJapanese => current.localeName.startsWith('ja');
  static bool get isKorean => current.localeName.startsWith('ko');
  static bool get isTraditional => current.localeName.startsWith('zh_Hant');
}
