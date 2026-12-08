import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/api/models.dart';
import 'package:pixnote/image/ugoira.dart';

/// A zip as Pixiv's ugoira zips are laid out, plus the things a reader
/// must skip: extra fields, a directory entry, a deflated entry, a comment.
Uint8List _zip(
  Map<String, List<int>> files, {
  Set<String> deflate = const {},
  String comment = '',
}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  var count = 0;
  void u16(BytesBuilder b, int v) => b.add([v & 0xff, (v >> 8) & 0xff]);
  void u32(BytesBuilder b, int v) =>
      b.add([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]);
  files.forEach((name, content) {
    final method = deflate.contains(name) ? 8 : 0;
    final data = method == 8
        ? ZLibEncoder(raw: true).convert(content)
        : content;
    final nameBytes = utf8.encode(name);
    const extra = [0xca, 0xfe, 0x00, 0x00]; // an empty extra field
    final offset = out.length;
    u32(out, 0x04034b50);
    u16(out, 20);
    u16(out, 0);
    u16(out, method);
    u16(out, 0);
    u16(out, 0);
    u32(out, 0); // crc, not checked
    u32(out, data.length);
    u32(out, content.length);
    u16(out, nameBytes.length);
    u16(out, extra.length);
    out.add(nameBytes);
    out.add(extra);
    out.add(data);

    u32(central, 0x02014b50);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0);
    u16(central, method);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, data.length);
    u32(central, content.length);
    u16(central, nameBytes.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(nameBytes);
    count++;
  });
  final cdOffset = out.length;
  final cd = central.takeBytes();
  out.add(cd);
  final commentBytes = utf8.encode(comment);
  u32(out, 0x06054b50);
  u16(out, 0);
  u16(out, 0);
  u16(out, count);
  u16(out, count);
  u32(out, cd.length);
  u32(out, cdOffset);
  u16(out, commentBytes.length);
  out.add(commentBytes);
  return out.takeBytes();
}

void main() {
  group('readZip', () {
    test('reads stored entries', () {
      final zip = _zip({
        '000000.jpg': [1, 2, 3],
        '000001.jpg': [4, 5],
      });
      final files = readZip(zip);
      expect(files.keys, ['000000.jpg', '000001.jpg']);
      expect(files['000000.jpg'], [1, 2, 3]);
      expect(files['000001.jpg'], [4, 5]);
    });

    test('inflates deflated entries and skips directories', () {
      final big = List<int>.generate(5000, (i) => i % 7);
      final zip = _zip(
        {'frames/': [], 'frames/000000.jpg': big},
        deflate: {'frames/000000.jpg'},
        comment: 'made by a test',
      );
      final files = readZip(zip);
      expect(files.keys, ['frames/000000.jpg']);
      expect(files['frames/000000.jpg'], big);
    });

    test('rejects what is not a zip', () {
      expect(
        () => readZip(Uint8List.fromList(List.filled(64, 0))),
        throwsFormatException,
      );
      final zip = _zip({'a.jpg': List.filled(100, 9)});
      expect(
        () => readZip(Uint8List.sublistView(zip, 0, zip.length ~/ 2)),
        throwsFormatException,
      );
    });

    test('framesFromZip orders frames as the metadata lists them', () {
      final zip = _zip({
        '000001.jpg': [2],
        '000000.jpg': [1],
      });
      expect(framesFromZip(zip, ['000000.jpg', '000001.jpg']), [
        [1],
        [2],
      ]);
      expect(() => framesFromZip(zip, ['000002.jpg']), throwsFormatException);
    });

    test('clipFromZip unpacks off the main isolate', () async {
      final zip = _zip({
        '000000.jpg': [1],
        '000001.jpg': [2, 2],
      });
      final clip = await clipFromZip(
        zip,
        const UgoiraMeta(
          zip: 'z',
          frames: [
            UgoiraFrame('000000.jpg', 30),
            UgoiraFrame('000001.jpg', 90),
          ],
        ),
      );
      expect(clip.frames, [
        [1],
        [2, 2],
      ]);
      expect(clip.timeline.total, 120);
      expect(clip.position, 0);
    });
  });

  group('UgoiraTimeline', () {
    test('each frame stays for its own delay', () {
      final tl = UgoiraTimeline([100, 40, 260]);
      expect(tl.length, 3);
      expect(tl.total, 400);
      expect(tl.frameAt(0), 0);
      expect(tl.frameAt(99.9), 0);
      expect(tl.frameAt(100), 1);
      expect(tl.frameAt(139), 1);
      expect(tl.frameAt(140), 2);
      expect(tl.frameAt(399), 2);
      expect(tl.startOf(2), 140);
      expect(tl.endOf(2), 400);
    });

    test('loops', () {
      final tl = UgoiraTimeline([100, 40, 260]);
      expect(tl.frameAt(400), 0);
      expect(tl.frameAt(520), 1);
      expect(tl.frameAt(4000 + 150), 2);
      expect(tl.frameAt(-10), 2);
    });

    test('a zero delay still gets a moment on screen', () {
      final tl = UgoiraTimeline([0, 50]);
      expect(tl.total, UgoiraTimeline.minDelay + 50);
      expect(tl.frameAt(0), 0);
      expect(tl.frameAt(UgoiraTimeline.minDelay.toDouble()), 1);
    });

    test('a single frame is always frame 0', () {
      final tl = UgoiraTimeline([80]);
      expect(tl.frameAt(0), 0);
      expect(tl.frameAt(1234), 0);
    });
  });

  group('ugoiraNeedsLarge', () {
    test('small uploads already are the 600 zip', () {
      expect(ugoiraNeedsLarge(width: 500, height: 500, needPx: 1500), isFalse);
    });

    test('a phone showing a big upload full width wants the large zip', () {
      expect(ugoiraNeedsLarge(width: 1920, height: 1080, needPx: 1206), isTrue);
    });

    test('a small view of a big upload is fine at 600', () {
      expect(ugoiraNeedsLarge(width: 1920, height: 1080, needPx: 700), isFalse);
    });
  });

  group('UgoiraMeta', () {
    test('app API: frames, delays and the uploaded-size zip', () {
      final m = UgoiraMeta.fromAppJson({
        'ugoira_metadata': {
          'zip_urls': {
            'medium': 'https://i.pximg.net/img-zip-ugoira/img/2024/01/01/00/00/00/123_ugoira600x600.zip',
          },
          'frames': [
            {'file': '000000.jpg', 'delay': 70},
            {'file': '000001.jpg', 'delay': 120},
          ],
        },
      });
      expect(m.zip, endsWith('123_ugoira600x600.zip'));
      expect(m.zipLarge, endsWith('123_ugoira1920x1080.zip'));
      expect(m.frames.map((f) => f.file), ['000000.jpg', '000001.jpg']);
      expect(m.frames.map((f) => f.delay), [70, 120]);
    });

    test('web: src and originalSrc', () {
      final m = UgoiraMeta.fromWebJson({
        'src': 'https://i.pximg.net/img-zip-ugoira/img/x/123_ugoira600x600.zip',
        'originalSrc':
            'https://i.pximg.net/img-zip-ugoira/img/x/123_ugoira1920x1080.zip',
        'mime_type': 'image/jpeg',
        'frames': [
          {'file': '000000.jpg', 'delay': 50},
        ],
      });
      expect(m.zip, endsWith('600x600.zip'));
      expect(m.zipLarge, endsWith('1920x1080.zip'));
      expect(m.frames.single.delay, 50);
    });
  });
}
