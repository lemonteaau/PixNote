import 'dart:async';
import 'dart:io' show HttpException;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:dio_compatibility_layer/dio_compatibility_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:rhttp/rhttp.dart' as r;

import '../state/settings.dart';

/// 直连（实验性）: reach Pixiv from mainland China without a proxy
/// (Settings → 网络; off by default).
///
/// The GFW poisons DNS for Pixiv and resets every TLS handshake whose SNI
/// names `pixiv` or `i.pximg`, on any port. It does not block the IPs. As
/// of 2026-12 Pixiv's hosts fall in two groups, each with its own way round:
///
/// - `app-api`, `oauth.secure`, `www`, `accounts` are behind Cloudflare,
///   which picks the site by SNI and refuses a handshake without one. They
///   go over HTTP/3 (QUIC) to fixed Cloudflare edges. QUIC's SNI is
///   readable too (gfw.report, USENIX Security 2025); this works only while
///   pixiv is not on the GFW's QUIC list.
/// - `i.pximg.net` and `s.pximg.net` are Pixiv's own servers, which answer a
///   handshake without SNI with their `*.pximg.net` certificate. They get
///   TLS without SNI to fixed IPs; the certificate is still checked against
///   the real host name.
///
/// The same approach as PixEz's HTTP/3 mode and Pixiv-Shaft
/// (docs/direct-connect.md in their repos). The OAuth login page opens in
/// the system browser and does not go through here.
abstract final class Direct {
  /// Hosts sent over HTTP/3.
  static const quicHosts = {
    'app-api.pixiv.net',
    'oauth.secure.pixiv.net',
    'www.pixiv.net',
    'accounts.pixiv.net',
  };

  /// Cloudflare anycast addresses. Any edge serves any Cloudflare site by
  /// SNI; the first two are what pixiv's hosts resolved to on 2026-12-08.
  static const cloudflareEdges = [
    '104.18.42.239',
    '172.64.145.17',
    '104.18.10.118',
    '104.18.11.118',
  ];

  /// Hosts fetched over TLS without SNI.
  static const imageHosts = {'i.pximg.net', 's.pximg.net'};

  /// What i.pximg.net and s.pximg.net resolved to on 2026-12-08.
  static const imageServers = [
    '210.140.139.131',
    '210.140.139.132',
    '210.140.139.133',
    '210.140.139.134',
    '210.140.139.135',
    '210.140.139.136',
    '210.140.139.137',
    '210.140.139.138',
    '210.140.139.149',
    '210.140.139.150',
  ];

  static bool get enabled => Settings.instance.directConnect.value;

  /// Whether a request to [uri] goes through 直连 right now.
  static bool routesApi(Uri uri) => enabled && quicHosts.contains(uri.host);
  static bool routesImage(Uri uri) => enabled && imageHosts.contains(uri.host);

  static const _timeouts = r.TimeoutSettings(
    connectTimeout: Duration(seconds: 15),
    timeout: Duration(seconds: 60),
  );

  static Future<void>? _init;
  static Future<r.RhttpCompatibleClient>? _api;
  static Future<r.RhttpClient>? _images;

  /// The Rust HTTP client is loaded on first use, so it costs nothing while
  /// 直连 is off. A failed start is forgotten, so the next request retries.
  static Future<T> _once<T>(
    Future<T>? Function() get,
    void Function(Future<T>?) set,
    Future<T> Function() create,
  ) {
    final existing = get();
    if (existing != null) return existing;
    final f = () async {
      await (_init ??= r.Rhttp.init().catchError((Object e) {
        _init = null;
        throw e;
      }));
      return create();
    }();
    set(f);
    f.catchError((Object _) {
      if (identical(get(), f)) set(null);
      return f;
    });
    return f;
  }

  static Future<r.RhttpCompatibleClient> apiClient() => _once(
    () => _api,
    (f) => _api = f,
    () => r.RhttpCompatibleClient.create(
      settings: r.ClientSettings(
        httpVersionPref: r.HttpVersionPref.http3,
        proxySettings: const r.ProxySettings.noProxy(),
        timeoutSettings: _timeouts,
        dnsSettings: r.DnsSettings.static(
          overrides: {for (final h in quicHosts) h: cloudflareEdges},
        ),
      ),
    ),
  );

  static Future<r.RhttpClient> imageClient() => _once(
    () => _images,
    (f) => _images = f,
    () => r.RhttpClient.create(
      settings: r.ClientSettings(
        // One image per connection stream: a connection that gets
        // interfered with takes only its own image down.
        httpVersionPref: r.HttpVersionPref.http1_1,
        throwOnStatusCode: false,
        proxySettings: const r.ProxySettings.noProxy(),
        timeoutSettings: _timeouts,
        tlsSettings: const r.TlsSettings(sni: false),
        dnsSettings: r.DnsSettings.static(
          overrides: {for (final h in imageHosts) h: imageServers},
        ),
      ),
    ),
  );

  /// GET an image over TLS without SNI. Throws [HttpException] on a status
  /// other than 200, so callers treat it like their own client's failures.
  static Future<Uint8List> imageBytes(
    String url,
    Map<String, String> headers,
  ) async {
    final client = await imageClient();
    final res = await client.getBytes(
      url,
      headers: r.HttpHeaders.rawMap(headers),
    );
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    }
    return res.body;
  }
}

/// Dio transport for Pixiv's API and web hosts: the platform's own stack,
/// or 直连 when it is on. Checked per request, so flipping the switch
/// applies to the next request without rebuilding anything.
class PixivAdapter implements HttpClientAdapter {
  PixivAdapter({@visibleForTesting HttpClientAdapter? standard})
    : _standard = standard ?? IOHttpClientAdapter();

  final HttpClientAdapter _standard;
  ConversionLayerAdapter? _direct;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (Direct.routesApi(options.uri)) {
      final direct = _direct ??= ConversionLayerAdapter(
        await Direct.apiClient(),
      );
      return direct.fetch(options, requestStream, cancelFuture);
    }
    return _standard.fetch(options, requestStream, cancelFuture);
  }

  // The 直连 client is shared by every Dio; only the platform one closes.
  @override
  void close({bool force = false}) => _standard.close(force: force);
}
