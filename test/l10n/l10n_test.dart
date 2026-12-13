import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/author/author_page.dart';
import 'package:pixnote/feed/cards.dart';
import 'package:pixnote/l10n/l10n.dart';
import 'package:pixnote/me/me_page.dart';
import 'package:pixnote/me/settings_page.dart' show appVersion;
import 'package:pixnote/novel/books.dart';
import 'package:pixnote/novel/book_page.dart';
import 'package:pixnote/novel/chrome.dart';
import 'package:pixnote/novel/header.dart';
import 'package:pixnote/novel/reader_settings.dart';
import 'package:pixnote/novel/settings_sheet.dart';
import 'package:pixnote/search/search_history.dart';
import 'package:pixnote/search/search_page.dart';
import 'package:pixnote/search/suggestions.dart';
import 'package:pixnote/state/history.dart';
import 'package:pixnote/update/update_check.dart';
import 'package:pixnote/update/update_sheet.dart';
import 'package:pixnote/widgets/format.dart';

import '../search/fake_source.dart';

const _languages = [
  AppLanguage.zhHans,
  AppLanguage.zhHant,
  AppLanguage.en,
  AppLanguage.ja,
  AppLanguage.ko,
];

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  locale: L10n.current.localeName == 'zh_Hant'
      ? L10n.zhHant
      : Locale(L10n.current.localeName),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: home,
);

Novel _novel(int id, {int? seriesId}) => Novel(
  id: id,
  title: '物語 $id',
  author: testAuthor,
  createDate: DateTime.utc(2024, 1, 2),
  textLength: 123456,
  totalBookmarks: 23456,
  totalView: 345678,
  seriesId: seriesId,
  isOriginal: true,
  isAi: true,
);

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

Map<String, dynamic> _arb(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  tearDown(() => L10n.use(L10n.zhHans));

  group('arb files', () {
    final template = _arb('app_zh.arb');
    final keys = template.keys.where((k) => !k.startsWith('@')).toSet();

    for (final file in [
      'app_zh_Hant.arb',
      'app_en.arb',
      'app_ja.arb',
      'app_ko.arb',
    ]) {
      test('$file has every key and placeholder of the template', () {
        final arb = _arb(file);
        final own = arb.keys.where((k) => !k.startsWith('@')).toSet();
        expect(own.difference(keys), isEmpty, reason: 'extra keys');
        expect(keys.difference(own), isEmpty, reason: 'missing keys');
        for (final key in keys) {
          final text = arb[key] as String;
          expect(text.trim(), isNotEmpty, reason: key);
          final meta = template['@$key'] as Map<String, dynamic>?;
          final names =
              (meta?['placeholders'] as Map<String, dynamic>?)?.keys ??
              const <String>[];
          for (final name in names) {
            expect(
              RegExp('\\{$name[,}]').hasMatch(text),
              isTrue,
              reason: '$file $key lacks {$name}',
            );
          }
        }
      });
    }
  });

  group('resolve', () {
    Locale r(List<Locale> device, [AppLanguage l = AppLanguage.system]) =>
        L10n.resolve(l, device);

    test('follows the first language PixNote has', () {
      expect(r(const [Locale('ja', 'JP')]), const Locale('ja'));
      expect(r(const [Locale('fr'), Locale('ko')]), const Locale('ko'));
      expect(r(const [Locale('en', 'GB')]), const Locale('en'));
      expect(r(const [Locale('zh', 'CN')]), L10n.zhHans);
    });

    test('Traditional Chinese by script or by region', () {
      expect(
        r(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
            countryCode: 'TW',
          ),
        ]),
        L10n.zhHant,
      );
      expect(r(const [Locale('zh', 'TW')]), L10n.zhHant);
      expect(r(const [Locale('zh', 'HK')]), L10n.zhHant);
      expect(r(const [Locale('zh', 'MO')]), L10n.zhHant);
      expect(
        r(const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hans',
            countryCode: 'HK',
          ),
        ]),
        L10n.zhHans,
      );
    });

    test('none of the five: English', () {
      expect(r(const [Locale('fr'), Locale('de')]), const Locale('en'));
      expect(r(const []), const Locale('en'));
    });

    test('a language picked in Settings wins over the device', () {
      expect(r(const [Locale('ja')], AppLanguage.zhHant), L10n.zhHant);
      expect(r(const [Locale('ja')], AppLanguage.en), const Locale('en'));
    });

    test('every language names itself', () {
      expect(AppLanguage.values.map((l) => l.nativeName), [
        null,
        '简体中文',
        '繁體中文',
        'English',
        '日本語',
        '한국어',
      ]);
      expect(AppLanguage.parse('ja'), AppLanguage.ja);
      expect(AppLanguage.parse('xx'), AppLanguage.system);
    });
  });

  group('formats', () {
    test('counts and dates in each language', () {
      L10n.use(L10n.zhHans);
      expect(compactCount(12345), '1.2万');
      expect(wordCount(12345), '1.2 万字');
      expect(l10n.chaptersCount(3), '3 章');
      L10n.use(L10n.zhHant);
      expect(compactCount(12345), '1.2萬');
      L10n.use(const Locale('ko'));
      expect(compactCount(1234567), '123만');
      expect(wordCount(8421), '8421자');
      L10n.use(const Locale('ja'));
      expect(wordCount(8421), '8421文字');
      expect(shortDate(DateTime(2001, 3, 4)), '2001年3月4日');
      L10n.use(const Locale('en'));
      expect(compactCount(999), '999');
      expect(compactCount(12345), '12.3K');
      expect(compactCount(1234567), '1.2M');
      expect(wordCount(8421), '8.4K chars');
      expect(l10n.chaptersCount(1), '1 chapter');
      expect(l10n.chaptersCount(3), '3 chapters');
      expect(shortDate(DateTime(2001, 3, 4)), 'Mar 4, 2001');
      expect(
        shortDate(DateTime.now().subtract(const Duration(hours: 1))),
        '1 hr ago',
      );
    });
  });

  // Each language: the key pages build without a missing string. The test
  // font draws every glyph a full em wide, Latin included, so overflow at
  // phone width is checked on a device instead (an overflow here, in the
  // default 800 × 600 window, still fails the test).
  for (final lang in _languages) {
    group(lang.nativeName!, () {
      setUp(() => L10n.use(lang.locale!));

      testWidgets('me and settings', (t) async {
        History.instance.items.value = [NovelWork(_novel(1))];
        await t.pumpWidget(_app(const MePage()));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.text(l10n.loginPixiv), findsOneWidget);
        expect(find.text(l10n.illustHistory), findsOneWidget);
        expect(find.text(l10n.novelHistory), findsOneWidget);

        await t.tap(find.bySemanticsLabel(l10n.settings));
        await t.pumpAndSettle();
        expect(find.text(l10n.appearance), findsOneWidget);
        final list = find.byType(Scrollable).last;
        await t.scrollUntilVisible(
          find.text(l10n.language),
          100,
          scrollable: list,
        );
        await t.tap(find.text(l10n.language));
        await t.pumpAndSettle();
        for (final name in ['简体中文', '繁體中文', 'English', '日本語', '한국어']) {
          expect(find.text(name), findsOneWidget);
        }
        await t.tap(find.text(l10n.cancel));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.text(l10n.unofficialClient),
          200,
          scrollable: list,
        );
        expect(find.text(l10n.versionLabel(appVersion)), findsOneWidget);
        History.instance.items.value = [];
        await _finish(t);
      });

      testWidgets('search', (t) async {
        TrendingTags.reset();
        SearchHistory.instance = SearchHistory(
          store: MemoryHistoryStore(['旧词']),
        );
        final src = FakeSource()
          ..trending = const [TagSuggestion('風景', 'landscape')];
        await t.pumpWidget(_app(SearchPage(debugSource: src)));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text(l10n.recentSearches), findsOneWidget);
        expect(find.text(l10n.trendingTags), findsOneWidget);
        await _finish(t);
      });

      testWidgets('author', (t) async {
        final src = FakeSource();
        src.works[WorkType.illust] = [testIllust(1), testIllust(2)];
        await t.pumpWidget(
          _app(AuthorPage(author: testAuthor, debugSource: src)),
        );
        await t.pump();
        for (final label in [
          l10n.illusts,
          l10n.manga,
          l10n.novels,
          l10n.bookmarksTab,
        ]) {
          expect(find.text(label), findsOneWidget);
        }
        await _finish(t);
      });

      testWidgets('cards', (t) async {
        await t.pumpWidget(
          _app(
            Scaffold(
              body: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 185,
                    child: IllustCard(
                      illust: testIllust(1, type: WorkType.ugoira),
                      heroTag: 'i',
                      onTap: () {},
                    ),
                  ),
                  SizedBox(
                    width: 185,
                    child: NovelCard(
                      novel: _novel(2, seriesId: 3),
                      heroTag: 'n',
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pump();
        expect(find.text(l10n.ugoira), findsOneWidget);
        expect(find.text(l10n.serialized), findsOneWidget);
        await _finish(t);
      });

      testWidgets('update sheet', (t) async {
        await t.pumpWidget(
          _app(
            Scaffold(
              body: UpdateSheetBody(
                release: Release(
                  version: '9.9.9',
                  notes: '## 新功能\n- 一些改进',
                  pageUrl: 'https://github.com/lemonteaau/PixNote/releases',
                  assets: const {},
                  publishedAt: DateTime(2026, 12, 9),
                ),
              ),
            ),
          ),
        );
        expect(find.text(l10n.newVersionFound), findsOneWidget);
        expect(find.text(l10n.downloadOnGitHub), findsOneWidget);
        expect(find.text(l10n.skipThisVersion), findsOneWidget);
        expect(find.text(l10n.updateLater), findsOneWidget);
        expect(
          find.textContaining(l10n.releasedOn(fullDate(DateTime(2026, 12, 9)))),
          findsOneWidget,
        );
        await _finish(t);
      });

      testWidgets('book picker', (t) async {
        final src = FakeSource()..userNovelList = [_novel(2), _novel(1)];
        await t.pumpWidget(
          _app(
            BookPickPage(
              author: testAuthor,
              initial: _novel(1),
              books: BookStore.memory(),
              src: src,
            ),
          ),
        );
        await t.pump();
        expect(find.text(l10n.pickAtLeastTwo), findsOneWidget);
        await _finish(t);
      });

      testWidgets('reader bars, end and settings sheet', (t) async {
        final bookmark = ValueNotifier(false);
        final seconds = ValueNotifier<int?>(5);
        addTearDown(bookmark.dispose);
        addTearDown(seconds.dispose);
        final palette = ReaderPalette.of(ReaderBg.auto, Brightness.light);
        await t.pumpWidget(
          _app(
            Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    Expanded(
                      child: ListView(
                        children: [
                          NovelEnd(
                            novel: _novel(1, seriesId: 2),
                            palette: palette,
                            bookmark: bookmark,
                            bookmarkInitial: false,
                            onBookmark: () {},
                            onBookmarkLongPress: () {},
                            onComments: () {},
                            nextTitle: '',
                            onNext: () {},
                            onPrev: () {},
                          ),
                          NextChapterPrompt(
                            palette: palette,
                            seconds: seconds,
                            title: '第二话',
                            onNow: () {},
                            onCancel: () {},
                          ),
                          TextButton(
                            onPressed: () => showReaderSettings(
                              context,
                              autoScrolling: false,
                              onToggleAuto: () {},
                              onReplace: () {},
                              replaceCount: 3,
                            ),
                            child: const Text('open'),
                          ),
                        ],
                      ),
                    ),
                    ReaderBottomBar(
                      palette: palette,
                      shown: kAlwaysCompleteAnimation,
                      bookmark: bookmark,
                      bookmarkInitial: false,
                      bookmarkCount: 12345,
                      comments: 0,
                      onBookmark: () {},
                      onBookmarkLongPress: () {},
                      onComments: () {},
                      onAuto: () {},
                      onToc: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pump();
        expect(find.text(l10n.autoScroll), findsOneWidget);
        expect(find.text(l10n.nextInSeconds(5)), findsOneWidget);
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        expect(find.text(l10n.autoNext), findsOneWidget);
        expect(find.text(l10n.itemsCount(3)), findsOneWidget);
        await _finish(t);
      });
    });
  }
}
