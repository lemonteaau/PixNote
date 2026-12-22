import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/image/pixiv_image.dart';

void main() {
  test('a connection that drops is tried again, a refusal is not', () async {
    var asked = 0;
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((socket) {
      asked++;
      final n = asked;
      socket.listen((_) async {
        // The first one hangs up without an answer, as a server does with a
        // connection it kept for too long.
        if (n > 1) {
          final body = n == 2 ? '200 OK' : '404 Not Found';
          socket.write(
            'HTTP/1.1 $body\r\nContent-Length: 3\r\nConnection: close\r\n\r\nabc',
          );
          await socket.flush();
        }
        socket.destroy();
      }, onError: (_) {});
    });
    final base = 'http://127.0.0.1:${server.port}';
    final bytes = await ImageFetcher.instance.fetch('$base/a.jpg');
    expect(String.fromCharCodes(bytes), 'abc');
    expect(asked, 2);

    await expectLater(
      ImageFetcher.instance.fetch('$base/b.jpg'),
      throwsA(isA<HttpException>()),
    );
    expect(asked, 3);
  });
}
