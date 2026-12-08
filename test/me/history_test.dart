import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/state/history.dart';
import 'package:pixnote/state/settings.dart';

Illust _illust(int id, {int pages = 3}) => Illust(
      id: id,
      title: '标题 $id',
      type: WorkType.manga,
      pages: const [
        ImageUrls(
          thumb: 'https://i.pximg.net/c/540x540_70/img-master/a_p0.jpg',
          regular: 'https://i.pximg.net/img-master/a_p0.jpg',
          original: 'https://i.pximg.net/img-original/a_p0.png',
          width: 1000,
          height: 1400,
        ),
        ImageUrls(thumb: 't1', regular: 'r1'),
      ],
      author: const Author(id: 7, name: '作者', account: 'acc', avatar: 'av'),
      createDate: DateTime.utc(2025, 3, 4, 5, 6, 7),
      pageCount: pages,
      width: 1000,
      height: 1400,
      caption: '<b>long caption</b>',
      tags: const [Tag('原创', 'original'), Tag('风景')],
      totalBookmarks: 1234,
      totalView: 9999,
      isBookmarked: true,
      isAi: true,
      xRestrict: 1,
      seriesId: 42,
      seriesTitle: '系列',
    );

Novel _novel(int id) => Novel(
      id: id,
      title: '小说 $id',
      author: const Author(id: 8, name: '写手'),
      createDate: DateTime.utc(2024, 1, 2),
      caption: 'line one<br />line &amp; two ${'很长' * 200}',
      cover: 'https://i.pximg.net/c/240x480_80/novel-cover-master/x.jpg',
      tags: const [Tag('BL')],
      pageCount: 4,
      textLength: 23456,
      seriesId: 5,
      totalBookmarks: 77,
      isOriginal: true,
      readingTime: 600,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('illust round-trips with what a card needs, marked incomplete', () {
    final json = jsonDecode(jsonEncode(encodeWork(IllustWork(_illust(1)))));
    final w = decodeWork(json as Map<String, dynamic>)! as IllustWork;
    final i = w.illust;
    expect(i.id, 1);
    expect(i.title, '标题 1');
    expect(i.type, WorkType.manga);
    expect(i.pageCount, 3);
    expect(i.width, 1000);
    expect(i.height, 1400);
    expect(i.thumb, 'https://i.pximg.net/c/540x540_70/img-master/a_p0.jpg');
    expect(i.pages.single.regular, 'https://i.pximg.net/img-master/a_p0.jpg');
    expect(i.pages.single.original, 'https://i.pximg.net/img-original/a_p0.png');
    expect(i.author.id, 7);
    expect(i.author.name, '作者');
    expect(i.author.account, 'acc');
    expect(i.author.avatar, 'av');
    expect(i.createDate, DateTime.utc(2025, 3, 4, 5, 6, 7));
    expect(i.tags.map((t) => t.name), ['原创', '风景']);
    expect(i.tags.first.translatedName, 'original');
    expect(i.totalBookmarks, 1234);
    expect(i.totalView, 9999);
    expect(i.isBookmarked, isTrue);
    expect(i.isAi, isTrue);
    expect(i.xRestrict, 1);
    expect(i.seriesId, 42);
    expect(i.seriesTitle, '系列');
    expect(i.isComplete, isFalse);
  });

  test('novel round-trips with a short plain caption', () {
    final json = jsonDecode(jsonEncode(encodeWork(NovelWork(_novel(2)))));
    final n = (decodeWork(json as Map<String, dynamic>)! as NovelWork).novel;
    expect(n.id, 2);
    expect(n.title, '小说 2');
    expect(n.caption.startsWith('line one\nline & two'), isTrue);
    expect(n.caption.length, lessThanOrEqualTo(160));
    expect(n.cover, contains('novel-cover-master'));
    expect(n.pageCount, 4);
    expect(n.textLength, 23456);
    expect(n.author.name, '写手');
    expect(n.seriesId, 5);
    expect(n.totalBookmarks, 77);
    expect(n.isOriginal, isTrue);
    expect(n.readingTime, 600);
    expect(n.tags.single.name, 'BL');
  });

  test('decodeHistory skips entries it cannot read', () {
    final raw = jsonEncode([
      encodeWork(IllustWork(_illust(1))),
      {'k': 'x', 'id': 3},
      'garbage',
      {'k': 'i'}, // missing author etc. still decodes with defaults
      encodeWork(NovelWork(_novel(2))),
    ]);
    final out = decodeHistory(raw);
    expect(out.map((e) => e.$1.runtimeType),
        [IllustWork, IllustWork, NovelWork]);
    // The cached JSON decodes to the same work.
    final again = decodeWork(jsonDecode(out.first.$2) as Map<String, dynamic>);
    expect(again!.id, 1);
    expect(decodeHistory('{}'), isEmpty);
  });

  test('newest first, no duplicates, illust and novel ids kept apart', () {
    final h = History.memory();
    h.addIllust(_illust(1));
    h.addNovel(_novel(1));
    h.addIllust(_illust(2));
    h.addIllust(_illust(1, pages: 5));
    final v = h.items.value;
    expect(v.length, 3);
    expect((v[0] as IllustWork).illust.pageCount, 5);
    expect(v[1].id, 2);
    expect(v[2], isA<NovelWork>());
    h.clear();
    expect(h.items.value, isEmpty);
  });

  test('capped at maxItems', () {
    final h = History.memory();
    for (var i = 0; i < History.maxItems + 20; i++) {
      h.addIllust(_illust(i));
    }
    expect(h.items.value.length, History.maxItems);
    expect(h.items.value.first.id, History.maxItems + 19);
  });

  test('theme mode names parse, unknown falls back to system', () {
    expect(Settings.parseThemeMode('dark'), ThemeMode.dark);
    expect(Settings.parseThemeMode('light'), ThemeMode.light);
    expect(Settings.parseThemeMode(null), ThemeMode.system);
    expect(Settings.parseThemeMode('sepia'), ThemeMode.system);
  });
}
