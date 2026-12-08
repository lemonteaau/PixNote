import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/physics.dart';
import 'app/routes.dart';
import 'app/theme.dart';
import 'home/home_page.dart';
import 'image/pixiv_image.dart';
import 'novel/progress.dart';
import 'novel/reader_settings.dart';
import 'novel/books.dart';
import 'novel/replace_store.dart';
import 'shell.dart';
import 'state/bookmarks.dart';
import 'state/history.dart';
import 'state/session.dart';
import 'state/settings.dart';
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
  runApp(PixNoteApp(initialHomePage: initialPage));

  // Once the home screen has settled: at most daily, quiet when offline.
  unawaited(
    Future<void>.delayed(
      const Duration(seconds: 3),
      UpdateChecker.instance.autoCheck,
    ),
  );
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

class PixNoteApp extends StatelessWidget {
  const PixNoteApp({super.key, required this.initialHomePage});
  final int initialHomePage;

  @override
  Widget build(BuildContext context) {
    final transitions = PageTransitionsTheme(
      builders: {
        for (final p in TargetPlatform.values) p: const PixTransitionsBuilder(),
      },
    );
    final settings = Settings.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([settings.themeMode, settings.accent]),
      builder: (context, _) => MaterialApp(
        title: 'PixNote',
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
