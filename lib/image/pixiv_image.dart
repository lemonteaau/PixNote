import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../api/direct.dart';
import '../app/motion.dart';
import '../app/theme.dart';
import '../state/settings.dart';

/// Image pipeline (spec §17):
/// - one shared HttpClient with keep-alive, Referer for i.pximg.net;
/// - bytes collected with BytesBuilder (no `List<int>` copies);
/// - disk cache = plain files named by URL hash, async IO only, trimmed in a
///   background isolate to Settings → 存储 → 缓存上限; no database on the UI
///   isolate. A file's mtime is its last use: disk hits are touched in
///   batches off the UI isolate, so the images viewed least recently go first;
/// - big images decoded at display size (see [pixivImage]).
class ImageFetcher {
  ImageFetcher._();
  static final instance = ImageFetcher._();

  final HttpClient _http = HttpClient()
    ..maxConnectionsPerHost = 8
    ..idleTimeout = const Duration(seconds: 20)
    ..connectionTimeout = const Duration(seconds: 15)
    ..autoUncompress = true;

  Directory? _dir;

  /// Pictures kept outside the cache (novels saved for offline reading).
  Future<Uint8List?> Function(String url)? kept;
  final _inFlight = <String, Future<Uint8List>>{};

  /// Bytes on disk: measured by the first trim, then kept up to date with
  /// every write, so the cache is trimmed as soon as it passes the limit.
  int? _total;
  bool _trimming = false;
  int _writtenWhileTrimming = 0;

  /// Cache files read since the last touch; their mtime becomes "now".
  final _hits = <String>{};
  static const _touchBatch = 200;

  int get _limitBytes => Settings.instance.cacheLimitMB.value * 1024 * 1024;

  Future<void> init() async {
    final base = await getApplicationCacheDirectory();
    final dir = Directory('${base.path}/images');
    await dir.create(recursive: true);
    _dir = dir;
    Settings.instance.cacheLimitMB.addListener(_limitChanged);
    // Measure and trim later, off the UI isolate, so start-up is not slowed.
    Timer(const Duration(seconds: 8), _trim);
  }

  void _limitChanged() {
    final t = _total;
    if (t != null && t > _limitBytes) _trim();
  }

  /// Down to 80% of the limit, so a full cache is not trimmed on every write.
  void _trim() {
    final dir = _dir;
    if (dir == null || _trimming) return;
    _trimming = true;
    _writtenWhileTrimming = 0;
    final path = dir.path;
    final max = _limitBytes;
    final target = max * 4 ~/ 5;
    final touched = _hits.toList();
    _hits.clear();
    Isolate.run(() => trimImageCache(path, max, target, touched))
        .then((left) => _total = left + _writtenWhileTrimming)
        .catchError((_) => 0)
        .whenComplete(() => _trimming = false);
  }

  void _hit(String name) {
    _hits.add(name);
    if (_hits.length < _touchBatch || _trimming) return;
    final dir = _dir;
    if (dir == null) return;
    final path = dir.path;
    final names = _hits.toList();
    _hits.clear();
    Isolate.run(() => touchImageCache(path, names)).catchError((_) {});
  }

  void _wrote(int bytes) {
    if (_trimming) _writtenWhileTrimming += bytes;
    final t = _total;
    if (t == null) return;
    _total = t + bytes;
    if (_total! > _limitBytes) _trim();
  }

  /// Settings → 清除图片缓存 emptied the folder.
  void cleared() {
    _hits.clear();
    if (_total != null) _total = 0;
  }

  String _name(String url) => md5.convert(url.codeUnits).toString();

  /// True when [url] is already on disk (for picking a placeholder).
  bool isCachedSync(String url) {
    final d = _dir;
    return d != null && File('${d.path}/${_name(url)}').existsSync();
  }

  // The block body matters: `() => _inFlight.remove(url)` would return the
  // in-flight future itself, and whenComplete would then wait on itself.
  Future<Uint8List> fetch(String url) =>
      _inFlight[url] ??= _fetch(url).whenComplete(() {
        _inFlight.remove(url);
      });

  Future<Uint8List> _fetch(String url) async {
    final dir = _dir;
    final file = dir == null ? null : File('${dir.path}/${_name(url)}');
    if (file != null) {
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          _hit(_name(url));
          return bytes;
        }
      } on FileSystemException {
        // not cached
      }
    }
    final saved = await kept?.call(url);
    if (saved != null) return saved;
    final bytes = await _download(url);
    if (file != null) {
      // Write to a temp name, then rename: a crash never leaves half a file.
      final tmp = File('${file.path}.part');
      unawaited(
        tmp
            .writeAsBytes(bytes, flush: false)
            .then((_) => tmp.rename(file.path))
            .then((_) => _wrote(bytes.length))
            .catchError((_) {}),
      );
    }
    return bytes;
  }

  static const _referer = 'https://app-api.pixiv.net/';
  static const _userAgent = 'PixivAndroidApp/5.0.234 (Android 14.0; PixNote)';

  Future<Uint8List> _download(String url, [int attempt = 0]) async {
    try {
      final uri = Uri.parse(url);
      if (Direct.routesImage(uri)) {
        return await Direct.imageBytes(url, const {
          'Referer': _referer,
          'User-Agent': _userAgent,
        });
      }
      final req = await _http.getUrl(uri);
      req.headers
        ..set(HttpHeaders.refererHeader, _referer)
        ..set(HttpHeaders.userAgentHeader, _userAgent);
      final res = await req.close();
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw _BadStatus('HTTP ${res.statusCode}', uri: Uri.parse(url));
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } catch (e) {
      // A kept-alive connection the server has closed meanwhile is an
      // HttpException too, and the next try goes through.
      if (attempt < 2 && e is! _BadStatus) {
        await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
        return _download(url, attempt + 1);
      }
      rethrow;
    }
  }
}

/// The server answered, and not with the picture: asking again won't help.
class _BadStatus extends HttpException {
  const _BadStatus(super.message, {super.uri});
}

/// Marks cache files as just used (their mtime is the LRU clock).
@visibleForTesting
void touchImageCache(String path, List<String> names) {
  final now = DateTime.now();
  for (final n in names) {
    try {
      File('$path/$n').setLastModifiedSync(now);
    } catch (_) {
      // Trimmed or cleared since it was read.
    }
  }
}

/// Runs in a background isolate. Touches [touched], then, if the folder holds
/// more than [max] bytes, deletes the least recently used files until it is
/// down to [target]. Returns the bytes left.
@visibleForTesting
int trimImageCache(String path, int max, int target, List<String> touched) {
  touchImageCache(path, touched);
  final dir = Directory(path);
  if (!dir.existsSync()) return 0;
  final files = <(File, int, DateTime)>[];
  var total = 0;
  for (final e in dir.listSync(followLinks: false)) {
    if (e is File) {
      try {
        final s = e.statSync();
        files.add((e, s.size, s.modified));
        total += s.size;
      } catch (_) {}
    }
  }
  if (total <= max) return total;
  files.sort((a, b) => a.$3.compareTo(b.$3));
  for (final f in files) {
    if (total <= target) break;
    try {
      f.$1.deleteSync();
      total -= f.$2;
    } catch (_) {}
  }
  return total;
}

/// Raw provider; prefer [pixivImage], which adds resizing.
@immutable
class PixivImage extends ImageProvider<PixivImage> {
  const PixivImage(this.url);

  final String url;

  @override
  Future<PixivImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PixivImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _load(decode),
      scale: 1.0,
      debugLabel: url,
      informationCollector: () => [DiagnosticsProperty('url', url)],
    );
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final bytes = await ImageFetcher.instance.fetch(url);
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      return await decode(buffer);
    } catch (_) {
      // Let the next build try again instead of caching the failure.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is PixivImage && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'PixivImage($url)';
}

/// Thumbnails (≤540 px) decode at their own size: the card is about that
/// wide anyway, and the Hero needs both ends to be the same provider.
ImageProvider thumbImage(String url) => PixivImage(url);

/// Large images decode at the width they are shown at (logical × dpr,
/// rounded up to 240 px steps so nearby sizes share one cache entry).
ImageProvider pixivImage(
  String url, {
  required double logicalWidth,
  required double dpr,
}) {
  final px = ((logicalWidth * dpr) / 240).ceil() * 240;
  return ResizeImage(
    PixivImage(url),
    width: px.clamp(240, 2400),
    policy: ResizeImagePolicy.fit,
  );
}

/// Network image with the spec's loading behaviour (§4 加载): a flat
/// placeholder colour, 200 ms fade-in on first load, no fade when the frame
/// arrives synchronously (memory cache), so going back never flashes.
class NetImage extends StatelessWidget {
  const NetImage(
    this.image, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.placeholder,
    this.fade = true,
    this.width,
    this.height,
  });

  final ImageProvider image;
  final BoxFit fit;
  final Alignment alignment;
  final Color? placeholder;
  final bool fade;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final bg = placeholder ?? Palette.skeletonOf(context);
    return ColoredBox(
      color: bg,
      child: Image(
        image: image,
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        frameBuilder: (context, child, frame, sync) {
          if (sync || !fade) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: Motion.imageFadeIn,
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (context, error, stack) => Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: Palette.text(context, 3),
          ),
        ),
      ),
    );
  }
}
