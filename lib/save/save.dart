import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/models.dart';
import '../feed/work_menu.dart' show copyWorkLink, workUrl;
import '../image/pixiv_image.dart';
import '../image/ugoira.dart';
import '../l10n/l10n.dart';
import '../state/session.dart';
import '../widgets/toast.dart';
import 'gif.dart';

/// Saving a work's pictures and handing them to the system's share sheet.
///
/// Phones save into Photos (Android: the PixNote album); computers ask for a
/// place on disk. Jobs run one after another and keep going when the page
/// that started them closes; a toast shows how far they are and cancels them.

/// Where the pictures of one job go.
abstract class PictureSink {
  /// [name] has no extension; [ext] is the format's.
  Future<void> put(String name, String ext, Uint8List bytes);
}

/// Photos turned us down, or there is no room: no point in going on.
class SaveStopped implements Exception {
  const SaveStopped(this.message);
  final String message;
}

class _PhotosSink implements PictureSink {
  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  static Future<PictureSink?> open() async {
    if (!await Gal.requestPermission(toAlbum: _android)) {
      showToast(l10n.photosDenied);
      return null;
    }
    return _PhotosSink();
  }

  @override
  Future<void> put(String name, String ext, Uint8List bytes) async {
    try {
      await Gal.putImageBytes(
        bytes,
        // iOS keeps the name as given, Android adds the extension itself.
        name: _android ? name : '$name.$ext',
        album: _android ? 'PixNote' : null,
      );
    } on GalException catch (e) {
      throw switch (e.type) {
        GalExceptionType.permissionDenied => SaveStopped(l10n.photosDenied),
        GalExceptionType.notEnoughSpace => SaveStopped(l10n.noSpaceLeft),
        _ => e,
      };
    }
  }
}

/// One picture: a save dialog once it is downloaded.
class _DialogSink implements PictureSink {
  @override
  Future<void> put(String name, String ext, Uint8List bytes) async {
    final uri = await FilePicker.saveFile(
      fileName: '$name.$ext',
      bytes: bytes,
      mimeType: mimeOf(ext),
    );
    if (uri == null) throw const SaveCancelled();
  }
}

class _FolderSink implements PictureSink {
  _FolderSink(this.dir);
  final String dir;

  static Future<PictureSink?> open() async {
    final uri = await FilePicker.pickDirectory(dialogTitle: l10n.saveTo);
    return uri == null ? null : _FolderSink(uri.toFilePath());
  }

  @override
  Future<void> put(String name, String ext, Uint8List bytes) async {
    // Never over a file that is already there.
    var file = File('$dir${Platform.pathSeparator}$name.$ext');
    for (var n = 2; file.existsSync(); n++) {
      file = File('$dir${Platform.pathSeparator}$name ($n).$ext');
    }
    await file.writeAsBytes(bytes);
  }
}

class SaveCancelled implements Exception {
  const SaveCancelled();
}

/// Phones save into Photos, computers to disk.
bool get savesToPhotos =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// Opens the place [count] pictures go to; null when the user backs out.
/// Replaced in tests.
@visibleForTesting
Future<PictureSink?> Function(int count) openPictureSink = _openSink;

Future<PictureSink?> _openSink(int count) async {
  if (savesToPhotos) return _PhotosSink.open();
  return count == 1 ? _DialogSink() : _FolderSink.open();
}

/// Loads an image's bytes; replaced in tests.
@visibleForTesting
Future<Uint8List> Function(String url) fetchPicture = (url) =>
    ImageFetcher.instance.fetch(url);

Future<void> _queue = Future.value();

/// Runs [job] after the ones already going.
Future<void> _enqueue(Future<void> Function() job) =>
    _queue = _queue.then((_) => job()).catchError((Object e) {
      debugPrint('save: $e');
      showToast(l10n.saveFailed);
    });

/// The work with all its pages and their originals.
Future<Illust> completeIllust(Illust i) async {
  final complete =
      i.pages.length >= i.pageCount &&
      i.pages.every((p) => p.original.isNotEmpty);
  return complete ? i : source.illustDetail(i);
}

/// Saves [pages] (from 0) of [illust], all of them by default.
Future<void> savePages(Illust illust, {List<int>? pages}) => _enqueue(() async {
  final Illust full;
  try {
    full = await completeIllust(illust);
  } catch (e) {
    showToast(l10n.saveFailed);
    return;
  }
  final list = [
    for (final p in pages ?? List.generate(full.pages.length, (i) => i))
      if (p >= 0 && p < full.pages.length) p,
  ];
  if (list.isEmpty) return;
  final sink = await openPictureSink(list.length);
  if (sink == null) return;

  var cancelled = false;
  String progress(int done) => list.length == 1
      ? l10n.saving
      : l10n.savingProgress(done, list.length);
  final busy = BusyToast(progress(0), onCancel: () => cancelled = true);

  // Downloads run a little ahead; pictures are put away in page order.
  final ahead = <int, Future<Uint8List>>{};
  Future<Uint8List> load(int k) => ahead[k] ??= () {
    final urls = full.pages[list[k]];
    final f = fetchPicture(
      urls.original.isNotEmpty ? urls.original : urls.regular,
    );
    f.ignore();
    return f;
  }();

  var saved = 0, failed = 0;
  String? stopped;
  try {
    for (var k = 0; k < list.length && !cancelled; k++) {
      for (var n = k; n < list.length && n < k + 3; n++) {
        load(n);
      }
      try {
        final bytes = await load(k);
        if (cancelled) break;
        await sink.put(
          '${full.id}_p${list[k]}',
          pictureFormat(bytes) ?? 'jpg',
          bytes,
        );
        saved++;
        busy.text.value = progress(saved);
      } on SaveStopped catch (e) {
        stopped = e.message;
        break;
      } on SaveCancelled {
        cancelled = true;
      } catch (e) {
        debugPrint('save ${full.id}_p${list[k]}: $e');
        failed++;
      } finally {
        ahead.remove(k);
      }
    }
  } finally {
    busy.close();
  }
  if (stopped != null) {
    showToast(stopped);
  } else if (cancelled) {
    if (saved > 0) showToast(l10n.savedBeforeCancel(saved));
  } else if (saved == 0) {
    showToast(l10n.saveFailed);
  } else if (failed > 0) {
    showToast(l10n.savedSome(saved, failed));
  } else {
    showToast(
      savesToPhotos ? l10n.savedToPhotos(saved) : l10n.savedToFolder(saved),
    );
  }
});

/// Saves an ugoira as an animated GIF.
Future<void> saveUgoira(Illust illust) => _enqueue(() async {
  final sink = await openPictureSink(1);
  if (sink == null) return;
  final bytes = await _busyGif(illust);
  if (bytes == null) return;
  try {
    await sink.put('${illust.id}', 'gif', bytes);
  } on SaveStopped catch (e) {
    showToast(e.message);
    return;
  } on SaveCancelled {
    return;
  }
  showToast(savesToPhotos ? l10n.savedToPhotos(1) : l10n.savedToFolder(1));
});

/// Makes the GIF under a cancellable toast; null when it was cancelled.
Future<Uint8List?> _busyGif(Illust illust) async {
  var cancelled = false;
  final busy = BusyToast(
    l10n.makingGifPlain,
    onCancel: () => cancelled = true,
  );
  try {
    return await exportGif(
      illust,
      onProgress: (done, total) =>
          busy.text.value = l10n.makingGif(done * 100 ~/ total),
      cancelled: () => cancelled,
    );
  } on SaveCancelled {
    return null;
  } finally {
    busy.close();
  }
}

/// The ugoira [illust] as a GIF, from its 600×600 frames: at the uploaded
/// size a GIF would easily pass 100 MB.
Future<Uint8List> exportGif(
  Illust illust, {
  void Function(int done, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  final clip = await UgoiraClips.load(
    illust,
    needPx: 1,
    small: true,
    fetchMeta: source.ugoiraMeta,
  );
  final t = clip.timeline;
  return gifFromFrames(
    clip.frames,
    [for (var i = 0; i < t.length; i++) (t.endOf(i) - t.startOf(i)).round()],
    onProgress: onProgress,
    cancelled: cancelled,
  );
}

/// Frames decode with the engine's codecs, off this isolate already; the GIF
/// is written in a background isolate, one frame in flight at a time.
Future<Uint8List> gifFromFrames(
  List<Uint8List> frames,
  List<int> delaysMs, {
  void Function(int done, int total)? onProgress,
  bool Function()? cancelled,
}) async {
  final delays = gifDelays(delaysMs);
  final port = ReceivePort();
  final replies = StreamIterator<dynamic>(port);
  final isolate = await Isolate.spawn(
    _gifWorker,
    port.sendPort,
    onError: port.sendPort,
  );
  Future<dynamic> reply() async {
    if (!await replies.moveNext()) throw StateError('gif worker gone');
    final r = replies.current;
    if (r is List) throw StateError('gif worker: ${r.first}');
    return r;
  }

  try {
    final worker = await reply() as SendPort;
    int? w, h;
    for (var i = 0; i < frames.length; i++) {
      if (cancelled?.call() ?? false) throw const SaveCancelled();
      final codec = await ui.instantiateImageCodec(
        frames[i],
        targetWidth: w,
        targetHeight: h,
      );
      final image = (await codec.getNextFrame()).image;
      w ??= image.width;
      h ??= image.height;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      codec.dispose();
      worker.send((
        w,
        h,
        delays[i],
        TransferableTypedData.fromList([data!.buffer.asUint8List()]),
      ));
      await reply();
      onProgress?.call(i + 1, frames.length);
    }
    worker.send(null);
    final done = await reply() as TransferableTypedData;
    return done.materialize().asUint8List();
  } finally {
    isolate.kill(priority: Isolate.immediate);
    await replies.cancel();
  }
}

void _gifWorker(SendPort main) {
  final port = ReceivePort();
  main.send(port.sendPort);
  GifWriter? gif;
  port.listen((m) {
    if (m is (int, int, int, TransferableTypedData)) {
      final (w, h, delay, data) = m;
      (gif ??= GifWriter(w, h)).addFrame(
        data.materialize().asUint8List(),
        delay,
      );
      main.send(true);
    } else {
      main.send(TransferableTypedData.fromList([gif!.finish()]));
      port.close();
    }
  });
}

/// `png`, `jpg`, `gif` or `webp` from the first bytes; null when unknown.
String? pictureFormat(Uint8List b) {
  bool at(int i, List<int> want) {
    if (b.length < i + want.length) return false;
    for (var k = 0; k < want.length; k++) {
      if (b[i + k] != want[k]) return false;
    }
    return true;
  }

  if (at(0, const [0x89, 0x50, 0x4E, 0x47])) return 'png';
  if (at(0, const [0xFF, 0xD8])) return 'jpg';
  if (at(0, const [0x47, 0x49, 0x46])) return 'gif';
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) &&
      at(8, const [0x57, 0x45, 0x42, 0x50])) {
    return 'webp';
  }
  return null;
}

String mimeOf(String ext) => ext == 'jpg' ? 'image/jpeg' : 'image/$ext';

// ----------------------------------------------------------------- sharing

/// Where the share sheet points on iPad and Mac: [context]'s widget when it
/// is a button, else the middle of the screen's lower part.
Rect _shareOrigin(BuildContext context) {
  final screen = Offset.zero & MediaQuery.sizeOf(context);
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    final r = box.localToGlobal(Offset.zero) & box.size;
    if (r.width > 0 &&
        r.height > 0 &&
        r.height < screen.height / 3 &&
        screen.contains(r.center)) {
      return r.intersect(screen);
    }
  }
  return Rect.fromCenter(
    center: Offset(screen.center.dx, screen.height * 0.7),
    width: 2,
    height: 2,
  );
}

/// Shares the link of [w] through the system's sheet. Linux has none, so
/// there it is copied.
Future<void> shareWork(BuildContext context, Work w) async {
  if (defaultTargetPlatform == TargetPlatform.linux) return copyWorkLink(w);
  final (title, author) = switch (w) {
    IllustWork(:final illust) => (illust.title, illust.author.name),
    NovelWork(:final novel) => (novel.title, novel.author.name),
  };
  final url = workUrl(w);
  final origin = _shareOrigin(context);
  // A bare link on Apple systems: apps there preview it, and some take links
  // but no text. Elsewhere it travels as text, so the title goes with it.
  final apple =
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  try {
    await SharePlus.instance.share(
      apple
          ? ShareParams(uri: Uri.parse(url), sharePositionOrigin: origin)
          : ShareParams(
              text: '$title - $author\n$url',
              subject: title,
              sharePositionOrigin: origin,
            ),
    );
  } catch (e) {
    debugPrint('share: $e');
    await copyWorkLink(w);
  }
}

/// Shares page [page] of [illust] itself: the original, or for an ugoira a
/// GIF.
Future<void> sharePicture(
  BuildContext context,
  Illust illust, {
  int page = 0,
}) async {
  final origin = _shareOrigin(context);
  try {
    final String name;
    final Uint8List? bytes;
    if (illust.isUgoira) {
      name = '${illust.id}';
      bytes = await _busyGif(illust);
    } else {
      var cancelled = false;
      final busy = BusyToast(
        l10n.preparingShare,
        onCancel: () => cancelled = true,
      );
      try {
        final full = await completeIllust(illust);
        final urls = full.pages[page.clamp(0, full.pages.length - 1)];
        final b = await fetchPicture(
          urls.original.isNotEmpty ? urls.original : urls.regular,
        );
        bytes = cancelled ? null : b;
      } finally {
        busy.close();
      }
      name = '${illust.id}_p$page';
    }
    if (bytes == null) return;
    final ext = pictureFormat(bytes) ?? 'jpg';
    final dir = Directory('${(await getTemporaryDirectory()).path}/share');
    // What was shared last time is done with by now.
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final file = File('${dir.path}/$name.$ext');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeOf(ext))],
        sharePositionOrigin: origin,
      ),
    );
  } catch (e) {
    debugPrint('share: $e');
    showToast(l10n.shareFailed);
  }
}
