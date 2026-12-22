import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/save/gif.dart';

Uint8List frame(int w, int h, int Function(int x, int y) rgb) {
  final out = Uint8List(w * h * 4);
  for (var y = 0, i = 0; y < h; y++) {
    for (var x = 0; x < w; x++, i += 4) {
      final c = rgb(x, y);
      out[i] = c >> 16 & 0xFF;
      out[i + 1] = c >> 8 & 0xFF;
      out[i + 2] = c & 0xFF;
      out[i + 3] = 0xFF;
    }
  }
  return out;
}

Future<(ui.Codec, List<Uint8List>, List<Duration>)> decode(Uint8List gif) async {
  final codec = await ui.instantiateImageCodec(gif);
  final frames = <Uint8List>[], delays = <Duration>[];
  for (var i = 0; i < codec.frameCount; i++) {
    final f = await codec.getNextFrame();
    delays.add(f.duration);
    frames.add(
      (await f.image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer
          .asUint8List(),
    );
  }
  return (codec, frames, delays);
}

double meanError(Uint8List a, Uint8List b) {
  var sum = 0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

void main() {
  test('few colours survive exactly, with the delays and the loop', () async {
    const w = 37, h = 23;
    final frames = [
      frame(w, h, (x, y) => (x + y).isEven ? 0xFF8E00 : 0x102030),
      frame(w, h, (x, y) => x < 20 ? 0xFFFFFF : 0x000000),
      frame(w, h, (x, y) => 0x33CC66),
    ];
    final g = GifWriter(w, h);
    for (final (i, f) in frames.indexed) {
      g.addFrame(f, 5 + i);
    }
    final (codec, out, delays) = await decode(g.finish());
    expect(codec.repetitionCount, -1);
    expect(out.length, 3);
    for (var i = 0; i < 3; i++) {
      expect(out[i], frames[i], reason: 'frame $i');
      expect(delays[i].inMilliseconds, 50 + i * 10);
    }
  });

  test('a big busy picture round-trips through every code width', () async {
    const w = 400, h = 300;
    final rnd = math.Random(1);
    final noise = frame(w, h, (x, y) => rnd.nextInt(1 << 24));
    final gradient = frame(
      w,
      h,
      (x, y) => (x * 255 ~/ w) << 16 | (y * 255 ~/ h) << 8 | 0x80,
    );
    final g = GifWriter(w, h)
      ..addFrame(noise, 4)
      ..addFrame(gradient, 4);
    final (_, out, _) = await decode(g.finish());
    // Noise can't fit in 256 colours; it only has to come out as itself.
    expect(meanError(out[0], noise), lessThan(20));
    expect(meanError(out[1], gradient), lessThan(5));
  });

  test('delays keep the length of the loop', () {
    expect(gifDelays([33, 33, 33, 33, 33, 33]), [3, 4, 3, 3, 4, 3]);
    expect(gifDelays([80, 80]), [8, 8]);
    // Faster than GIF can go.
    expect(gifDelays([10, 10, 10]), [2, 2, 2]);
  });
}
