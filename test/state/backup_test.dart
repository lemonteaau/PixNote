import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/novel/books.dart';
import 'package:pixnote/novel/progress.dart';
import 'package:pixnote/novel/reader_settings.dart';
import 'package:pixnote/search/search_history.dart';
import 'package:pixnote/state/backup.dart';
import 'package:pixnote/state/blocked.dart';
import 'package:pixnote/state/history.dart';
import 'package:pixnote/state/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Novel _novel(int id) => Novel(
  id: id,
  title: '第 $id 章',
  author: const Author(id: 9, name: '作者'),
  createDate: DateTime.utc(2025, 1, id),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> loadAll() => Future.wait([
    Settings.instance.load(),
    ReaderSettings.instance.reload(),
    History.instance.reload(),
    NovelProgressStore.instance.reload(),
    BookStore.instance.reload(),
    Blocked.instance.load(),
    SearchHistory.instance.reload(),
  ]);

  test('a backup brings back everything, and only what belongs in it', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final prefs = SharedPreferencesAsync();
    await loadAll();

    Settings.instance.themeMode.value = ThemeMode.dark;
    Settings.instance.playerInterval.value = 15;
    Settings.instance.hideAi.value = true;
    ReaderSettings.instance.update(
      ReaderSettings.instance.prefs.value.copyWith(fontSize: 22),
    );
    BookStore.instance.merge([_novel(1), _novel(2)]);
    NovelProgressStore.instance.save(1, 120, 0.5);
    Blocked.instance.blockTag('猫');
    History.instance.addNovel(_novel(3));
    await SearchHistory.instance.add('风景');
    await prefs.setInt('home.page', 2);
    await prefs.setString('account.token', 'secret');
    await Future<void>.delayed(Duration.zero);

    // The progress and the history are still waiting to be written.
    final file = await Backup.export();
    final json = utf8.decode(file);
    expect(json, isNot(contains('secret')));
    expect(json, isNot(contains('home.page')));

    // Another device, with things of its own.
    await prefs.clear();
    await loadAll();
    expect(BookStore.instance.books, isEmpty);
    expect(Settings.instance.themeMode.value, ThemeMode.system);
    Blocked.instance.blockTag('犬');
    Settings.instance.hideUnavailable.value = true;
    await SharedPreferencesAsync().setString('account.token', 'mine');

    await Backup.restore(Backup.read(file));
    expect(Settings.instance.themeMode.value, ThemeMode.dark);
    expect(Settings.instance.playerInterval.value, 15);
    expect(Settings.instance.hideAi.value, isTrue);
    expect(Settings.instance.hideUnavailable.value, isFalse);
    expect(ReaderSettings.instance.prefs.value.fontSize, 22);
    expect(BookStore.instance.books.single.chapters, hasLength(2));
    expect(NovelProgressStore.instance.of(1).value?.offset, 120);
    expect(Blocked.instance.tags, ['猫']);
    expect(History.instance.items.value.single.id, 3);
    expect(SearchHistory.instance.words.value, ['风景']);
    expect(await SharedPreferencesAsync().getString('account.token'), 'mine');

    // It is stored too, not only shown.
    await loadAll();
    expect(Blocked.instance.tags, ['猫']);
    expect(BookStore.instance.books, hasLength(1));
  });

  test('other files are turned away', () {
    List<int> file(Object j) => utf8.encode(jsonEncode(j));
    expect(() => Backup.read([0xff, 0xd8, 0xff]), throwsA(isA<BadBackup>()));
    expect(() => Backup.read(file([1])), throwsA(isA<BadBackup>()));
    expect(
      () => Backup.read(file({'app': 'other', 'format': 1, 'data': {}})),
      throwsA(isA<BadBackup>()),
    );
    expect(
      () => Backup.read(file({'app': 'pixnote', 'format': 2, 'data': {}})),
      throwsA(isA<BadBackup>().having((e) => e.tooNew, 'tooNew', isTrue)),
    );
    final data = Backup.read(
      file({
        'app': 'pixnote',
        'format': 1,
        'data': {
          'settings.hideAi': true,
          'account.token': 'x',
          'settings.odd': {'a': 1},
          'search.history': ['a', 'b'],
        },
      }),
    );
    expect(data, {
      'settings.hideAi': true,
      'search.history': ['a', 'b'],
    });
  });
}
