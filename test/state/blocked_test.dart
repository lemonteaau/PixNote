import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/feed/feed.dart';
import 'package:pixnote/state/blocked.dart';

const _a = Author(id: 1, name: 'A');
const _b = Author(id: 2, name: 'B');

Illust _illust(int id, Author author, [List<String> tags = const []]) => Illust(
  id: id,
  title: '$id',
  type: WorkType.illust,
  pages: const [ImageUrls(thumb: '', regular: '')],
  author: author,
  tags: [for (final t in tags) Tag(t)],
  createDate: DateTime.utc(2025),
  pageCount: 1,
  width: 100,
  height: 100,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('authors, tags and single works', () {
    final b = Blocked.memory();
    final w = IllustWork(_illust(5, _a, ['Cat', '猫']));
    expect(b.hides(w), isFalse);

    b.blockTag(' cat ');
    expect(b.hides(w), isTrue, reason: 'case and spaces do not matter');
    expect(b.tags, ['cat']);
    b.unblockTag('CAT');
    expect(b.hides(w), isFalse);

    b.blockTag('ca');
    expect(b.hides(w), isFalse, reason: 'whole tags only');
    b.unblockTag('ca');

    b.blockAuthor(_a);
    expect(b.hides(w), isTrue);
    expect(b.hides(w, exceptAuthor: 1), isFalse);
    b.unblockAuthor(1);

    b.blockWork(w);
    expect(b.hides(w), isTrue);
    expect(b.hides(w, exceptAuthor: 1), isTrue);
    expect(
      b.hides(IllustWork(_illust(6, _a))),
      isFalse,
      reason: 'other works of the author stay',
    );
    b.unblockIllust(5);
    expect(b.count, 0);
  });

  test('feeds drop blocked works at once; own lists keep them', () async {
    final b = Blocked.instance;
    addTearDown(() => b.unblockAuthor(1));
    Future<PageOf<Illust>> page(String? _) async =>
        PageOf([_illust(1, _a), _illust(2, _b)]);
    List<int> ids(Feed<Work> f) => [for (final w in f.items) w.id];

    final home = illustFeed(page);
    final own = illustFeed(page, filterAi: false);
    final authors = illustFeed(page, author: 1);
    for (final f in [home, own, authors]) {
      await f.refresh();
    }
    expect(ids(home), [1, 2]);
    b.blockAuthor(_a);
    expect(ids(home), [2]);
    expect(ids(own), [1, 2]);
    expect(ids(authors), [1, 2]);
    b.unblockAuthor(1);
    expect(ids(home), [1, 2]);
  });
}
