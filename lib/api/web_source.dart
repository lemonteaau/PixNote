import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'direct.dart';
import 'models.dart';
import 'source.dart';
import '../l10n/l10n.dart';

/// Signed-out preview: Pixiv's public web endpoints (www.pixiv.net/ajax,
/// ranking.php). Enough to browse and feel the app before logging in. No
/// R-18, no bookmarks, follows or comments; "recommended" is the daily
/// ranking.
class WebPreviewSource implements PixivSource {
  WebPreviewSource({this.language = 'zh'});

  final String language;

  @override
  bool get isPreview => true;

  late final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: 'https://www.pixiv.net',
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: {
              'Referer': 'https://www.pixiv.net/',
              'User-Agent':
                  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
                  'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15',
              'Accept-Language': language,
            },
            validateStatus: (_) => true,
          ),
        )
        ..httpClientAdapter = PixivAdapter()
        ..transformer = BackgroundTransformer();

  Future<dynamic> _ajax(String path, [Map<String, dynamic>? q]) async {
    final res = await _dio.get<dynamic>(path, queryParameters: q);
    final data = res.data;
    if (res.statusCode != 200 || data is! Map) {
      throw ApiError(l10n.loadFailedCode('${res.statusCode}'));
    }
    if (data['error'] == true) {
      throw ApiError(
        (data['message'] as String?)?.isNotEmpty == true
            ? data['message'] as String
            : l10n.loadFailed,
      );
    }
    return data.containsKey('body') ? data['body'] : data;
  }

  // ---- illusts ----

  Future<PageOf<Illust>> _ranking(
    String mode,
    String content,
    String? next,
  ) async {
    final p = int.tryParse(next ?? '1') ?? 1;
    final j = await _ajax('/ranking.php', {
      'mode': mode,
      'content': content,
      'format': 'json',
      'p': p,
    }) as Map;
    final items = [
      for (final c in (j['contents'] as List?) ?? const [])
        if (_viewable(c as Map)) _fromRanking(c),
    ];
    final hasNext = j['next'] != false && j['next'] != null;
    return PageOf(items, hasNext ? '${p + 1}' : null);
  }

  /// The signed-out preview shows general works only: no placeholders
  /// ("この作品は表示できません"), no R-18, nothing pixiv marks sensitive.
  /// Signed in, the app API applies the account's own settings instead.
  static bool _viewable(Map c) {
    final url = c['url'];
    if (url is! String ||
        url.isEmpty ||
        url.contains('/common/images/limit_')) {
      return false;
    }
    if (parseInt(c['xRestrict']) > 0 || parseInt(c['sl']) >= 4) return false;
    final ct = c['illust_content_type'];
    if (ct is Map && parseInt(ct['sexual']) > 0) return false;
    return true;
  }

  static bool _novelViewable(Map c) =>
      parseInt(c['xRestrict']) == 0 &&
      !'${c['url'] ?? ''}'.contains('/common/images/limit_');

  Illust _fromRanking(Map c) {
    final url = c['url'] as String? ?? '';
    final type = switch ('${c['illust_type']}') {
      '1' => WorkType.manga,
      '2' => WorkType.ugoira,
      _ => WorkType.illust,
    };
    final w = parseInt(c['width']);
    final h = parseInt(c['height']);
    return Illust(
      id: parseInt(c['illust_id']),
      title: c['title'] as String? ?? '',
      type: type,
      pages: [
        ImageUrls(
          thumb: cardThumb(url),
          regular: regularFrom(url),
          width: w,
          height: h,
        ),
      ],
      author: Author(
        id: parseInt(c['user_id']),
        name: c['user_name'] as String? ?? '',
        avatar: c['profile_img'] as String? ?? '',
      ),
      tags: [for (final t in (c['tags'] as List?) ?? const []) Tag('$t')],
      createDate: DateTime.fromMillisecondsSinceEpoch(
        parseInt(c['illust_upload_timestamp']) * 1000,
      ),
      pageCount: parseInt(c['illust_page_count'], 1),
      width: w,
      height: h,
      totalView: c['view_count'] as int?,
      isComplete: false,
    );
  }

  /// Items from /ajax search, related and profile lists.
  Illust _fromAjaxItem(Map c) {
    final url = c['url'] as String? ?? '';
    final w = parseInt(c['width']);
    final h = parseInt(c['height']);
    return Illust(
      id: parseInt(c['id']),
      title: c['title'] as String? ?? '',
      type: switch (parseInt(c['illustType'])) {
        1 => WorkType.manga,
        2 => WorkType.ugoira,
        _ => WorkType.illust,
      },
      pages: [
        ImageUrls(
          thumb: cardThumb(url),
          regular: regularFrom(url),
          width: w,
          height: h,
        ),
      ],
      author: Author(
        id: parseInt(c['userId']),
        name: c['userName'] as String? ?? '',
        avatar: c['profileImageUrl'] as String? ?? '',
      ),
      tags: [for (final t in (c['tags'] as List?) ?? const []) Tag('$t')],
      createDate:
          DateTime.tryParse(c['createDate'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pageCount: parseInt(c['pageCount'], 1),
      width: w,
      height: h,
      isAi: c['aiType'] == 2,
      xRestrict: parseInt(c['xRestrict']),
      isComplete: false,
    );
  }

  @override
  Future<PageOf<Illust>> illusts(IllustChannel channel, {String? next}) =>
      switch (channel) {
        IllustChannel.recommend => _ranking('daily', 'illust', next),
        IllustChannel.manga => _ranking('daily', 'manga', next),
        IllustChannel.ranking => _ranking('weekly', 'all', next),
        IllustChannel.newest => _ranking('rookie', 'illust', next),
      };

  @override
  Future<Illust> illustDetail(Illust partial) async {
    final results = await Future.wait([
      _ajax('/ajax/illust/${partial.id}'),
      _ajax('/ajax/illust/${partial.id}/pages'),
    ]);
    final b = results[0] as Map;
    final pagesJson = results[1] as List;
    final pages = [
      for (final p in pagesJson)
        ImageUrls(
          thumb:
              (p['urls'] as Map)['small'] as String? ??
              (p['urls'] as Map)['regular'] as String,
          regular: (p['urls'] as Map)['regular'] as String,
          original: (p['urls'] as Map)['original'] as String? ?? '',
          width: parseInt(p['width']),
          height: parseInt(p['height']),
        ),
    ];
    // Keep the card's thumbnail as the first page's thumb so the Hero and
    // the page under it share one cached image (§7).
    if (pages.isNotEmpty && partial.pages.isNotEmpty) {
      final first = pages.first;
      pages[0] = ImageUrls(
        thumb: partial.pages.first.thumb,
        regular: first.regular,
        original: first.original,
        width: first.width,
        height: first.height,
      );
    }
    final tagList = ((b['tags'] as Map?)?['tags'] as List?) ?? const [];
    final series = b['seriesNavData'];
    return partial
        .copyWith(
          pages: pages.isEmpty ? partial.pages : pages,
          caption: b['description'] as String? ?? '',
          tags: [
            for (final t in tagList)
              Tag(
                (t as Map)['tag'] as String? ?? '',
                ((t['translation'] as Map?)?['en']) as String?,
              ),
          ],
          totalView: b['viewCount'] as int?,
          totalComments: b['commentCount'] as int?,
          createDate: DateTime.tryParse(b['createDate'] as String? ?? ''),
          seriesId: series is Map ? parseInt(series['seriesId']) : null,
          seriesTitle: series is Map ? series['title'] as String? : null,
          isComplete: true,
        )
        .copyWithBookmarks(b['bookmarkCount'] as int?);
  }

  @override
  Future<PageOf<Illust>> relatedIllusts(int id, {String? next}) async {
    if (next != null) return const PageOf([]);
    final b =
        await _ajax('/ajax/illust/$id/recommend/init', {'limit': 30}) as Map;
    return PageOf([
      for (final c in (b['illusts'] as List?) ?? const [])
        if (_viewable(c as Map)) _fromAjaxItem(c),
    ]);
  }

  static const _seriesPageSize = 12;

  @override
  Future<IllustSeriesPage> illustSeries(int seriesId, {String? next}) async {
    final p = int.tryParse(next ?? '1') ?? 1;
    final b = await _ajax('/ajax/series/$seriesId', {
      'p': p,
      'lang': language,
    }) as Map;
    final page = parseSeries(seriesId, p, b);
    if (page.next == null || p > 1) return page;
    // The list is newest first; where it starts is only named.
    Illust? first;
    for (final s in (b['illustSeries'] as List?) ?? const []) {
      if (parseInt((s as Map)['id']) == seriesId) {
        first = await _card(s['firstIllustId']);
      }
    }
    return IllustSeriesPage(
      series: page.series,
      items: page.items,
      orders: page.orders,
      first: first,
      next: page.next,
    );
  }

  /// Work [id] as far as a card needs it; null when a guest can't see it.
  Future<Illust?> _card(Object? id) async {
    if (id == null) return null;
    try {
      final j = await _ajax('/ajax/illust/$id') as Map;
      return _viewable({...j, 'url': (j['urls'] as Map?)?['small']})
          ? _fromDetail(j)
          : null;
    } catch (_) {
      return null;
    }
  }

  /// The body of `/ajax/series/{id}`: the page's works by id, next to every
  /// other work the site's page shows.
  @visibleForTesting
  IllustSeriesPage parseSeries(int seriesId, int p, Map b) {
    final page = b['page'] as Map? ?? const {};
    final works = {
      for (final w
          in ((b['thumbnails'] as Map?)?['illust'] as List?) ?? const [])
        '${(w as Map)['id']}': w,
    };
    Map? info;
    for (final s in (b['illustSeries'] as List?) ?? const []) {
      if (parseInt((s as Map)['id']) == seriesId) info = s;
    }
    final list = (page['series'] as List?) ?? const [];
    final items = <Illust>[], orders = <int>[];
    for (final e in list) {
      final w = works['${(e as Map)['workId']}'];
      if (w == null || !_viewable(w)) continue;
      items.add(_fromAjaxItem(w));
      orders.add(parseInt(e['order']));
    }
    final total = parseInt(page['total']);
    return IllustSeriesPage(
      series: IllustSeries(
        id: seriesId,
        title: info?['title'] as String? ?? '',
        caption: info?['caption'] as String? ?? '',
        cover: info?['url'] as String? ?? '',
        total: total,
        author: items.isEmpty ? null : items.first.author,
      ),
      items: items,
      orders: orders,
      next: list.isNotEmpty && p * _seriesPageSize < total ? '${p + 1}' : null,
    );
  }

  @override
  Future<SeriesNeighbours> seriesNeighbours(int illustId) async {
    final b = await _ajax('/ajax/illust/$illustId') as Map;
    final nav = b['seriesNavData'];
    if (nav is! Map) return const SeriesNeighbours();
    // The site only names them.
    Future<Illust?> work(Object? w) => _card(w is Map ? w['id'] : null);
    final (prev, next) = await (work(nav['prev']), work(nav['next'])).wait;
    final order = parseInt(nav['order']);
    return SeriesNeighbours(
      order: order > 0 ? order : null,
      prev: prev,
      next: next,
    );
  }

  /// A card's worth of `/ajax/illust/{id}`.
  Illust _fromDetail(Map b) {
    final urls = b['urls'] as Map? ?? const {};
    final series = b['seriesNavData'];
    return Illust(
      id: parseInt(b['id']),
      title: b['title'] as String? ?? '',
      type: switch (parseInt(b['illustType'])) {
        1 => WorkType.manga,
        2 => WorkType.ugoira,
        _ => WorkType.illust,
      },
      pages: [
        ImageUrls(
          thumb: urls['small'] as String? ?? '',
          regular: urls['regular'] as String? ?? '',
          original: urls['original'] as String? ?? '',
          width: parseInt(b['width']),
          height: parseInt(b['height']),
        ),
      ],
      author: Author(
        id: parseInt(b['userId']),
        name: b['userName'] as String? ?? '',
      ),
      createDate:
          DateTime.tryParse(b['createDate'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      pageCount: parseInt(b['pageCount'], 1),
      width: parseInt(b['width']),
      height: parseInt(b['height']),
      isAi: b['aiType'] == 2,
      xRestrict: parseInt(b['xRestrict']),
      seriesId: series is Map ? parseInt(series['seriesId']) : null,
      seriesTitle: series is Map ? series['title'] as String? : null,
      isComplete: false,
    );
  }

  // ---- novels ----

  Map? _novelTop;
  DateTime? _novelTopAt;

  Future<Map> _top() async {
    if (_novelTop != null &&
        DateTime.now().difference(_novelTopAt!) < const Duration(minutes: 5)) {
      return _novelTop!;
    }
    final b = await _ajax('/ajax/top/novel', {
      'mode': 'all',
      'lang': language,
    }) as Map;
    _novelTopAt = DateTime.now();
    return _novelTop = b;
  }

  Novel _fromNovelItem(Map c) => Novel(
    id: parseInt(c['id']),
    title: c['title'] as String? ?? '',
    caption: c['description'] as String? ?? '',
    isOriginal: c['isOriginal'] as bool? ?? false,
    cover: c['url'] as String? ?? '',
    createDate:
        DateTime.tryParse(c['createDate'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    tags: [for (final t in (c['tags'] as List?) ?? const []) Tag('$t')],
    textLength: parseInt(c['textCount']),
    author: Author(
      id: parseInt(c['userId']),
      name: c['userName'] as String? ?? '',
      avatar: c['profileImageUrl'] as String? ?? '',
    ),
    seriesId: c['seriesId'] == null ? null : parseInt(c['seriesId']),
    seriesTitle: c['seriesTitle'] as String?,
    totalBookmarks: c['bookmarkCount'] as int?,
    isAi: c['aiType'] == 2,
    xRestrict: parseInt(c['xRestrict']),
    readingTime: c['readingTime'] as int?,
  );

  @override
  Future<PageOf<Novel>> novels(NovelChannel channel, {String? next}) async {
    if (next != null) return const PageOf([]);
    final top = await _top();
    final thumbs = {
      for (final c
          in ((top['thumbnails'] as Map)['novel'] as List?) ?? const [])
        '${(c as Map)['id']}': c,
    };
    final page = top['page'] as Map;
    List<String> ids;
    switch (channel) {
      case NovelChannel.recommend:
        ids = [
          for (final i
              in ((page['recommend'] as Map?)?['ids'] as List?) ?? const [])
            '$i',
        ];
        // Fill with everything else the page came with.
        ids = [...ids, ...thumbs.keys.where((k) => !ids.contains(k))];
      case NovelChannel.ranking:
        ids = [
          for (final i
              in ((page['ranking'] as Map?)?['items'] as List?) ?? const [])
            '${(i as Map)['id']}',
        ];
      case NovelChannel.newest:
        ids = [for (final i in (page['newNovels'] as List?) ?? const []) '$i'];
    }
    return PageOf([
      for (final id in ids)
        if (thumbs[id] is Map && _novelViewable(thumbs[id] as Map))
          _fromNovelItem(thumbs[id] as Map),
    ]);
  }

  @override
  Future<Novel> novelDetail(int id) async {
    final b = await _ajax('/ajax/novel/$id') as Map;
    return _novelFromDetail(b);
  }

  Novel _novelFromDetail(Map b) {
    final tagList = ((b['tags'] as Map?)?['tags'] as List?) ?? const [];
    final series = b['seriesNavData'] as Map?;
    return Novel(
      id: parseInt(b['id']),
      title: b['title'] as String? ?? '',
      caption: b['description'] as String? ?? '',
      isOriginal: b['isOriginal'] as bool? ?? false,
      cover: b['coverUrl'] as String? ?? '',
      createDate:
          DateTime.tryParse(b['createDate'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      tags: [
        for (final t in tagList)
          Tag(
            (t as Map)['tag'] as String? ?? '',
            (t['translation'] as Map?)?['en'] as String?,
          ),
      ],
      pageCount: parseInt(b['pageCount'], 1),
      textLength: parseInt(b['characterCount']),
      author: Author(
        id: parseInt(b['userId']),
        name: b['userName'] as String? ?? '',
      ),
      seriesId: series == null ? null : parseInt(series['seriesId']),
      seriesTitle: series?['title'] as String?,
      totalBookmarks: b['bookmarkCount'] as int?,
      totalView: b['viewCount'] as int?,
      totalComments: b['commentCount'] as int?,
      isAi: b['aiType'] == 2,
      xRestrict: parseInt(b['xRestrict']),
      readingTime: b['readingTime'] as int?,
    );
  }

  @override
  Future<NovelText> novelText(int id) async {
    final b = await _ajax('/ajax/novel/$id') as Map;
    final images = <String, String>{};
    final embedded = b['textEmbeddedImages'];
    if (embedded is Map) {
      embedded.forEach((k, v) {
        final urls = v is Map ? v['urls'] : null;
        if (urls is Map) {
          final u = urls['1200x1200'] ?? urls['original'] ?? urls['480mw'];
          if (u is String) images['$k'] = u;
        }
      });
    }
    final text = b['content'] as String? ?? '';
    final series = b['seriesNavData'] as Map?;
    final next = series?['next'] as Map?;
    final prev = series?['prev'] as Map?;
    return NovelText(
      novelId: id,
      text: text,
      images: images,
      illusts: await _insertedIllusts(id, text),
      nextId: next == null ? null : parseInt(next['id']),
      nextTitle: next?['title'] as String?,
      prevId: prev == null ? null : parseInt(prev['id']),
    );
  }

  /// `[pixivimage:id]` / `[pixivimage:id-page]` URLs, keyed as the tags
  /// write them. /ajax/novel doesn't carry them; pixiv.net's reader asks
  /// insert_illusts, which answers signed out too. Missing or hidden works
  /// (R-18 while signed out) are left out and show as unavailable.
  Future<Map<String, String>> _insertedIllusts(int id, String text) async {
    final keys = <String, String>{}; // "id-page" → key in the text
    for (final m in _pixivImage.allMatches(text)) {
      keys['${m[1]}-${m[2] ?? 1}'] = m[2] == null ? m[1]! : '${m[1]}-${m[2]}';
    }
    if (keys.isEmpty) return const {};
    final out = <String, String>{};
    final ids = keys.keys.toList();
    try {
      for (var i = 0; i < ids.length; i += 50) {
        final b = await _ajax('/ajax/novel/$id/insert_illusts', {
          'id[]': ids.sublist(i, math.min(i + 50, ids.length)),
        });
        if (b is! Map) continue;
        b.forEach((k, v) {
          final key = keys['$k'];
          final ill = v is Map && v['visible'] == true ? v['illust'] : null;
          final urls = ill is Map ? ill['images'] : null;
          final u = urls is Map
              ? urls['medium'] ?? urls['original'] ?? urls['small']
              : null;
          if (key != null && u is String) out[key] = u;
        });
      }
    } catch (_) {
      // Illustrations are optional; the text still opens.
    }
    return out;
  }

  final Map<int, Author> _seriesAuthors = {};

  /// Who writes novel series [id]: its list of chapters only has their id.
  /// Null when that can't be had; the chapters still show.
  Future<Author?> _seriesAuthor(int id) async {
    final known = _seriesAuthors[id];
    if (known != null) return known;
    try {
      final b = await _ajax('/ajax/novel/series/$id') as Map;
      return _seriesAuthors[id] = Author(
        id: parseInt(b['userId']),
        name: b['userName'] as String? ?? '',
        avatar: b['profileImageUrl'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  /// A chapter list's covers are 150 px thumbnails; cards everywhere else
  /// (and the page a chapter opens) use this size.
  static String _cardCover(String url) => url.replaceFirst(
    RegExp(r'/c/[^/]+/novel-cover-master/'),
    '/c/600x600/novel-cover-master/',
  );

  @override
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next}) async {
    final offset = int.tryParse(next ?? '0') ?? 0;
    // Never fails, so a failure of the list itself reaches the caller as is.
    final who = _seriesAuthor(seriesId);
    final b = await _ajax('/ajax/novel/series_content/$seriesId', {
      'limit': _pageSize,
      'last_order': offset,
      'order_by': 'asc',
    }) as Map;
    final author = await who;
    final list = (b['page'] as Map?)?['seriesContents'] as List? ?? const [];
    final items = [
      for (final c in list)
        // Chapters a guest may not see come as just an id, without a title.
        if (c is Map && c['title'] != null && _novelViewable(c))
          Novel(
            id: parseInt(c['id']),
            title: c['title'] as String? ?? '',
            cover: _cardCover(c['url'] as String? ?? ''),
            createDate: DateTime.fromMillisecondsSinceEpoch(
              parseInt(c['uploadTimestamp']) * 1000,
            ),
            textLength: parseInt(c['textLength']),
            author: author ?? Author(id: parseInt(c['userId']), name: ''),
            seriesId: seriesId,
            totalBookmarks: c['bookmarkCount'] as int?,
            isAi: c['aiType'] == 2,
            xRestrict: parseInt(c['xRestrict']),
            readingTime: c['readingTime'] as int?,
          ),
    ];
    final end = offset + list.length;
    return PageOf(items, list.length < _pageSize ? null : '$end');
  }

  // ---- users ----

  @override
  Future<UserDetail> user(int id) async {
    final b = await _ajax('/ajax/user/$id', {'full': 1}) as Map;
    final all = await _ajax('/ajax/user/$id/profile/all') as Map;
    int count(Object? m) => m is Map ? m.length : 0;
    return UserDetail(
      author: Author(
        id: id,
        name: b['name'] as String? ?? '',
        avatar: b['imageBig'] as String? ?? b['image'] as String? ?? '',
        isFollowed: b['isFollowed'] as bool? ?? false,
      ),
      comment: b['comment'] as String? ?? '',
      background: (b['background'] as Map?)?['url'] as String? ?? '',
      totalFollowUsers: parseInt(b['following']),
      totalIllusts: count(all['illusts']),
      totalManga: count(all['manga']),
      totalNovels: count(all['novels']),
      webpage: b['webpage'] as String? ?? '',
    );
  }

  final _profileIds = <int, Map>{};

  Future<Map> _profile(int id) async =>
      _profileIds[id] ??= await _ajax('/ajax/user/$id/profile/all') as Map;

  static const _pageSize = 30;

  @override
  Future<PageOf<Illust>> userIllusts(
    int id, {
    WorkType type = WorkType.illust,
    String? next,
  }) async {
    final all = await _profile(id);
    final m = all[type == WorkType.manga ? 'manga' : 'illusts'];
    final ids = m is Map ? (m.keys.map((k) => '$k').toList()) : <String>[];
    ids.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
    final offset = int.tryParse(next ?? '0') ?? 0;
    final slice = ids.skip(offset).take(_pageSize).toList();
    if (slice.isEmpty) return const PageOf([]);
    final b = await _ajax('/ajax/user/$id/profile/illusts', {
      'ids[]': slice,
      'work_category': 'illustManga',
      'is_first_page': offset == 0 ? 1 : 0,
    }) as Map;
    final works = b['works'] as Map? ?? const {};
    final items = [
      for (final s in slice)
        if (works[s] is Map && _viewable(works[s] as Map))
          _fromAjaxItem(works[s] as Map),
    ];
    final end = offset + slice.length;
    return PageOf(items, end < ids.length ? '$end' : null);
  }

  @override
  Future<PageOf<Novel>> userNovels(int id, {String? next}) async {
    final all = await _profile(id);
    final m = all['novels'];
    final ids = m is Map ? (m.keys.map((k) => '$k').toList()) : <String>[];
    ids.sort((a, b) => int.parse(b).compareTo(int.parse(a)));
    final offset = int.tryParse(next ?? '0') ?? 0;
    final slice = ids.skip(offset).take(_pageSize).toList();
    if (slice.isEmpty) return const PageOf([]);
    final b =
        await _ajax('/ajax/user/$id/profile/novels', {'ids[]': slice}) as Map;
    final works = b['works'] as Map? ?? const {};
    final items = [
      for (final s in slice)
        if (works[s] is Map && _novelViewable(works[s] as Map))
          _fromNovelItem(works[s] as Map),
    ];
    final end = offset + slice.length;
    return PageOf(items, end < ids.length ? '$end' : null);
  }

  @override
  Future<PageOf<Illust>> userBookmarks(
    int id, {
    String? next,
    bool public = true,
  }) async {
    if (!public) throw const NeedLogin();
    final offset = int.tryParse(next ?? '0') ?? 0;
    final b = await _ajax('/ajax/user/$id/illusts/bookmarks', {
      'tag': '',
      'offset': offset,
      'limit': 48,
      'rest': 'show',
    }) as Map;
    final works = (b['works'] as List?) ?? const [];
    final items = [
      for (final c in works)
        if (c is Map && c['isMasked'] != true && _viewable(c)) _fromAjaxItem(c),
    ];
    final total = parseInt(b['total']);
    final end = offset + works.length;
    return PageOf(items, works.isNotEmpty && end < total ? '$end' : null);
  }

  // ---- things that need an account ----

  @override
  Future<PageOf<Novel>> userNovelBookmarks(
    int id, {
    String? next,
    bool public = true,
  }) => Future.error(const NeedLogin());

  @override
  Future<PageOf<Illust>> followIllusts({String? next}) =>
      Future.error(const NeedLogin());

  @override
  Future<PageOf<Novel>> followNovels({String? next}) =>
      Future.error(const NeedLogin());

  @override
  Future<PageOf<Comment>> illustComments(int id, {String? next}) =>
      _webComments('/ajax/illusts/comments/roots', {'illust_id': id}, next);

  @override
  Future<PageOf<Comment>> novelComments(int id, {String? next}) =>
      _webComments('/ajax/novels/comments/roots', {'novel_id': id}, next);

  @override
  Future<PageOf<Comment>> commentReplies(
    int commentId, {
    required bool novel,
    String? next,
  }) async {
    final page = int.tryParse(next ?? '1') ?? 1;
    final b = await _ajax(
      novel
          ? '/ajax/novels/comments/replies'
          : '/ajax/illusts/comments/replies',
      {'comment_id': commentId, 'page': page},
    ) as Map;
    final list = (b['comments'] as List?) ?? const [];
    // Oldest first, as the app API answers (and Xiaohongshu shows them).
    final items = _webCommentList(list)
      ..sort((a, b) => a.date.compareTo(b.date));
    return PageOf(items, b['hasNext'] == true ? '${page + 1}' : null);
  }

  Future<PageOf<Comment>> _webComments(
    String path,
    Map<String, dynamic> q,
    String? next,
  ) async {
    final offset = int.tryParse(next ?? '0') ?? 0;
    final b = await _ajax(path, {...q, 'offset': offset, 'limit': 30}) as Map;
    final list = (b['comments'] as List?) ?? const [];
    return PageOf(
      _webCommentList(list),
      b['hasNext'] == true ? '${offset + list.length}' : null,
    );
  }

  List<Comment> _webCommentList(List list) => [
    for (final c in list)
      Comment(
        id: parseInt((c as Map)['id']),
        text: c['comment'] as String? ?? '',
        date:
            DateTime.tryParse(
              (c['commentDate'] as String? ?? '').replaceFirst(' ', 'T'),
            ) ??
            DateTime.now(),
        author: Author(
          id: parseInt(c['userId']),
          name: c['userName'] as String? ?? '',
          avatar: c['img'] as String? ?? '',
        ),
        stampUrl: c['stampId'] != null
            ? 'https://s.pximg.net/common/images/stamp/generated-stamps/${c['stampId']}_s.jpg'
            : null,
        hasReplies: c['hasReplies'] as bool? ?? false,
      ),
  ];

  @override
  Future<void> setIllustBookmark(int id, bool on, {bool public = true}) =>
      Future.error(const NeedLogin());

  @override
  Future<void> setNovelBookmark(int id, bool on, {bool public = true}) =>
      Future.error(const NeedLogin());

  @override
  Future<void> setFollow(int userId, bool on, {bool public = true}) =>
      Future.error(const NeedLogin());

  // ---- search ----

  @override
  Future<List<TagSuggestion>> autocomplete(String word) async {
    final res = await _dio.get<dynamic>(
      '/rpc/cps.php',
      queryParameters: {'keyword': word, 'lang': language},
    );
    final data = res.data;
    if (data is! Map) return const [];
    return [
      for (final c in (data['candidates'] as List?) ?? const [])
        TagSuggestion(
          (c as Map)['tag_name'] as String? ?? '',
          c['tag_translation'] as String?,
        ),
    ];
  }

  @override
  Future<List<TagSuggestion>> trendingTags() async {
    final top = await _top();
    return [
      for (final t in ((top['page'] as Map)['tagList'] as List?) ?? const [])
        TagSuggestion(
          (t as Map)['tag'] as String? ?? '',
          t['translatedName'] as String?,
        ),
    ];
  }

  @override
  Future<PageOf<Illust>> searchIllusts(String word, {String? next}) async {
    final p = int.tryParse(next ?? '1') ?? 1;
    final b = await _ajax(
      '/ajax/search/artworks/${Uri.encodeComponent(word)}',
      {
        'word': word,
        'order': 'date_d',
        'mode': 'safe',
        'p': p,
        's_mode': 's_tag',
        'type': 'all',
        'lang': language,
        // The web's "hide AI-generated works" (Settings → 浏览).
        if (searchAiType == 1) 'ai_type': 1,
      },
    ) as Map;
    final m = b['illustManga'] as Map? ?? const {};
    final data = (m['data'] as List?) ?? const [];
    final items = [
      for (final c in data)
        if (c is Map && c['isAdContainer'] != true && _viewable(c))
          _fromAjaxItem(c),
    ];
    final lastPage = parseInt(m['lastPage'], 1);
    return PageOf(items, p < lastPage && data.isNotEmpty ? '${p + 1}' : null);
  }

  @override
  Future<PageOf<Novel>> searchNovels(String word, {String? next}) async {
    final p = int.tryParse(next ?? '1') ?? 1;
    final b = await _ajax('/ajax/search/novels/${Uri.encodeComponent(word)}', {
      'word': word,
      'order': 'date_d',
      'mode': 'safe',
      'p': p,
      's_mode': 's_tag',
      'lang': language,
      if (searchAiType == 1) 'ai_type': 1,
    }) as Map;
    final m = b['novel'] as Map? ?? const {};
    final data = (m['data'] as List?) ?? const [];
    final items = [
      for (final c in data)
        if (c is Map && _novelViewable(c)) _fromNovelItem(c),
    ];
    final lastPage = parseInt(m['lastPage'], 1);
    return PageOf(items, p < lastPage && data.isNotEmpty ? '${p + 1}' : null);
  }

  @override
  Future<UgoiraMeta> ugoiraMeta(int id) async => UgoiraMeta.fromWebJson(
    await _ajax('/ajax/illust/$id/ugoira_meta') as Map,
  );
}

final _sizedThumb = RegExp(
  r'/c/[^/]+/(?:custom-thumb|img-master)/img/(.+?)_p(\d+)_(?:custom|square|master)1200',
);

/// Any web thumbnail → the 480×960 aspect-preserving card thumbnail.
String cardThumb(String url) {
  final m = _sizedThumb.firstMatch(url);
  if (m == null) return url;
  return url.replaceRange(
    m.start,
    m.end,
    '/c/480x960/img-master/img/${m[1]}_p${m[2]}_master1200',
  );
}

/// Any web thumbnail → master1200 (1200 on the long side).
String regularFrom(String url) {
  final m = _sizedThumb.firstMatch(url);
  if (m == null) return url;
  return url.replaceRange(
    m.start,
    m.end,
    '/img-master/img/${m[1]}_p${m[2]}_master1200',
  );
}

extension on Illust {
  Illust copyWithBookmarks(int? n) =>
      n == null ? this : copyWith(totalBookmarks: n);
}

final _pixivImage = RegExp(r'\[pixivimage:(\d+)(?:-(\d+))?\]');
