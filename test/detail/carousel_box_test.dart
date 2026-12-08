import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/detail/carousel.dart';

void main() {
  const w = 402.0, room = 700.0;

  test('a square image shows whole, dots below', () {
    final r = carouselBox(1, width: w, maxHeight: room);
    expect(r.size, const Size(w, w));
    expect(r.fillsView, isFalse);
  });

  test('a wide image is held at 3:4', () {
    final r = carouselBox(0.4, width: w, maxHeight: room);
    expect(r.size.height, w * 0.75);
    expect(r.fillsView, isFalse);
  });

  test('a long image fills the room between the bars', () {
    final r = carouselBox(3, width: w, maxHeight: room);
    expect(r.size, const Size(w, room));
    expect(r.fillsView, isTrue);
  });

  test('exactly the room counts as filling it', () {
    final r = carouselBox(room / w, width: w, maxHeight: room);
    expect(r.fillsView, isTrue);
  });

  test('a cramped window never goes below 3:4', () {
    final r = carouselBox(3, width: w, maxHeight: 100);
    expect(r.size.height, w * 0.75);
    expect(r.fillsView, isTrue);
  });
}
