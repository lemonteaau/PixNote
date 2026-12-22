import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../api/models.dart';
import 'pixiv_image.dart';

/// Ugoira (animated works): the zip of frames, when each frame shows, and an
/// in-memory cache of downloaded clips. Playing them is
/// `lib/detail/ugoira_view.dart`.
///
/// Pixes decoded every frame to a full-size image up front and played them
/// at one fixed interval; here each frame keeps its own delay, frames stay
/// compressed until shortly before they show, and they decode at the size
/// they are drawn at.

/// The files in a zip archive, name → bytes. Pixiv stores ugoira frames
/// uncompressed; deflated entries are inflated too. Throws [FormatException]
/// on anything that is not a readable zip.
Map<String, Uint8List> readZip(Uint8List zip) {
  const le = Endian.little;
  final b = ByteData.sublistView(zip);
  // End of central directory: 22 bytes, then a comment of up to 64 KiB.
  var eocd = -1;
  final lowest = math.max(0, zip.length - 22 - 0xFFFF);
  for (var i = zip.length - 22; i >= lowest; i--) {
    if (b.getUint32(i, le) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('not a zip archive');
  final count = b.getUint16(eocd + 10, le);
  var p = b.getUint32(eocd + 16, le);
  final out = <String, Uint8List>{};
  for (var n = 0; n < count; n++) {
    if (p + 46 > zip.length || b.getUint32(p, le) != 0x02014b50) {
      throw const FormatException('broken zip directory');
    }
    final method = b.getUint16(p + 10, le);
    final size = b.getUint32(p + 20, le);
    final nameLength = b.getUint16(p + 28, le);
    final extraLength = b.getUint16(p + 30, le);
    final commentLength = b.getUint16(p + 32, le);
    final local = b.getUint32(p + 42, le);
    if (p + 46 + nameLength > zip.length) {
      throw const FormatException('broken zip directory');
    }
    final name = utf8.decode(
      Uint8List.sublistView(zip, p + 46, p + 46 + nameLength),
      allowMalformed: true,
    );
    p += 46 + nameLength + extraLength + commentLength;
    if (name.endsWith('/')) continue;
    if (local + 30 > zip.length || b.getUint32(local, le) != 0x04034b50) {
      throw const FormatException('broken zip entry');
    }
    final start =
        local + 30 + b.getUint16(local + 26, le) + b.getUint16(local + 28, le);
    final end = start + size;
    if (end > zip.length) throw const FormatException('truncated zip');
    final data = Uint8List.sublistView(zip, start, end);
    out[name] = switch (method) {
      0 => data,
      8 => _bytes(ZLibDecoder(raw: true).convert(data)),
      _ => throw FormatException('unsupported zip method $method'),
    };
  }
  return out;
}

Uint8List _bytes(List<int> v) => v is Uint8List ? v : Uint8List.fromList(v);

/// The frames named in [files], in that order, from an ugoira zip.
List<Uint8List> framesFromZip(Uint8List zip, List<String> files) {
  final entries = readZip(zip);
  return [
    for (final f in files)
      entries[f] ?? (throw FormatException('frame $f missing from the zip')),
  ];
}

/// When each frame shows: frame i covers [startOf(i), endOf(i)) ms of a
/// loop [total] ms long.
class UgoiraTimeline {
  UgoiraTimeline(List<int> delays) : _starts = _cumulative(delays);

  /// A delay of 0 or less would make the frame unreachable and a loop of
  /// zero length; it gets the shortest delay pixiv's uploader allows.
  static const minDelay = 10;

  /// `_starts[i]` is when frame i starts; the last entry is [total].
  final List<int> _starts;

  static List<int> _cumulative(List<int> delays) {
    final out = <int>[0];
    for (final d in delays) {
      out.add(out.last + math.max(d, minDelay));
    }
    return out;
  }

  int get length => _starts.length - 1;
  int get total => _starts.last;

  double startOf(int i) => _starts[i].toDouble();
  double endOf(int i) => _starts[i + 1].toDouble();

  /// The frame on screen [ms] into playback (looping).
  int frameAt(double ms) {
    if (length <= 1) return 0;
    var t = ms % total;
    if (t < 0) t += total;
    // Last start <= t.
    var lo = 0, hi = length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_starts[mid] <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }
}

/// Whether the 600×600 frames would look soft drawn [needPx] device pixels
/// wide, for a work uploaded at [width]×[height]. Then the uploaded size
/// (up to 1920×1080) is worth the bigger download.
bool ugoiraNeedsLarge({
  required int width,
  required int height,
  required double needPx,
}) {
  if (width <= 0 || height <= 0) return needPx > 600;
  final scale = 600 / math.max(width, height);
  // The 600 zip already is the uploaded size.
  if (scale >= 1) return false;
  return width * scale < needPx * 0.8;
}

/// A downloaded ugoira: compressed frames and their timeline.
class UgoiraClip {
  UgoiraClip(this.frames, this.timeline);

  final List<Uint8List> frames;
  final UgoiraTimeline timeline;

  /// Where playback is, in ms. Shared by every view of the clip, so the
  /// viewer picks up where the detail page was, and the other way round.
  double position = 0;
}

/// Unpacks a downloaded ugoira zip in a background isolate.
Future<UgoiraClip> clipFromZip(Uint8List zip, UgoiraMeta meta) async {
  final files = [for (final f in meta.frames) f.file];
  final frames = await Isolate.run(() => framesFromZip(zip, files));
  return UgoiraClip(
    frames,
    UgoiraTimeline([for (final f in meta.frames) f.delay]),
  );
}

/// Loads clips once and keeps the last few in memory (compressed frames
/// only; decoded frames belong to each view and go with it).
class UgoiraClips {
  UgoiraClips._();

  static final _metas = <int, Future<UgoiraMeta>>{};
  static final _clips = <String, Future<UgoiraClip>>{};
  static const _keepClips = 3;
  static const _keepMetas = 32;

  /// The clip of [illust], at the size that looks sharp [needPx] device
  /// pixels wide. Falls back to the 600×600 zip if the large one fails;
  /// [small] always takes that one.
  static Future<UgoiraClip> load(
    Illust illust, {
    required double needPx,
    required Future<UgoiraMeta> Function(int id) fetchMeta,
    bool small = false,
  }) async {
    final meta = await _memo(
      _metas,
      illust.id,
      () => fetchMeta(illust.id),
      _keepMetas,
    );
    if (meta.frames.isEmpty || meta.zip.isEmpty) {
      throw const FormatException('ugoira without frames');
    }
    final large = meta.zipLarge;
    if (!small &&
        large != null &&
        (_clips.containsKey(large) ||
            ugoiraNeedsLarge(
              width: illust.width,
              height: illust.height,
              needPx: needPx,
            ))) {
      try {
        return await _clip(large, meta);
      } catch (_) {
        // The small zip below.
      }
    }
    return _clip(meta.zip, meta);
  }

  static Future<UgoiraClip> _clip(String url, UgoiraMeta meta) => _memo(
    _clips,
    url,
    () async => clipFromZip(await ImageFetcher.instance.fetch(url), meta),
    _keepClips,
  );

  /// Least recently used first; failures are not kept.
  static Future<T> _memo<K, T>(
    Map<K, Future<T>> map,
    K key,
    Future<T> Function() create,
    int keep,
  ) {
    final hit = map.remove(key);
    if (hit != null) return map[key] = hit;
    final f = create();
    map[key] = f;
    f.then(
      (_) {},
      onError: (Object _) {
        if (identical(map[key], f)) map.remove(key);
      },
    );
    while (map.length > keep) {
      map.remove(map.keys.first);
    }
    return f;
  }
}
