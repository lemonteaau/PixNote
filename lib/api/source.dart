import '../state/settings.dart';
import 'models.dart';
import '../l10n/l10n.dart';

/// Channels under each top tab (spec §3).
enum IllustChannel { recommend, manga, ranking, newest }

enum NovelChannel { recommend, ranking, newest }

enum FollowChannel { all, illust, novel }

/// Thrown by the preview source for things that need a Pixiv account.
class NeedLogin implements Exception {
  const NeedLogin();
  @override
  String toString() => l10n.needLogin;
}

class ApiError implements Exception {
  final String message;
  const ApiError(this.message);
  @override
  String toString() => message;
}

/// Everything the UI reads from Pixiv. Two implementations: the app API for
/// a signed-in user ([AppApiSource]) and the public web endpoints for the
/// signed-out preview ([WebPreviewSource]).
abstract class PixivSource {
  /// True for the signed-out preview: no bookmarks, follows or comments.
  bool get isPreview;

  Future<PageOf<Illust>> illusts(IllustChannel channel, {String? next});
  Future<PageOf<Novel>> novels(NovelChannel channel, {String? next});
  Future<PageOf<Illust>> followIllusts({String? next});
  Future<PageOf<Novel>> followNovels({String? next});

  /// Fills in what a card does not have (all pages, caption, counts).
  Future<Illust> illustDetail(Illust partial);
  Future<PageOf<Illust>> relatedIllusts(int id, {String? next});

  /// The works of manga series [seriesId], newest first, a page at a time.
  Future<IllustSeriesPage> illustSeries(int seriesId, {String? next});

  /// The episodes before and after work [illustId] in its series.
  Future<SeriesNeighbours> seriesNeighbours(int illustId);

  Future<Novel> novelDetail(int id);
  Future<NovelText> novelText(int id);

  /// The novels of series [seriesId] in reading order, a page at a time.
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next});

  Future<UserDetail> user(int id);
  Future<PageOf<Illust>> userIllusts(
    int id, {
    WorkType type = WorkType.illust,
    String? next,
  });
  Future<PageOf<Novel>> userNovels(int id, {String? next});

  /// Private bookmarks ([public] false) are only answered for the signed-in
  /// user's own [id].
  Future<PageOf<Illust>> userBookmarks(
    int id, {
    String? next,
    bool public = true,
  });
  Future<PageOf<Novel>> userNovelBookmarks(
    int id, {
    String? next,
    bool public = true,
  });

  Future<PageOf<Comment>> illustComments(int id, {String? next});
  Future<PageOf<Comment>> novelComments(int id, {String? next});

  /// Replies under one comment, oldest first.
  Future<PageOf<Comment>> commentReplies(
    int commentId, {
    required bool novel,
    String? next,
  });

  Future<void> setIllustBookmark(int id, bool on, {bool public = true});
  Future<void> setNovelBookmark(int id, bool on, {bool public = true});
  Future<void> setFollow(int userId, bool on, {bool public = true});

  Future<List<TagSuggestion>> autocomplete(String word);
  Future<List<TagSuggestion>> trendingTags();
  Future<PageOf<Illust>> searchIllusts(String word, {String? next});
  Future<PageOf<Novel>> searchNovels(String word, {String? next});

  /// Frame list and zips of an ugoira (animated work).
  Future<UgoiraMeta> ugoiraMeta(int id);
}

/// Pixiv's `search_ai_type`: 1 leaves AI-generated works out of search
/// results, 0 keeps them. Follows Settings → 浏览 → 隐藏 AI 生成的作品.
int get searchAiType => Settings.instance.hideAi.value ? 1 : 0;
