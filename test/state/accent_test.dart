import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/state/settings.dart';

void main() {
  test('parseHex accepts the usual spellings', () {
    const c = Color(0xFFFF8E00);
    for (final v in [
      'FF8E00',
      '#ff8e00',
      ' #FF8E00 ',
      '0xFF8E00',
      'FFFF8E00',
      '#80FF8E00',
    ]) {
      expect(Settings.parseHex(v), c, reason: v);
    }
    expect(Settings.parseHex('#F80'), const Color(0xFFFF8800));
  });

  test('parseHex rejects junk', () {
    for (final v in [null, '', '#', 'FF8E0', 'GG8E00', '#FF8E00A', 'orange']) {
      expect(Settings.parseHex(v), isNull, reason: '$v');
    }
  });

  test('hexOf round-trips', () {
    expect(Settings.hexOf(const Color(0xFFFF8E00)), 'FF8E00');
    expect(Settings.hexOf(const Color(0xFF0A0B0C)), '0A0B0C');
    expect(
      Settings.parseHex(Settings.hexOf(Settings.defaultAccent)),
      Settings.defaultAccent,
    );
  });
}
