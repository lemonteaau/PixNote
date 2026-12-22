import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/physics.dart';
import 'app/routes.dart';
import 'app/theme.dart';
import 'home/home_page.dart';
import 'image/pixiv_image.dart';
import 'l10n/l10n.dart';
import 'novel/offline.dart';
import 'novel/progress.dart';
import 'novel/reader_settings.dart';
import 'novel/books.dart';
import 'novel/replace_store.dart';
import 'shell.dart';
import 'state/blocked.dart';
import 'state/bookmarks.dart';
import 'state/history.dart';
import 'state/session.dart';
import 'state/settings.dart';
import 'update/apk_updater.dart';
import 'update/update_check.dart';
import 'widgets/toast.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Decoded images in memory: enough for a few screens of cards plus the
  // detail images, without growing without bound (§17).
  PaintingBinding.instance.imageCache
    ..maximumSize = 1500
    ..maximumSizeBytes = 256 << 20;

  Future<void> safe(Future<void> f) => f.catchError((Object e) {
    debugPrint('startup: $e');
  });

  var initialPage = 0;
  await Future.wait([
    safe(ImageFetcher.instance.init()),
    safe(Session.instance.load()),
    safe(NovelProgressStore.instance.load()),
    safe(ReaderSettings.instance.ensureLoaded()),
    safe(ReplaceStore.instance.load()),
    safe(BookStore.instance.load()),
    safe(Blocked.instance.load()),
    safe(OfflineNovels.instance.load()),
    safe(History.instance.load()),
    safe(Settings.instance.load()),
    safe(
      SharedPreferencesAsync()
          .getInt(homePageKey)
          .then((v) => initialPage = v ?? 0),
    ),
  ]);

  Toggles.instance.onError = showToast;

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  Settings.instance.accent.addListener(rebuildAllWidgets);
  L10n.use(L10n.resolveForDevice(Settings.instance.language.value));
  Settings.instance.language.addListener(_languageChanged);
  runApp(PixNoteApp(initialHomePage: initialPage));

  // An APK this version already replaces: delete it.
  if (defaultTargetPlatform == TargetPlatform.android) {
    unawaited(ApkUpdater.instance.cleanUp());
  }

  // Once the home screen has settled: at most daily, quiet when offline.
  unawaited(
    Future<void>.delayed(
      const Duration(seconds: 3),
      UpdateChecker.instance.autoCheck,
    ),
  );
}

/// A new language in Settings: the strings change now, and every widget
/// builds again to show them (they read `l10n` rather than depend on
/// `Localizations`).
void _languageChanged() {
  if (L10n.use(L10n.resolveForDevice(Settings.instance.language.value))) {
    rebuildAllWidgets();
  }
}

/// Widgets read `Palette.accent` straight from the settings, not through an
/// inherited widget, so after a new accent every element builds again. This
/// keeps routes, scroll positions and state; it only runs when the user picks
/// a colour.
void rebuildAllWidgets() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}

class PixNoteApp extends StatefulWidget {
  const PixNoteApp({super.key, required this.initialHomePage});
  final int initialHomePage;

  @override
  State<PixNoteApp> createState() => _PixNoteAppState();
}

class _PixNoteAppState extends State<PixNoteApp> with WidgetsBindingObserver {
  int get initialHomePage => widget.initialHomePage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The device's language changed (Android keeps the app running; iOS
  /// restarts it). Only matters when following the system.
  @override
  void didChangeLocales(List<Locale>? locales) {
    final lang = Settings.instance.language.value;
    if (L10n.use(L10n.resolve(lang, locales ?? const []))) {
      setState(() {});
      rebuildAllWidgets();
    }
  }

  @override
  Widget build(BuildContext context) {
    final transitions = PageTransitionsTheme(
      builders: {
        for (final p in TargetPlatform.values) p: const PixTransitionsBuilder(),
      },
    );
    final settings = Settings.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([
        settings.themeMode,
        settings.accent,
        settings.language,
      ]),
      builder: (context, _) => MaterialApp(
        title: 'PixNote',
        // The language is resolved by L10n, Traditional Chinese from a
        // region code included; every delegate gets that one locale.
        locale: L10n.resolveForDevice(settings.language.value),
        supportedLocales: AppLocalizations.supportedLocales,
        localeResolutionCallback: (_, _) =>
            L10n.resolveForDevice(settings.language.value),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        navigatorKey: appNavigatorKey,
        themeMode: settings.themeMode.value,
        theme: buildTheme(Brightness.light)
            .copyWith(pageTransitionsTheme: transitions),
        darkTheme: buildTheme(Brightness.dark)
            .copyWith(pageTransitionsTheme: transitions),
        scrollBehavior: const PixScrollBehavior(),
        // Fixed type sizes, as Xiaohongshu has: it ignores the system text
        // size, and every size here is measured from it. With a smaller
        // system size Flutter shrank all text to 15/17 on the user's phone
        // (2026-12-06). The novel reader has its own size setting.
        builder: (context, child) =>
            MediaQuery.withNoTextScaling(child: child!),
        // The root is a PixPageRoute so pushed pages can slide it aside.
        onGenerateRoute: (settings) => PixPageRoute<void>(
          settings: settings,
          builder: (_) => Shell(initialHomePage: initialHomePage),
        ),
      ),
    );
  }
}
