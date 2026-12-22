import 'dart:typed_data';

/// Writes an animated GIF frame by frame, looping forever. Pure Dart, so it
/// runs in a background isolate (`exportGif` in save.dart).
///
/// Every frame gets its own palette of up to 256 colours (median cut), which
/// keeps drawings close to the original without dithering noise.
class GifWriter {
  GifWriter(this.width, this.height) {
    _out.add('GIF89a'.codeUnits);
    _short(width);
    _short(height);
    // No global colour table, square pixels.
    _out.add(const [0x70, 0, 0]);
    // NETSCAPE2.0: loop forever.
    _out.add([0x21, 0xFF, 0x0B, ...'NETSCAPE2.0'.codeUnits, 3, 1, 0, 0, 0]);
  }

  final int width;
  final int height;
  final _out = BytesBuilder(copy: false);

  // Six bits a channel: fine enough that a smooth gradient stays smooth.
  static const _bits = 6;
  static const _bins = 1 << (3 * _bits);

  final _count = Uint32List(_bins);
  final _red = Uint32List(_bins);
  final _green = Uint32List(_bins);
  final _blue = Uint32List(_bins);
  final _index = Uint8List(_bins);
  final _lzw = _Lzw();

  /// Adds a frame of RGBA pixels, shown for [hundredths] of a second (GIF's
  /// own unit).
  void addFrame(Uint8List rgba, int hundredths) {
    if (rgba.length != width * height * 4) {
      throw ArgumentError('a frame must be $width×$height');
    }
    final pixels = Uint8List(width * height);
    final palette = _quantize(rgba, pixels);

    // Graphic control: how long it shows; the next frame draws over it.
    _out.add([0x21, 0xF9, 4, 0x04]);
    _short(hundredths);
    _out.add(const [0, 0]);

    // The whole canvas, with its own table.
    var size = 1;
    while ((1 << size) < palette.length ~/ 3) {
      size++;
    }
    _out.addByte(0x2C);
    _short(0);
    _short(0);
    _short(width);
    _short(height);
    _out.addByte(0x80 | (size - 1));
    _out.add(Uint8List(3 << size)..setAll(0, palette));
    _lzw.encode(pixels, size < 2 ? 2 : size, _out);
  }

  Uint8List finish() {
    _out.addByte(0x3B);
    return _out.takeBytes();
  }

  void _short(int v) {
    _out
      ..addByte(v & 0xFF)
      ..addByte((v >> 8) & 0xFF);
  }

  /// Fills [pixels] with palette indexes; returns the palette as RGB bytes.
  Uint8List _quantize(Uint8List rgba, Uint8List pixels) {
    const drop = 8 - _bits;
    final used = <int>[];
    for (var i = 0; i < rgba.length; i += 4) {
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      final bin =
          (r >> drop) << (2 * _bits) | (g >> drop) << _bits | (b >> drop);
      if (_count[bin]++ == 0) used.add(bin);
      _red[bin] += r;
      _green[bin] += g;
      _blue[bin] += b;
    }

    final bins = Int32List.fromList(used);
    final boxes = [_Box(bins, 0, bins.length, _count)];
    while (boxes.length < 256) {
      _Box? widest;
      for (final b in boxes) {
        if (b.canSplit && (widest == null || b.score > widest.score)) {
          widest = b;
        }
      }
      if (widest == null) break;
      boxes.add(widest.split());
    }

    final palette = Uint8List(boxes.length * 3);
    for (var p = 0; p < boxes.length; p++) {
      final box = boxes[p];
      var n = 0, r = 0, g = 0, b = 0;
      for (var i = box.start; i < box.end; i++) {
        final bin = bins[i];
        n += _count[bin];
        r += _red[bin];
        g += _green[bin];
        b += _blue[bin];
        _index[bin] = p;
      }
      palette[p * 3] = (r / n).round();
      palette[p * 3 + 1] = (g / n).round();
      palette[p * 3 + 2] = (b / n).round();
    }

    for (var i = 0, p = 0; i < rgba.length; i += 4, p++) {
      pixels[p] =
          _index[(rgba[i] >> drop) << (2 * _bits) |
              (rgba[i + 1] >> drop) << _bits |
              (rgba[i + 2] >> drop)];
    }
    for (final bin in used) {
      _count[bin] = _red[bin] = _green[bin] = _blue[bin] = 0;
    }
    return palette;
  }
}

/// A box of colour bins for the median cut: `bins[start, end)`.
class _Box {
  _Box(this.bins, this.start, this.end, this.count) {
    _measure();
  }

  static const _mask = (1 << GifWriter._bits) - 1;

  final Int32List bins;
  final int start;
  int end;
  final Uint32List count;

  int _pixels = 0;
  int _shift = 0;
  int _range = 0;

  bool get canSplit => _range > 0;

  /// Splits go first to boxes with a wide spread of colours that cover many
  /// pixels; the pixel count is damped so small details keep their colour.
  double get score {
    var damped = 1.0;
    // A cheap fourth-root-like damping.
    for (var n = _pixels; n > 1; n >>= 2) {
      damped *= 1.4;
    }
    return _range * damped;
  }

  void _measure() {
    var pixels = 0;
    final lo = [_mask, _mask, _mask], hi = [0, 0, 0];
    for (var i = start; i < end; i++) {
      final bin = bins[i];
      pixels += count[bin];
      for (var c = 0; c < 3; c++) {
        final v = (bin >> (c * GifWriter._bits)) & _mask;
        if (v < lo[c]) lo[c] = v;
        if (v > hi[c]) hi[c] = v;
      }
    }
    _pixels = pixels;
    _range = 0;
    for (var c = 0; c < 3; c++) {
      if (hi[c] - lo[c] > _range) {
        _range = hi[c] - lo[c];
        _shift = c * GifWriter._bits;
      }
    }
  }

  /// Cuts at the median pixel along the widest channel; this box keeps the
  /// lower half and the upper half is returned.
  _Box split() {
    final shift = _shift;
    final part = Int32List.sublistView(bins, start, end).toList()
      ..sort((a, b) => ((a >> shift) & _mask) - ((b >> shift) & _mask));
    bins.setAll(start, part);
    var seen = 0, cut = start;
    while (cut < end - 1) {
      seen += count[bins[cut++]];
      if (seen * 2 >= _pixels) break;
    }
    // Never between two bins of the same value: one of them moves over.
    int at(int i) => (bins[i] >> shift) & _mask;
    var c = cut;
    while (c < end && at(c) == at(c - 1)) {
      c++;
    }
    if (c == end) {
      c = cut;
      while (c > start + 1 && at(c) == at(c - 1)) {
        c--;
      }
    }
    final upper = _Box(bins, c, end, count);
    end = c;
    _measure();
    return upper;
  }
}

/// GIF's variable-width LZW, with an open-addressed hash for the codes.
class _Lzw {
  static const _size = 1 << 14;
  final _keys = Int32List(_size);
  final _codes = Int32List(_size);

  void encode(Uint8List pixels, int minBits, BytesBuilder out) {
    final clear = 1 << minBits, stop = clear + 1;
    var bits = minBits + 1, next = clear + 2;
    var buffer = 0, held = 0;
    var block = BytesBuilder(copy: false);

    out.addByte(minBits);
    void flush() {
      if (block.isEmpty) return;
      out
        ..addByte(block.length)
        ..add(block.takeBytes());
    }

    void emit(int code) {
      buffer |= code << held;
      held += bits;
      while (held >= 8) {
        block.addByte(buffer & 0xFF);
        if (block.length == 255) flush();
        buffer >>= 8;
        held -= 8;
      }
    }

    _keys.fillRange(0, _size, -1);
    emit(clear);
    var prefix = pixels[0];
    for (var i = 1; i < pixels.length; i++) {
      final key = prefix << 8 | pixels[i];
      var slot = (key * 40503) & (_size - 1);
      while (_keys[slot] != -1 && _keys[slot] != key) {
        slot = (slot + 1) & (_size - 1);
      }
      if (_keys[slot] == key) {
        prefix = _codes[slot];
        continue;
      }
      emit(prefix);
      prefix = pixels[i];
      if (next < 4096) {
        // The decoder is one code behind, so the width grows once the code
        // just added no longer fits.
        if (next == 1 << bits) bits++;
        _keys[slot] = key;
        _codes[slot] = next++;
      } else {
        emit(clear);
        _keys.fillRange(0, _size, -1);
        bits = minBits + 1;
        next = clear + 2;
      }
    }
    emit(prefix);
    emit(stop);
    if (held > 0) block.addByte(buffer & 0xFF);
    flush();
    out.addByte(0);
  }
}

/// Frame delays in ms → GIF's hundredths of a second. Rounded against the
/// running total so the loop keeps its length; at least 2, as browsers slow
/// anything faster down to 10 frames a second.
List<int> gifDelays(List<int> ms) {
  final out = <int>[];
  var total = 0, written = 0;
  for (final d in ms) {
    total += d;
    var h = (total / 10).round() - written;
    if (h < 2) h = 2;
    out.add(h);
    written += h;
  }
  return out;
}
