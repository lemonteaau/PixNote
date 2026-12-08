import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/app/theme.dart';
import 'package:pixnote/feed/cards.dart';
import 'package:pixnote/search/search_history.dart';
import 'package:pixnote/search/search_page.dart';
import 'package:pixnote/search/suggestions.dart';

import 'fake_source.dart';

Widget _app(Widget home) =>
    MaterialApp(theme: buildTheme(Brightness.light), home: home);

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late FakeSource src;
  late MemoryHistoryStore store;

  setUp(() {
    TrendingTags.reset();
    store = MemoryHistoryStore(['旧词']);
    SearchHistory.instance = SearchHistory(store: store);
    src = FakeSource()
      ..trending = const [TagSuggestion('風景', 'landscape'), TagSuggestion('猫')]
      ..suggestions['ca'] = const [
        TagSuggestion('cat', '猫'),
        TagSuggestion('Cafe'),
      ]
      ..searchResults = [testIllust(1), testIllust(2)];
  });

  testWidgets('before typing: recent searches and trending tags', (
    tester,
  ) async {
    await tester.pumpWidget(_app(SearchPage(debugSource: src)));
    await tester.pump();

    expect(find.text('最近搜索'), findsOneWidget);
    expect(find.text('旧词'), findsOneWidget);
    expect(find.text('热门标签'), findsOneWidget);
    expect(find.textContaining('landscape'), findsOneWidget);
    expect(find.textContaining('猫'), findsOneWidget);
    // The tab takes focus when shown empty.
    expect(tester.testTextInput.isVisible, isTrue);
    await _finish(tester);
  });

  testWidgets('typing shows suggestions after a pause; submit shows results', (
    tester,
  ) async {
    await tester.pumpWidget(_app(SearchPage(debugSource: src)));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'ca');
    await tester.pump(const Duration(milliseconds: 100));
    expect(src.autocompleteCalls, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(src.autocompleteCalls, ['ca']);
    expect(find.textContaining('cat'), findsOneWidget);
    expect(find.textContaining('Cafe'), findsOneWidget);

    // "↖" puts the tag in the field.
    await tester.tap(find.byIcon(Icons.north_west_rounded).first);
    await tester.pump();
    expect(find.widgetWithText(TextField, 'cat'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(src.searchCalls, ['cat']);
    expect(find.text('插画'), findsOneWidget);
    expect(find.text('小说'), findsOneWidget);
    expect(find.byType(IllustCard), findsNWidgets(2));
    expect(SearchHistory.instance.words.value.first, 'cat');
    expect(store.words.first, 'cat');
    await _finish(tester);
  });

  testWidgets('tapping a recent search searches it; 取消 returns to results', (
    tester,
  ) async {
    await tester.pumpWidget(_app(SearchPage(debugSource: src)));
    await tester.pump();

    await tester.tap(find.text('旧词'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(src.searchCalls, ['旧词']);
    expect(find.byType(IllustCard), findsNWidgets(2));

    // Editing covers the results; 取消 brings them back with the word.
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(find.byType(IllustCard), findsNothing);
    await tester.enterText(find.byType(TextField), 'ca');
    await tester.pump();
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.widgetWithText(TextField, '旧词'), findsOneWidget);
    expect(find.byType(IllustCard), findsNWidgets(2));
    await _finish(tester);
  });

  testWidgets('recent searches can be deleted one by one or all', (
    tester,
  ) async {
    store.words = ['a', 'b', 'c'];
    SearchHistory.instance = SearchHistory(store: store);
    await tester.pumpWidget(_app(SearchPage(debugSource: src)));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.tap(find.text('b'));
    await tester.pump();
    expect(find.text('b'), findsNothing);
    expect(store.words, ['a', 'c']);

    await tester.tap(find.text('全部删除'));
    await tester.pump();
    expect(find.text('最近搜索'), findsNothing);
    expect(store.words, isEmpty);
    await _finish(tester);
  });

  testWidgets('pushed results page has the word and a back button', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(SearchResultsPage(word: '風景', novels: true, debugSource: src)),
    );
    await tester.pump();
    expect(find.widgetWithText(TextField, '風景'), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(find.text('小说'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await _finish(tester);
  });
}
