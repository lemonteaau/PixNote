import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/image/pixiv_image.dart';
import 'package:pixnote/novel/offline.dart';

import '../search/fake_source.dart';

class _Texts extends FakeSource {
  final asked = <int>[];
  final fails = <int, int>{};
  final texts = <int, String>{};
  void Function(int id)? onAsk;

  @override
  Future<NovelText> novelText(int id) async {
    asked.add(id);
    onAsk?.call(id);
    final left = fails[id] ?? 0;
    if (left > 0) {
      fails[id] = left - 1;
      throw Exception('429');
    }
    return NovelText(
      novelId: id,
      text: texts[id] ?? '正文 $id',
      images: {'1': 'https://i.pximg.net/$id.jpg'},
      prevId: id > 1 ? id - 1 : null,
      nextId: id < 3 ? id + 1 : null,
      nextTitle: id < 3 ? '第 ${id + 1} 章' : null,
    );
  }
}

Novel _novel(int id) => Novel(
  id: id,
  title: '第 $id 章',
  author: testAuthor,
  createDate: DateTime.utc(2025, 1, id),
  cover: 'https://i.pximg.net/c$id.jpg',
  seriesId: 8,
  seriesTitle: '长篇',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late _Texts src;
  late List<String> images;

  OfflineNovels store() => OfflineNovels.at(
    dir,
    retryAfter: const [Duration.zero, Duration.zero],
    fetchImage: (url) async {
      images.add(url);
      return Uint8List.fromList(url.codeUnits);
    },
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('pixnote-offline');
    src = _Texts();
    images = [];
  });
  tearDown(() {
    ImageFetcher.instance.kept = null;
    dir.deleteSync(recursive: true);
  });

  Future<int?> save(OfflineNovels s, [int count = 3]) => s.save(
    key: OfflineShelf.seriesKey(8),
    title: '长篇',
    chapters: () async => [for (var i = 1; i <= count; i++) _novel(i)],
    src: src,
  );

  test('a series is there after a restart, pictures included', () async {
    final s = store();
    await s.load();
    expect(await save(s), 0);
    expect(images, hasLength(6), reason: 'a cover and a picture each');

    final again = store();
    await again.load();
    final shelf = again.shelves.single;
    expect(shelf.title, '长篇');
    expect(shelf.novels.map((n) => n.id), [1, 2, 3]);
    expect(again.savedIn(shelf), 3);
    final t = (await again.text(2))!;
    expect(t.text, '正文 2');
    expect(t.images, {'1': 'https://i.pximg.net/2.jpg'});
    expect((t.prevId, t.nextId, t.nextTitle), (1, 3, '第 3 章'));
    expect(again.novel(3)?.title, '第 3 章');
    final kept = ImageFetcher.instance.kept!;
    expect(await kept('https://i.pximg.net/2.jpg'), isNotNull);
    expect(await kept('https://i.pximg.net/other.jpg'), isNull);
    expect(await again.size(), greaterThan(0));
  });

  test('a chapter that fails is tried again; saved ones are not', () async {
    final s = store();
    await s.load();
    src.fails[2] = 2;
    expect(await save(s), 0);
    expect(src.asked, [1, 2, 2, 2, 3]);

    src.asked.clear();
    expect(await save(s), 0);
    expect(src.asked, isEmpty);
  });

  test('a new cover takes the place of the old', () async {
    final s = store();
    await s.load();
    await save(s, 1);
    images.clear();
    const cover = 'https://i.pximg.net/new.jpg';
    await s.save(
      key: OfflineShelf.seriesKey(8),
      title: '长篇',
      chapters: () async => [
        Novel(
          id: 1,
          title: '第 1 章',
          author: testAuthor,
          createDate: DateTime.utc(2025),
          cover: cover,
        ),
      ],
      src: src,
    );
    expect(images, [cover]);
    final kept = ImageFetcher.instance.kept!;
    expect(await kept(cover), isNotNull);
    expect(await kept('https://i.pximg.net/c1.jpg'), isNull);
    expect(await kept('https://i.pximg.net/1.jpg'), isNotNull);
  });

  test('what keeps failing is reported and can be continued', () async {
    final s = store();
    await s.load();
    src.fails[2] = 99;
    expect(await save(s), 1);
    expect(s.savedIn(s.shelves.single), 2);
    expect(await s.text(2), isNull);

    src.fails.clear();
    expect(await save(s), 0);
    expect(await s.text(2), isNotNull);
  });

  test('stopping keeps what has arrived', () async {
    final s = store();
    await s.load();
    src.onAsk = (id) {
      if (id == 2) s.cancel(OfflineShelf.seriesKey(8));
    };
    expect(await save(s), isNull);
    expect(src.asked, [1, 2]);
    expect(s.jobs, isEmpty);
    expect(await s.text(1), isNotNull);
  });

  test('removing a shelf leaves chapters another shelf has', () async {
    final s = store();
    await s.load();
    await save(s);
    await s.save(
      key: OfflineShelf.novelKey(2),
      title: '第 2 章',
      chapters: () async => [_novel(2)],
      src: src,
    );
    await s.remove(OfflineShelf.seriesKey(8));
    expect(await s.text(1), isNull);
    expect(await s.text(2), isNotNull);
    await s.remove(OfflineShelf.novelKey(2));
    expect(s.shelves, isEmpty);
    final left = Directory(
      dir.path,
    ).listSync(recursive: true).whereType<File>().map((f) => f.path);
    expect(left.where((p) => !p.endsWith('index.json')), isEmpty);
  });

  test('a changed text replaces the saved one', () async {
    final s = store();
    await s.load();
    await save(s);
    final old = (await s.text(1))!;
    src.texts[1] = '改过的正文';
    expect((await s.refresh(old, src: src))!.text, '改过的正文');
    expect((await s.text(1))!.text, '改过的正文');
    src.fails[1] = 1;
    expect(await s.refresh(old, src: src), isNull);
  });
}
