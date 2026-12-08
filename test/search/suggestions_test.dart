import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/search/suggestions.dart';

import 'fake_source.dart';

void main() {
  const delay = Duration(milliseconds: 200);

  testWidgets('waits for typing to pause', (tester) async {
    final calls = <String>[];
    final c = SuggestionController((w) async {
      calls.add(w);
      return [TagSuggestion('$w!')];
    }, delay: delay);
    addTearDown(c.dispose);

    c.update('c');
    await tester.pump(const Duration(milliseconds: 100));
    c.update('ca');
    await tester.pump(const Duration(milliseconds: 100));
    c.update('cat');
    expect(c.loading, isTrue);
    await tester.pump(const Duration(milliseconds: 199));
    expect(calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(calls, ['cat']);
    expect(c.items.single.name, 'cat!');
    expect(c.itemsFor, 'cat');
    expect(c.loading, isFalse);
  });

  testWidgets('drops answers for older text', (tester) async {
    final pending = <String, Completer<List<TagSuggestion>>>{};
    final c = SuggestionController(
      (w) => (pending[w] = Completer<List<TagSuggestion>>()).future,
      delay: delay,
    );
    addTearDown(c.dispose);

    c.update('a');
    await tester.pump(delay);
    c.update('ab');
    await tester.pump(delay);
    expect(pending.keys, ['a', 'ab']);

    pending['ab']!.complete(const [TagSuggestion('abc')]);
    await tester.pump();
    pending['a']!.complete(const [TagSuggestion('apple')]);
    await tester.pump();
    expect(c.items.single.name, 'abc');
    expect(c.itemsFor, 'ab');
  });

  testWidgets(
    'keeps the old list while waiting, uses the cache, clears on empty',
    (tester) async {
      var n = 0;
      final c = SuggestionController((w) async {
        n++;
        return [TagSuggestion(w)];
      }, delay: delay);
      addTearDown(c.dispose);

      c.update('a');
      await tester.pump(delay);
      await tester.pump();
      c.update('ab');
      expect(c.items.single.name, 'a');
      await tester.pump(delay);
      await tester.pump();
      c.update('a');
      expect(c.items.single.name, 'a');
      expect(c.loading, isFalse);
      expect(n, 2);
      c.update('');
      expect(c.items, isEmpty);
    },
  );

  testWidgets('a failed fetch shows nothing and is tried again', (
    tester,
  ) async {
    var fail = true;
    final c = SuggestionController((w) async {
      if (fail) throw Exception('offline');
      return [TagSuggestion(w)];
    }, delay: delay);
    addTearDown(c.dispose);

    c.update('a');
    await tester.pump(delay);
    await tester.pump();
    expect(c.items, isEmpty);
    expect(c.loading, isFalse);
    fail = false;
    c.update('');
    c.update('a');
    await tester.pump(delay);
    await tester.pump();
    expect(c.items.single.name, 'a');
  });

  test('trending tags are fetched once per source', () async {
    TrendingTags.reset();
    final src = FakeSource()..trending = const [TagSuggestion('風景')];
    final a = TrendingTags.of(src);
    final b = TrendingTags.of(src);
    expect(identical(a, b), isTrue);
    expect((await a).single.name, '風景');
    expect(identical(TrendingTags.of(src, retry: true), a), isFalse);
    expect(identical(TrendingTags.of(FakeSource()), a), isFalse);
  });
}
