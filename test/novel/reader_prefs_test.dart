import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/novel/reader_settings.dart';

void main() {
  group('ReaderPrefs.fontWeight', () {
    test('defaults to regular', () {
      const p = ReaderPrefs();
      expect(p.fontWeight, 400);
      expect(p.weight, FontWeight.w400);
    });

    test('steps through the presets and stops at either end', () {
      expect(ReaderPrefs.stepWeight(400, 1), 500);
      expect(ReaderPrefs.stepWeight(400, -1), 300);
      expect(ReaderPrefs.stepWeight(300, -1), 300);
      expect(ReaderPrefs.stepWeight(700, 1), 700);
    });

    test('snaps stored values to a preset', () {
      const p = ReaderPrefs();
      expect(p.copyWith(fontWeight: 900).fontWeight, 700);
      expect(p.copyWith(fontWeight: 100).fontWeight, 300);
      expect(p.copyWith(fontWeight: 540).fontWeight, 500);
    });

    test('changes the layout and the body style', () {
      const a = ReaderPrefs();
      final b = a.copyWith(fontWeight: 600);
      expect(a == b, isFalse);
      expect(b.relayoutFrom(a), isTrue);
      expect(b.weight, FontWeight.w600);
    });
  });

  group('ReaderPrefs.paragraphSpacing', () {
    test('defaults to half a line and stays in range', () {
      const p = ReaderPrefs();
      expect(p.paragraphSpacing, 0.5);
      expect(p.copyWith(paragraphSpacing: -1).paragraphSpacing, 0);
      expect(p.copyWith(paragraphSpacing: 9).paragraphSpacing, 1.5);
      expect(p.copyWith(paragraphSpacing: 0.6 + 0.1).paragraphSpacing, 0.7);
    });

    test('changes the gap and needs a relayout', () {
      const a = ReaderPrefs();
      final b = a.copyWith(paragraphSpacing: 1.0);
      expect(b.relayoutFrom(a), isTrue);
      final look = ReaderLook(
        prefs: b,
        palette: ReaderPalette.of(ReaderBg.white, Brightness.light),
        japanese: false,
      );
      expect(look.paragraphGap, (look.linePx).roundToDouble());
    });
  });
}
