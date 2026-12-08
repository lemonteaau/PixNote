import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/direct.dart';
import 'package:pixnote/state/settings.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final hosts = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    hosts.add(options.uri.host);
    return ResponseBody.fromString('{}', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final setting = Settings.instance.directConnect;
  tearDown(() => setting.value = false);

  test('off by default: nothing is routed', () {
    expect(setting.value, isFalse);
    expect(
      Direct.routesApi(Uri.parse('https://app-api.pixiv.net/v1/x')),
      isFalse,
    );
    expect(Direct.routesImage(Uri.parse('https://i.pximg.net/a.jpg')), isFalse);
  });

  test('on: Pixiv API and web hosts go over HTTP/3, images without SNI', () {
    setting.value = true;
    for (final h in [
      'app-api.pixiv.net',
      'oauth.secure.pixiv.net',
      'www.pixiv.net',
      'accounts.pixiv.net',
    ]) {
      expect(Direct.routesApi(Uri.parse('https://$h/')), isTrue, reason: h);
      expect(Direct.routesImage(Uri.parse('https://$h/')), isFalse, reason: h);
    }
    for (final h in ['i.pximg.net', 's.pximg.net']) {
      expect(Direct.routesImage(Uri.parse('https://$h/a.jpg')), isTrue);
      expect(Direct.routesApi(Uri.parse('https://$h/a.jpg')), isFalse);
    }
    // Anything else keeps the platform stack.
    expect(Direct.routesApi(Uri.parse('https://example.com/')), isFalse);
    expect(Direct.routesImage(Uri.parse('https://example.com/a.jpg')), isFalse);
  });

  test('the adapter keeps the platform stack while 直连 is off', () async {
    final standard = _RecordingAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'))
      ..httpClientAdapter = PixivAdapter(standard: standard);
    final res = await dio.get<dynamic>('/v1/walkthrough/illusts');
    expect(res.statusCode, 200);
    expect(standard.hosts, ['app-api.pixiv.net']);
  });

  test('fixed addresses are well-formed IPv4', () {
    final ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
    for (final ip in [...Direct.cloudflareEdges, ...Direct.imageServers]) {
      expect(ipv4.hasMatch(ip), isTrue, reason: ip);
    }
  });
}
