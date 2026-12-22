// Pixiv data models. Pure Dart, immutable; bookmark state changes go through
// copyWith and the bookmark store, never by mutating a shared object.
//
// Adapted from Pixes lib/network/models.dart (MIT, see NOTICE):
// null-safe, no global settings, and the fields a card needs (comments,
// x_restrict, series) added.

class Tag {
  final String name;
  final String? translatedName;

  const Tag(this.name, [this.translatedName]);

  factory Tag.fromJson(Map<String, dynamic> j) =>
      Tag(j['name'] as String? ?? '', j['translated_name'] as String?);

  @override
  bool operator ==(Object other) => other is Tag && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

class Author {
  final int id;
  final String name;
  final String account;
  final String avatar;
  final bool isFollowed;

  const Author({
    required this.id,
    required this.name,
    this.account = '',
    this.avatar = '',
    this.isFollowed = false,
  });

  factory Author.fromJson(Map<String, dynamic> j) => Author(
    id: _int(j['id']),
    name: j['name'] as String? ?? '',
    account: j['account'] as String? ?? '',
    avatar: (j['profile_image_urls'] as Map?)?['medium'] as String? ?? '',
    isFollowed: j['is_followed'] as bool? ?? false,
  );

  Author copyWith({bool? isFollowed, String? avatar}) => Author(
    id: id,
    name: name,
    account: account,
    avatar: avatar ?? this.avatar,
    isFollowed: isFollowed ?? this.isFollowed,
  );
}

/// One page of a work at the sizes PixNote uses (§17).
class ImageUrls {
  /// Card size: Pixiv `medium` (fits 540×540) or the web's 480×960 thumb.
  final String thumb;

  /// Detail size: master1200 (1200 on the long side).
  final String regular;

  /// Original file; only for zooming in and saving.
  final String original;

  final int? width;
  final int? height;

  const ImageUrls({
    required this.thumb,
    required this.regular,
    this.original = '',
    this.width,
    this.height,
  });
}

enum WorkType { illust, manga, ugoira }

class Illust {
  final int id;
  final String title;
  final WorkType type;
  final List<ImageUrls> pages;
  final String caption;
  final Author author;
  final List<Tag> tags;
  final DateTime createDate;
  final int pageCount;
  final int width;
  final int height;
  final int? totalView;
  final int? totalBookmarks;
  final int? totalComments;
  final bool isBookmarked;
  final bool isAi;
  final int xRestrict;
  final int? seriesId;
  final String? seriesTitle;

  /// Pixiv's `visible`: false for a work that was deleted, made private or
  /// limited to the author's My pixiv. See [isUnavailable].
  final bool isVisible;

  /// False when only the card data is known (web ranking items): the
  /// detail page then loads the rest.
  final bool isComplete;

  const Illust({
    required this.id,
    required this.title,
    required this.type,
    required this.pages,
    required this.author,
    required this.createDate,
    required this.pageCount,
    required this.width,
    required this.height,
    this.caption = '',
    this.tags = const [],
    this.totalView,
    this.totalBookmarks,
    this.totalComments,
    this.isBookmarked = false,
    this.isAi = false,
    this.xRestrict = 0,
    this.seriesId,
    this.seriesTitle,
    this.isVisible = true,
    this.isComplete = true,
  });

  double get aspect => width <= 0 || height <= 0 ? 1 : height / width;
  bool get isR18 => xRestrict >= 1;
  bool get isUgoira => type == WorkType.ugoira;
  String get thumb => pages.isEmpty ? '' : pages.first.thumb;

  /// A work that can no longer be seen (deleted, private, My pixiv only):
  /// Pixiv still lists it, in bookmarks above all, as a placeholder.
  bool get isUnavailable => !isVisible || isPlaceholderImage(thumb);

  factory Illust.fromJson(Map<String, dynamic> j) {
    final pages = <ImageUrls>[];
    for (final p in (j['meta_pages'] as List?) ?? const []) {
      final u = (p as Map)['image_urls'] as Map;
      pages.add(_urls(u, u['original'] as String? ?? ''));
    }
    if (pages.isEmpty) {
      pages.add(
        _urls(
          j['image_urls'] as Map,
          (j['meta_single_page'] as Map?)?['original_image_url'] as String? ??
              '',
          width: _int(j['width']),
          height: _int(j['height']),
        ),
      );
    }
    final series = j['series'];
    return Illust(
      id: _int(j['id']),
      title: j['title'] as String? ?? '',
      type: switch (j['type']) {
        'manga' => WorkType.manga,
        'ugoira' => WorkType.ugoira,
        _ => WorkType.illust,
      },
      pages: pages,
      caption: j['caption'] as String? ?? '',
      author: Author.fromJson(j['user'] as Map<String, dynamic>),
      tags: [
        for (final t in (j['tags'] as List?) ?? const [])
          Tag.fromJson(t as Map<String, dynamic>),
      ],
      createDate:
          DateTime.tryParse(j['create_date'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pageCount: _int(j['page_count'], 1),
      width: _int(j['width']),
      height: _int(j['height']),
      totalView: j['total_view'] as int?,
      totalBookmarks: j['total_bookmarks'] as int?,
      totalComments: j['total_comments'] as int?,
      isBookmarked: j['is_bookmarked'] as bool? ?? false,
      isAi: j['illust_ai_type'] == 2,
      xRestrict: _int(j['x_restrict']),
      seriesId: series is Map ? _int(series['id']) : null,
      seriesTitle: series is Map ? series['title'] as String? : null,
      isVisible: j['visible'] as bool? ?? true,
    );
  }

  Illust copyWith({
    bool? isBookmarked,
    int? totalBookmarks,
    List<ImageUrls>? pages,
    Author? author,
    String? caption,
    List<Tag>? tags,
    int? totalView,
    int? totalComments,
    bool? isComplete,
    DateTime? createDate,
    int? seriesId,
    String? seriesTitle,
  }) => Illust(
    id: id,
    title: title,
    type: type,
    pages: pages ?? this.pages,
    caption: caption ?? this.caption,
    author: author ?? this.author,
    tags: tags ?? this.tags,
    createDate: createDate ?? this.createDate,
    pageCount: pageCount,
    width: width,
    height: height,
    totalView: totalView ?? this.totalView,
    totalBookmarks: totalBookmarks ?? this.totalBookmarks,
    totalComments: totalComments ?? this.totalComments,
    isBookmarked: isBookmarked ?? this.isBookmarked,
    isAi: isAi,
    xRestrict: xRestrict,
    seriesId: seriesId ?? this.seriesId,
    seriesTitle: seriesTitle ?? this.seriesTitle,
    isVisible: isVisible,
    isComplete: isComplete ?? this.isComplete,
  );
}

/// Pixiv's stand-in picture for a work that can't be shown: `limit_unknown`
/// (deleted or private) and `limit_mypixiv` (My pixiv only).
bool isPlaceholderImage(String url) =>
    url.contains('limit_unknown') || url.contains('limit_mypixiv');

/// `large` is 600×1200; dropping the size prefix gives master1200, which
/// fills a 3x phone (§22-4: master1200 chosen for detail for now).
String master1200(String large) => large.replaceFirst(
  RegExp(r'/c/\d+x\d+(_\d+)?/img-master/'),
  '/img-master/',
);

ImageUrls _urls(Map u, String original, {int? width, int? height}) {
  final large = u['large'] as String? ?? u['medium'] as String? ?? '';
  return ImageUrls(
    thumb: u['medium'] as String? ?? large,
    regular: master1200(large),
    original: original,
    width: width,
    height: height,
  );
}

class Novel {
  final int id;
  final String title;
  final String caption;
  final bool isOriginal;
  final String cover;
  final DateTime createDate;
  final List<Tag> tags;
  final int pageCount;
  final int textLength;
  final Author author;
  final int? seriesId;
  final String? seriesTitle;
  final bool isBookmarked;
  final int? totalBookmarks;
  final int? totalView;
  final int? totalComments;
  final bool isAi;
  final int xRestrict;

  /// Reading time in seconds when Pixiv gives one.
  final int? readingTime;

  /// Pixiv's `visible`; see [Illust.isVisible].
  final bool isVisible;

  const Novel({
    required this.id,
    required this.title,
    required this.author,
    required this.createDate,
    this.caption = '',
    this.isOriginal = false,
    this.cover = '',
    this.tags = const [],
    this.pageCount = 1,
    this.textLength = 0,
    this.seriesId,
    this.seriesTitle,
    this.isBookmarked = false,
    this.totalBookmarks,
    this.totalView,
    this.totalComments,
    this.isAi = false,
    this.xRestrict = 0,
    this.readingTime,
    this.isVisible = true,
  });

  /// Pixiv's stock cover (no custom image): draw a text card instead (§12).
  /// How to detect it is still open (§22-3); these patterns cover the stock
  /// images seen so far.
  bool get hasDefaultCover =>
      cover.isEmpty ||
      cover.contains('/common/images/') ||
      cover.contains('novel-cover-default') ||
      cover.contains('/novel_thumb');

  /// See [Illust.isUnavailable].
  bool get isUnavailable => !isVisible || isPlaceholderImage(cover);

  /// About 500 characters a minute for Japanese / Chinese text.
  int get minutes => readingTime != null
      ? (readingTime! / 60).ceil()
      : (textLength / 500).ceil();

  factory Novel.fromJson(Map<String, dynamic> j) {
    final urls = j['image_urls'] as Map? ?? const {};
    final series = j['series'];
    return Novel(
      id: _int(j['id']),
      title: j['title'] as String? ?? '',
      caption: j['caption'] as String? ?? '',
      isOriginal: j['is_original'] as bool? ?? false,
      cover:
          urls['large'] as String? ??
          urls['medium'] as String? ??
          urls['square_medium'] as String? ??
          '',
      createDate:
          DateTime.tryParse(j['create_date'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      tags: [
        for (final t in (j['tags'] as List?) ?? const [])
          Tag.fromJson(t as Map<String, dynamic>),
      ],
      pageCount: _int(j['page_count'], 1),
      textLength: _int(j['text_length']),
      author: Author.fromJson(j['user'] as Map<String, dynamic>),
      seriesId: series is Map && series['id'] != null
          ? _int(series['id'])
          : null,
      seriesTitle: series is Map ? series['title'] as String? : null,
      isBookmarked: j['is_bookmarked'] as bool? ?? false,
      totalBookmarks: j['total_bookmarks'] as int?,
      totalView: j['total_view'] as int?,
      totalComments: j['total_comments'] as int?,
      isAi: j['novel_ai_type'] == 2,
      xRestrict: _int(j['x_restrict']),
      isVisible: j['visible'] as bool? ?? true,
    );
  }

  Novel copyWith({bool? isBookmarked, int? totalBookmarks, Author? author}) =>
      Novel(
        id: id,
        title: title,
        caption: caption,
        isOriginal: isOriginal,
        cover: cover,
        createDate: createDate,
        tags: tags,
        pageCount: pageCount,
        textLength: textLength,
        author: author ?? this.author,
        seriesId: seriesId,
        seriesTitle: seriesTitle,
        isBookmarked: isBookmarked ?? this.isBookmarked,
        totalBookmarks: totalBookmarks ?? this.totalBookmarks,
        totalView: totalView,
        totalComments: totalComments,
        isAi: isAi,
        xRestrict: xRestrict,
        readingTime: readingTime,
        isVisible: isVisible,
      );
}

/// The body of a novel plus what the reading page needs around it.
class NovelText {
  final int novelId;

  /// Raw Pixiv markup (`[newpage]`, `[chapter:]`, `[[rb:]]`, …).
  final String text;

  /// `[uploadedimage:id]` → URL.
  final Map<String, String> images;

  /// `[pixivimage:id]` or `[pixivimage:id-page]` → URL.
  final Map<String, String> illusts;

  final int? prevId;
  final int? nextId;
  final String? nextTitle;

  const NovelText({
    required this.novelId,
    required this.text,
    this.images = const {},
    this.illusts = const {},
    this.prevId,
    this.nextId,
    this.nextTitle,
  });
}

class Comment {
  final int id;
  final String text;
  final DateTime date;
  final Author author;
  final String? stampUrl;
  final bool hasReplies;

  const Comment({
    required this.id,
    required this.text,
    required this.date,
    required this.author,
    this.stampUrl,
    this.hasReplies = false,
  });

  factory Comment.fromJson(Map<String, dynamic> j) => Comment(
    id: _int(j['id']),
    text: j['comment'] as String? ?? '',
    date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
    author: Author.fromJson(j['user'] as Map<String, dynamic>),
    stampUrl: (j['stamp'] as Map?)?['stamp_url'] as String?,
    hasReplies: j['has_replies'] as bool? ?? false,
  );
}

class UserDetail {
  final Author author;
  final String comment;
  final String background;
  final int totalFollowUsers;
  final int totalIllusts;
  final int totalManga;
  final int totalNovels;
  final int totalBookmarks;
  final String webpage;
  final String twitter;

  const UserDetail({
    required this.author,
    this.comment = '',
    this.background = '',
    this.totalFollowUsers = 0,
    this.totalIllusts = 0,
    this.totalManga = 0,
    this.totalNovels = 0,
    this.totalBookmarks = 0,
    this.webpage = '',
    this.twitter = '',
  });

  factory UserDetail.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>;
    final profile = j['profile'] as Map? ?? const {};
    return UserDetail(
      author: Author.fromJson(user),
      comment: user['comment'] as String? ?? '',
      background: profile['background_image_url'] as String? ?? '',
      totalFollowUsers: _int(profile['total_follow_users']),
      totalIllusts: _int(profile['total_illusts']),
      totalManga: _int(profile['total_manga']),
      totalNovels: _int(profile['total_novels']),
      totalBookmarks: _int(profile['total_illust_bookmarks_public']),
      webpage: profile['webpage'] as String? ?? '',
      twitter: profile['twitter_url'] as String? ?? '',
    );
  }
}

class TagSuggestion {
  final String name;
  final String? translatedName;

  const TagSuggestion(this.name, [this.translatedName]);
}

class Account {
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final int userId;
  final String name;
  final String account;
  final String avatar;
  final bool isPremium;

  const Account({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.userId,
    required this.name,
    this.account = '',
    this.avatar = '',
    this.isPremium = false,
  });

  /// From the /auth/token response.
  factory Account.fromTokenJson(Map<String, dynamic> j) {
    final user = j['user'] as Map? ?? const {};
    return Account(
      accessToken: j['access_token'] as String,
      refreshToken: j['refresh_token'] as String,
      expiresAt: DateTime.now().add(
        Duration(seconds: _int(j['expires_in'], 3600)),
      ),
      userId: _int(user['id']),
      name: user['name'] as String? ?? '',
      account: user['account'] as String? ?? '',
      avatar:
          (user['profile_image_urls'] as Map?)?['px_170x170'] as String? ??
          (user['profile_image_urls'] as Map?)?['px_50x50'] as String? ??
          '',
      isPremium: user['is_premium'] as bool? ?? false,
    );
  }

  /// Local storage form. No e-mail address is kept.
  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_at': expiresAt.toIso8601String(),
    'user_id': userId,
    'name': name,
    'account': account,
    'avatar': avatar,
    'is_premium': isPremium,
  };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    accessToken: j['access_token'] as String,
    refreshToken: j['refresh_token'] as String,
    expiresAt:
        DateTime.tryParse(j['expires_at'] as String? ?? '') ?? DateTime.now(),
    userId: _int(j['user_id']),
    name: j['name'] as String? ?? '',
    account: j['account'] as String? ?? '',
    avatar: j['avatar'] as String? ?? '',
    isPremium: j['is_premium'] as bool? ?? false,
  );
}

/// One page of a list plus the cursor for the next one.
class PageOf<T> {
  final List<T> items;

  /// Opaque: a next_url for the app API, a page number for the web source.
  /// Null when there is nothing more.
  final String? next;

  const PageOf(this.items, [this.next]);
}

/// A manga series as Pixiv describes it.
class IllustSeries {
  const IllustSeries({
    required this.id,
    this.title = '',
    this.caption = '',
    this.cover = '',
    this.total = 0,
    this.author,
  });

  final int id;
  final String title;
  final String caption;
  final String cover;

  /// How many episodes it has.
  final int total;
  final Author? author;

  factory IllustSeries.fromAppJson(Map j) {
    final user = j['user'];
    return IllustSeries(
      id: _int(j['id']),
      title: j['title'] as String? ?? '',
      caption: j['caption'] as String? ?? '',
      cover: (j['cover_image_urls'] as Map?)?['medium'] as String? ?? '',
      total: _int(j['series_work_count']),
      author: user is Map<String, dynamic> ? Author.fromJson(user) : null,
    );
  }
}

/// One page of a series' episodes, newest first.
class IllustSeriesPage {
  const IllustSeriesPage({
    required this.series,
    required this.items,
    this.orders,
    this.first,
    this.next,
  });

  final IllustSeries series;
  final List<Illust> items;

  /// Which episode each of [items] is (from 1); null when Pixiv doesn't say
  /// and the list has no gaps, so counting down from the total works.
  final List<int>? orders;

  /// Episode 1.
  final Illust? first;
  final String? next;

  /// `/v1/illust/series`.
  factory IllustSeriesPage.fromAppJson(Map<String, dynamic> j) {
    final first = j['illust_series_first_illust'];
    return IllustSeriesPage(
      series: IllustSeries.fromAppJson(
        j['illust_series_detail'] as Map? ?? const {},
      ),
      items: [
        for (final e in (j['illusts'] as List?) ?? const [])
          Illust.fromJson(e as Map<String, dynamic>),
      ],
      first: first is Map<String, dynamic> ? Illust.fromJson(first) : null,
      next: j['next_url'] as String?,
    );
  }
}

/// Where a work is in its series, and the episodes either side.
class SeriesNeighbours {
  const SeriesNeighbours({this.order, this.total, this.prev, this.next});

  /// Which episode it is, from 1.
  final int? order;
  final int? total;
  final Illust? prev;
  final Illust? next;

  /// `/v1/illust-series/illust`.
  factory SeriesNeighbours.fromAppJson(Map<String, dynamic> j) {
    final c = j['illust_series_context'] as Map? ?? const {};
    Illust? work(Object? w) =>
        w is Map<String, dynamic> && w['id'] != null ? Illust.fromJson(w) : null;
    final order = _int(c['content_order']);
    final total = _int(
      (j['illust_series_detail'] as Map?)?['series_work_count'],
    );
    return SeriesNeighbours(
      order: order > 0 ? order : null,
      total: total > 0 ? total : null,
      prev: work(c['prev']),
      next: work(c['next']),
    );
  }
}

/// Something a feed can show: an illust/manga or a novel.
sealed class Work {
  const Work();
  int get id;
  DateTime get date;
}

class IllustWork extends Work {
  final Illust illust;
  const IllustWork(this.illust);
  @override
  int get id => illust.id;
  @override
  DateTime get date => illust.createDate;
}

class NovelWork extends Work {
  final Novel novel;
  const NovelWork(this.novel);
  @override
  int get id => novel.id;
  @override
  DateTime get date => novel.createDate;
}

int _int(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int parseInt(Object? v, [int fallback = 0]) => _int(v, fallback);

/// One frame of an ugoira: its file name inside the zip and how long it
/// stays on screen, in milliseconds.
class UgoiraFrame {
  final String file;
  final int delay;
  const UgoiraFrame(this.file, this.delay);
}

/// What an ugoira needs to play: the zip of frames and each frame's delay.
class UgoiraMeta {
  /// Frames fitted into 600×600.
  final String zip;

  /// Frames at the uploaded size (up to 1920×1080); null when unknown.
  final String? zipLarge;

  final List<UgoiraFrame> frames;

  const UgoiraMeta({required this.zip, this.zipLarge, required this.frames});

  /// `/v1/ugoira/metadata`. The app API only lists the 600×600 zip; the
  /// uploaded size sits next to it under the same name.
  factory UgoiraMeta.fromAppJson(Map<String, dynamic> j) {
    final m = (j['ugoira_metadata'] as Map?) ?? const {};
    final zip = ((m['zip_urls'] as Map?)?['medium'] as String?) ?? '';
    return UgoiraMeta(
      zip: zip,
      zipLarge: zip.contains('ugoira600x600')
          ? zip.replaceFirst('ugoira600x600', 'ugoira1920x1080')
          : null,
      frames: _ugoiraFrames(m['frames']),
    );
  }

  /// The web's `/ajax/illust/{id}/ugoira_meta` body.
  factory UgoiraMeta.fromWebJson(Map j) {
    final src = j['src'] as String? ?? '';
    final original = j['originalSrc'] as String?;
    return UgoiraMeta(
      zip: src.isNotEmpty ? src : (original ?? ''),
      zipLarge: (original == null || original.isEmpty || original == src)
          ? null
          : original,
      frames: _ugoiraFrames(j['frames']),
    );
  }
}

List<UgoiraFrame> _ugoiraFrames(Object? list) => [
  for (final f in (list as List?) ?? const [])
    if (f is Map) UgoiraFrame(f['file'] as String? ?? '', _int(f['delay'])),
];
