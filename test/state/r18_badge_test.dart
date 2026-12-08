import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/state/settings.dart';

void main() {
  test('rating pill per mode and x_restrict', () {
    expect(R18Badge.all.label(0), isNull);
    expect(R18Badge.all.label(1), 'R-18');
    expect(R18Badge.all.label(2), 'R-18G');
    expect(R18Badge.r18gOnly.label(1), isNull);
    expect(R18Badge.r18gOnly.label(2), 'R-18G');
    expect(R18Badge.none.label(1), isNull);
    expect(R18Badge.none.label(2), isNull);
  });

  test('stored values', () {
    expect(R18Badge.parse('r18gOnly'), R18Badge.r18gOnly);
    expect(R18Badge.parse(null), R18Badge.all);
    expect(R18Badge.parse('junk'), R18Badge.all);
    expect(Settings.parseCacheLimit(2048), 2048);
    expect(Settings.parseCacheLimit(768), Settings.defaultCacheLimitMB);
    expect(Settings.parseCacheLimit(null), Settings.defaultCacheLimitMB);
  });
}
