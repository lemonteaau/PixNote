import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/search/search_history.dart';

void main() {
  test('newest first, no duplicates, at most 20', () async {
    final store = MemoryHistoryStore();
    final h = SearchHistory(store: store);
    await h.add('a');
    await h.add('b');
    await h.add(' a ');
    expect(h.words.value, ['a', 'b']);
    for (var i = 0; i < 30; i++) {
      await h.add('w$i');
    }
    expect(h.words.value.length, SearchHistory.max);
    expect(h.words.value.first, 'w29');
    expect(store.words, h.words.value);
  });

  test('blank words are ignored', () async {
    final h = SearchHistory(store: MemoryHistoryStore());
    await h.add('   ');
    expect(h.words.value, isEmpty);
  });

  test('saved words come after ones added before loading finished', () async {
    final store = MemoryHistoryStore(['old', 'x']);
    final h = SearchHistory(store: store);
    final adding = h.add('x');
    await h.load();
    await adding;
    expect(h.words.value, ['x', 'old']);
    expect(store.words, ['x', 'old']);
  });

  test('remove and clear are saved', () async {
    final store = MemoryHistoryStore(['a', 'b', 'c']);
    final h = SearchHistory(store: store);
    await h.remove('b');
    expect(h.words.value, ['a', 'c']);
    expect(store.words, ['a', 'c']);
    await h.clear();
    expect(h.words.value, isEmpty);
    expect(store.words, isEmpty);
  });

  test('the device store fails quietly without a platform', () async {
    final store = PrefsHistoryStore();
    expect(await store.read(), isEmpty);
    await store.write(['a']);
  });
}
