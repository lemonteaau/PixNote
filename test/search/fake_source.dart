import 'dart:async';

import 'package:pixnote/api/models.dart';
import 'package:pixnote/api/source.dart';

/// A source with canned answers; anything not listed here throws.
class FakeSource implements PixivSource {
  FakeSource({this.preview = false});

  final bool preview;

  @override
  bool get isPreview => preview;

  // Author page.
  Completer<UserDetail>? user$;
  final works = <WorkType, List<Illust>>{};
  List<Novel> userNovelList = const [];

  // Search.
  List<TagSuggestion> trending = const [];
  final suggestions = <String, List<TagSuggestion>>{};
  final autocompleteCalls = <String>[];
  final searchCalls = <String>[];
  List<Illust> searchResults = const [];

  @override
  Future<UserDetail> user(int id) => (user$ ??= Completer()).future;

  @override
  Future<PageOf<Illust>> userIllusts(
    int id, {
    WorkType type = WorkType.illust,
    String? next,
  }) async => PageOf(works[type] ?? const []);

  @override
  Future<PageOf<Novel>> userNovels(int id, {String? next}) async =>
      PageOf(userNovelList);

  @override
  Future<PageOf<Illust>> userBookmarks(
    int id, {
    String? next,
    bool public = true,
  }) async =>
      const PageOf([]);

  @override
  Future<List<TagSuggestion>> autocomplete(String word) async {
    autocompleteCalls.add(word);
    return suggestions[word] ?? const [];
  }

  @override
  Future<List<TagSuggestion>> trendingTags() async => trending;

  @override
  Future<PageOf<Illust>> searchIllusts(String word, {String? next}) async {
    searchCalls.add(word);
    return PageOf(searchResults);
  }

  @override
  Future<PageOf<Novel>> searchNovels(String word, {String? next}) async =>
      const PageOf([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const testAuthor = Author(id: 7, name: '画师小明', account: 'xiaoming');

Illust testIllust(int id, {WorkType type = WorkType.illust}) => Illust(
  id: id,
  title: '作品 $id',
  type: type,
  pages: const [ImageUrls(thumb: '', regular: '')],
  author: testAuthor,
  createDate: DateTime.utc(2025, 1, 1),
  pageCount: 1,
  width: 1000,
  height: 1200,
);
