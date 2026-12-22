import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import 'direct.dart';
import 'models.dart';
import 'source.dart';
import '../l10n/l10n.dart';

/// The Pixiv app API (app-api.pixiv.net) with PKCE login and token refresh.
///
/// From Pixes lib/network/network.dart, with
/// these Pixes bugs fixed: UTC X-Client-Time, single-flight refresh,
/// POST retried as POST, proactive refresh before expiry, no token logging.
class PixivAuth {
  static const hashSalt =
      '28c1fdd170a5204386cb1313c7077b34f83e4aaf4aa829ce78c231e05b0bae2c';
  static const baseUrl = 'https://app-api.pixiv.net';
  static const oauthUrl = 'https://oauth.secure.pixiv.net';
  static const clientId = 'MOBrBDS8blbauoSck0ZfDbtuzpyT';
  static const clientSecret = 'lsACyCD94FhDUtGTXi3QzcFE2uU1hqtDaKeqrdwj';
  static const redirectUri =
      'https://app-api.pixiv.net/web/v1/users/auth/pixiv/callback';
  static const userAgent = 'PixivAndroidApp/5.0.234 (Android 14.0; PixNote)';

  static Map<String, String> clientHeaders() {
    final now = DateTime.now().toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    final time =
        '${now.year}-${two(now.month)}-${two(now.day)}'
        'T${two(now.hour)}:${two(now.minute)}:${two(now.second)}+00:00';
    final hash = md5.convert(utf8.encode(time + hashSalt)).toString();
    return {
      'X-Client-Time': time,
      'X-Client-Hash': hash,
      'User-Agent': userAgent,
      'App-OS': 'android',
      'App-OS-Version': '14.0',
    };
  }

  /// A fresh PKCE pair: the verifier to keep, the URL to open.
  static ({String verifier, String url}) loginRequest() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final rnd = Random.secure();
    final verifier = List.generate(
      128,
      (_) => chars[rnd.nextInt(chars.length)],
    ).join();
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    return (
      verifier: verifier,
      url:
          '$baseUrl/web/v1/login?code_challenge=$challenge'
          '&code_challenge_method=S256&client=pixiv-android',
    );
  }

  static final _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = PixivAdapter();

  static Future<Account> exchangeCode(String code, String verifier) => _token({
    'client_id': clientId,
    'client_secret': clientSecret,
    'code': code,
    'code_verifier': verifier,
    'grant_type': 'authorization_code',
    'include_policy': 'true',
    'redirect_uri': redirectUri,
  });

  static Future<Account> refresh(String refreshToken) => _token({
    'client_id': clientId,
    'client_secret': clientSecret,
    'grant_type': 'refresh_token',
    'refresh_token': refreshToken,
    'include_policy': 'true',
  });

  static Future<Account> _token(Map<String, String> form) async {
    final res = await _dio.post<String>(
      '$oauthUrl/auth/token',
      data: form,
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: clientHeaders(),
        responseType: ResponseType.plain,
      ),
    );
    if (res.statusCode != 200) {
      final body = res.data ?? '';
      if (body.contains('invalid_grant') || body.contains('Invalid refresh')) {
        throw ApiError(l10n.sessionExpired);
      }
      throw ApiError(l10n.loginFailedCode('${res.statusCode}'));
    }
    final j = jsonDecode(res.data!) as Map<String, dynamic>;
    return Account.fromTokenJson((j['response'] as Map<String, dynamic>?) ?? j);
  }
}

class AppApiSource implements PixivSource {
  AppApiSource({
    required Account account,
    required this.onAccountChanged,
    required this.onSignedOut,
    this.language = 'zh-CN',
  }) : _account = account; // ignore: prefer_initializing_formals

  Account _account;
  Account get account => _account;

  /// Persists a refreshed token.
  final void Function(Account) onAccountChanged;

  /// The refresh token stopped working.
  final void Function() onSignedOut;

  final String language;

  @override
  bool get isPreview => false;

  /// One Dio for the whole app API: keep-alive, JSON decoded off the UI
  /// isolate by dio's BackgroundTransformer.
  late final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: PixivAuth.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            validateStatus: (_) => true,
          ),
        )
        ..httpClientAdapter = PixivAdapter()
        ..transformer = BackgroundTransformer();

  Future<Account>? _refreshing;

  Future<void> _ensureFresh() async {
    if (DateTime.now().isAfter(
      _account.expiresAt.subtract(const Duration(minutes: 5)),
    )) {
      await _refresh();
    }
  }

  /// Single flight: concurrent callers share one refresh.
  Future<Account> _refresh() {
    return _refreshing ??= () async {
      try {
        final a = await PixivAuth.refresh(_account.refreshToken);
        _account = a;
        onAccountChanged(a);
        return a;
      } on ApiError {
        onSignedOut();
        rethrow;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Map<String, String> get _headers => {
    ...PixivAuth.clientHeaders(),
    'Accept-Language': language,
    'Authorization': 'Bearer ${_account.accessToken}',
  };

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) => _send('GET', path, query: query);

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> data) =>
      _send('POST', path, data: data);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    bool retried = false,
  }) async {
    await _ensureFresh();
    final res = await _dio.request<dynamic>(
      path,
      queryParameters: query,
      data: data == null ? null : _form(data),
      options: Options(
        method: method,
        headers: _headers,
        contentType: data == null ? null : Headers.formUrlEncodedContentType,
      ),
    );
    final body = res.data;
    if (res.statusCode == 200) {
      return body is Map<String, dynamic> ? body : <String, dynamic>{};
    }
    if (!retried &&
        (res.statusCode == 400 || res.statusCode == 401) &&
        body.toString().contains('Access Token')) {
      await _refresh();
      return _send(method, path, query: query, data: data, retried: true);
    }
    Object? msg;
    if (body is Map) {
      final err = body['error'];
      if (err is Map) msg = err['message'];
    }
    throw ApiError(
      (msg is String && msg.isNotEmpty)
          ? msg
          : l10n.requestFailedCode('${res.statusCode}'),
    );
  }

  /// Pixiv wants `key[]=a&key[]=b` for lists.
  String _form(Map<String, dynamic> data) {
    final parts = <String>[];
    data.forEach((k, v) {
      if (v is List) {
        for (final e in v) {
          parts.add(
            '${Uri.encodeQueryComponent('$k[]')}='
            '${Uri.encodeQueryComponent('$e')}',
          );
        }
      } else {
        parts.add(
          '${Uri.encodeQueryComponent(k)}='
          '${Uri.encodeQueryComponent('$v')}',
        );
      }
    });
    return parts.join('&');
  }

  Future<PageOf<Illust>> _illustPage(
    String path, [
    Map<String, dynamic>? q,
  ]) async {
    final j = await _get(path, q);
    return PageOf([
      for (final e in (j['illusts'] as List?) ?? const [])
        Illust.fromJson(e as Map<String, dynamic>),
    ], j['next_url'] as String?);
  }

  Future<PageOf<Novel>> _novelPage(
    String path, [
    Map<String, dynamic>? q,
  ]) async {
    final j = await _get(path, q);
    return PageOf([
      for (final e in (j['novels'] as List?) ?? const [])
        Novel.fromJson(e as Map<String, dynamic>),
    ], j['next_url'] as String?);
  }

  @override
  Future<PageOf<Illust>> illusts(IllustChannel channel, {String? next}) {
    if (next != null) return _illustPage(next);
    return switch (channel) {
      IllustChannel.recommend => _illustPage('/v1/illust/recommended', {
        'filter': 'for_android',
        'include_ranking_illusts': 'true',
        'include_privacy_policy': 'true',
      }),
      IllustChannel.manga => _illustPage('/v1/manga/recommended', {
        'filter': 'for_android',
        'include_ranking_illusts': 'true',
        'include_privacy_policy': 'true',
      }),
      IllustChannel.ranking => _illustPage('/v1/illust/ranking', {
        'filter': 'for_android',
        'mode': 'day',
      }),
      IllustChannel.newest => _illustPage('/v1/illust/new', {
        'filter': 'for_android',
        'content_type': 'illust',
      }),
    };
  }

  @override
  Future<PageOf<Novel>> novels(NovelChannel channel, {String? next}) {
    if (next != null) return _novelPage(next);
    return switch (channel) {
      NovelChannel.recommend => _novelPage('/v1/novel/recommended', {
        'include_privacy_policy': 'true',
      }),
      NovelChannel.ranking => _novelPage('/v1/novel/ranking', {'mode': 'day'}),
      NovelChannel.newest => _novelPage('/v1/novel/new'),
    };
  }

  @override
  Future<PageOf<Illust>> followIllusts({String? next}) => next != null
      ? _illustPage(next)
      : _illustPage('/v2/illust/follow', {'restrict': 'all'});

  @override
  Future<PageOf<Novel>> followNovels({String? next}) => next != null
      ? _novelPage(next)
      : _novelPage('/v1/novel/follow', {'restrict': 'all'});

  @override
  Future<Illust> illustDetail(Illust partial) async {
    if (partial.isComplete) return partial;
    final j = await _get('/v1/illust/detail', {'illust_id': partial.id});
    return Illust.fromJson(j['illust'] as Map<String, dynamic>);
  }

  @override
  Future<PageOf<Illust>> relatedIllusts(int id, {String? next}) => next != null
      ? _illustPage(next)
      : _illustPage('/v2/illust/related', {
          'filter': 'for_android',
          'illust_id': id,
        });

  @override
  Future<IllustSeriesPage> illustSeries(int seriesId, {String? next}) async {
    final j = await _get(
      next ?? '/v1/illust/series',
      next == null
          ? {'illust_series_id': seriesId, 'filter': 'for_android'}
          : null,
    );
    return IllustSeriesPage.fromAppJson(j);
  }

  @override
  Future<SeriesNeighbours> seriesNeighbours(int illustId) async =>
      SeriesNeighbours.fromAppJson(
        await _get('/v1/illust-series/illust', {
          'illust_id': illustId,
          'filter': 'for_android',
        }),
      );

  @override
  Future<Novel> novelDetail(int id) async {
    final j = await _get('/v2/novel/detail', {'novel_id': id});
    return Novel.fromJson(j['novel'] as Map<String, dynamic>);
  }

  @override
  Future<NovelText> novelText(int id) async {
    await _ensureFresh();
    final res = await _dio.get<String>(
      '/webview/v2/novel',
      queryParameters: {'id': id, 'viewer_version': '20221031_ai'},
      options: Options(headers: _headers, responseType: ResponseType.plain),
    );
    if (res.statusCode != 200 || res.data == null) {
      throw ApiError(l10n.textLoadFailedCode('${res.statusCode}'));
    }
    final html = res.data!;
    // Scanning the page and decoding the JSON is slow on long novels: keep
    // it off the UI isolate.
    return Isolate.run(() => parseWebviewNovel(id, html));
  }

  @override
  Future<PageOf<Novel>> novelSeries(int seriesId, {String? next}) => _novelPage(
    next ?? '/v2/novel/series',
    next == null ? {'series_id': seriesId} : null,
  );

  @override
  Future<UserDetail> user(int id) async => UserDetail.fromJson(
    await _get('/v1/user/detail', {'user_id': id, 'filter': 'for_android'}),
  );

  @override
  Future<PageOf<Illust>> userIllusts(
    int id, {
    WorkType type = WorkType.illust,
    String? next,
  }) => next != null
      ? _illustPage(next)
      : _illustPage('/v1/user/illusts', {
          'user_id': id,
          'filter': 'for_android',
          'type': type == WorkType.manga ? 'manga' : 'illust',
        });

  @override
  Future<PageOf<Novel>> userNovels(int id, {String? next}) => _novelPage(
    next ?? '/v1/user/novels',
    next == null ? {'user_id': id} : null,
  );

  @override
  Future<PageOf<Illust>> userBookmarks(
    int id, {
    String? next,
    bool public = true,
  }) => next != null
      ? _illustPage(next)
      : _illustPage('/v1/user/bookmarks/illust', {
          'user_id': id,
          'restrict': public ? 'public' : 'private',
        });

  @override
  Future<PageOf<Novel>> userNovelBookmarks(
    int id, {
    String? next,
    bool public = true,
  }) => next != null
      ? _novelPage(next)
      : _novelPage('/v1/user/bookmarks/novel', {
          'user_id': id,
          'restrict': public ? 'public' : 'private',
        });

  Future<PageOf<Comment>> _comments(
    String path,
    Map<String, dynamic>? q,
  ) async {
    final j = await _get(path, q);
    return PageOf([
      for (final e in (j['comments'] as List?) ?? const [])
        Comment.fromJson(e as Map<String, dynamic>),
    ], j['next_url'] as String?);
  }

  @override
  Future<PageOf<Comment>> illustComments(int id, {String? next}) => _comments(
    next ?? '/v3/illust/comments',
    next == null ? {'illust_id': id} : null,
  );

  @override
  Future<PageOf<Comment>> novelComments(int id, {String? next}) => _comments(
    next ?? '/v1/novel/comments',
    next == null ? {'novel_id': id} : null,
  );

  @override
  Future<PageOf<Comment>> commentReplies(
    int commentId, {
    required bool novel,
    String? next,
  }) => _comments(
    next ??
        (novel ? '/v2/novel/comment/replies' : '/v2/illust/comment/replies'),
    next == null ? {'comment_id': commentId} : null,
  );

  @override
  Future<void> setIllustBookmark(int id, bool on, {bool public = true}) => on
      ? _post('/v2/illust/bookmark/add', {
          'illust_id': id,
          'restrict': public ? 'public' : 'private',
        })
      : _post('/v1/illust/bookmark/delete', {'illust_id': id});

  @override
  Future<void> setNovelBookmark(int id, bool on, {bool public = true}) => on
      ? _post('/v2/novel/bookmark/add', {
          'novel_id': id,
          'restrict': public ? 'public' : 'private',
        })
      : _post('/v1/novel/bookmark/delete', {'novel_id': id});

  @override
  Future<void> setFollow(int userId, bool on, {bool public = true}) => on
      ? _post('/v1/user/follow/add', {
          'user_id': userId,
          'restrict': public ? 'public' : 'private',
        })
      : _post('/v1/user/follow/delete', {'user_id': userId});

  @override
  Future<List<TagSuggestion>> autocomplete(String word) async {
    final j = await _get('/v2/search/autocomplete', {
      'merge_plain_keyword_results': 'true',
      'word': word,
    });
    return [
      for (final t in (j['tags'] as List?) ?? const [])
        TagSuggestion(
          (t as Map)['name'] as String? ?? '',
          t['translated_name'] as String?,
        ),
    ];
  }

  @override
  Future<List<TagSuggestion>> trendingTags() async {
    final j = await _get('/v1/trending-tags/illust', {
      'filter': 'for_android',
      'include_translated_tag_results': 'true',
    });
    return [
      for (final t in (j['trend_tags'] as List?) ?? const [])
        TagSuggestion(
          (t as Map)['tag'] as String? ?? '',
          t['translated_name'] as String?,
        ),
    ];
  }

  @override
  Future<PageOf<Illust>> searchIllusts(String word, {String? next}) =>
      next != null
      ? _illustPage(next)
      : _illustPage('/v1/search/illust', {
          'filter': 'for_android',
          'include_translated_tag_results': 'true',
          'merge_plain_keyword_results': 'true',
          'word': word,
          'sort': 'date_desc',
          'search_target': 'partial_match_for_tags',
          'search_ai_type': searchAiType,
        });

  @override
  Future<PageOf<Novel>> searchNovels(String word, {String? next}) =>
      next != null
      ? _novelPage(next)
      : _novelPage('/v1/search/novel', {
          'include_translated_tag_results': 'true',
          'merge_plain_keyword_results': 'true',
          'word': word,
          'sort': 'date_desc',
          'search_target': 'partial_match_for_tags',
          'search_ai_type': searchAiType,
        });

  @override
  Future<UgoiraMeta> ugoiraMeta(int id) async => UgoiraMeta.fromAppJson(
    await _get('/v1/ugoira/metadata', {'illust_id': id}),
  );
}

/// Pulls the `novel: {...}` object out of the webview page. Runs in a
/// background isolate. String-aware brace matching, unlike Pixes' scanner.
NovelText parseWebviewNovel(int id, String html) {
  var start = html.indexOf('novel:');
  if (start < 0) throw ApiError(l10n.textFormatUnknown);
  start = html.indexOf('{', start);
  var depth = 0;
  var inString = false;
  var end = start;
  for (var i = start; i < html.length; i++) {
    final c = html.codeUnitAt(i);
    if (inString) {
      if (c == 0x5C) {
        i++; // skip escaped char
      } else if (c == 0x22) {
        inString = false;
      }
      continue;
    }
    if (c == 0x22) {
      inString = true;
    } else if (c == 0x7B) {
      depth++;
    } else if (c == 0x7D) {
      depth--;
      if (depth == 0) {
        end = i + 1;
        break;
      }
    }
  }
  final j = jsonDecode(html.substring(start, end)) as Map<String, dynamic>;
  final images = <String, String>{};
  final rawImages = j['images'];
  if (rawImages is Map) {
    rawImages.forEach((k, v) {
      final urls = v is Map ? v['urls'] : null;
      if (urls is Map) {
        final u = urls['1200x1200'] ?? urls['original'] ?? urls['480mw'];
        if (u is String) images['$k'] = u;
      }
    });
  }
  final illusts = <String, String>{};
  final rawIllusts = j['illusts'];
  if (rawIllusts is Map) {
    rawIllusts.forEach((k, v) {
      final ill = v is Map ? v['illust'] : null;
      final urls = ill is Map ? ill['images'] : null;
      if (urls is Map) {
        final u = urls['medium'] ?? urls['original'] ?? urls['small'];
        if (u is String) illusts['$k'] = u;
      }
    });
  }
  final nav = j['seriesNavigation'];
  Map? next, prev;
  if (nav is Map) {
    next = nav['nextNovel'] as Map?;
    prev = nav['prevNovel'] as Map?;
  }
  return NovelText(
    novelId: id,
    text: j['text'] as String? ?? '',
    images: images,
    illusts: illusts,
    nextId: next == null ? null : parseInt(next['id']),
    nextTitle: next?['title'] as String?,
    prevId: prev == null ? null : parseInt(prev['id']),
  );
}
