import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/image/pixiv_image.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('pixnote_cache'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A [kb] KB file last used [ago] ago.
  void put(String name, int kb, Duration ago) {
    File('${dir.path}/$name')
      ..writeAsBytesSync(List.filled(kb * 1024, 0))
      ..setLastModifiedSync(DateTime.now().subtract(ago));
  }

  bool has(String name) => File('${dir.path}/$name').existsSync();

  test('leaves a cache under the limit alone', () {
    put('a', 10, const Duration(days: 3));
    put('b', 10, const Duration(days: 1));
    expect(trimImageCache(dir.path, 30 * 1024, 20 * 1024, []), 20 * 1024);
    expect(has('a') && has('b'), isTrue);
  });

  test('deletes the least recently used files down to the target', () {
    put('old', 10, const Duration(days: 9));
    put('mid', 10, const Duration(days: 5));
    put('new', 10, const Duration(days: 1));
    final left = trimImageCache(dir.path, 25 * 1024, 15 * 1024, []);
    expect(left, 10 * 1024);
    expect(has('old'), isFalse);
    expect(has('mid'), isFalse);
    expect(has('new'), isTrue);
  });

  test('a file read since the last trim counts as just used', () {
    put('old', 10, const Duration(days: 9));
    put('mid', 10, const Duration(days: 5));
    put('new', 10, const Duration(days: 1));
    final left = trimImageCache(dir.path, 25 * 1024, 20 * 1024, ['old']);
    expect(left, 20 * 1024);
    expect(has('old'), isTrue);
    expect(has('mid'), isFalse);
    expect(has('new'), isTrue);
  });

  test('touching a file that is gone is harmless', () {
    touchImageCache(dir.path, ['missing']);
    expect(trimImageCache(dir.path, 1, 0, ['missing']), 0);
  });
}
