import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../api/models.dart';
import '../image/pixiv_image.dart';
import 'player_controller.dart';

/// The provider a slide is shown with: the `large` tier decoded at the size
/// it is drawn at on [viewport] (contained), never the original.
ImageProvider slideProvider(
  ImageUrls urls,
  Illust illust,
  int page, {
  required Size viewport,
  required double dpr,
}) {
  final w = urls.width ?? (page == 0 ? illust.width : 0);
  final h = urls.height ?? (page == 0 ? illust.height : 0);
  var shown = viewport.width;
  if (w > 0 && h > 0 && viewport.height > 0) {
    // Taller than the screen: the height limits it.
    shown = math.min(viewport.width, viewport.height * w / h);
  }
  return pixivImage(urls.regular, logicalWidth: shown, dpr: dpr);
}

/// Loads a slide's image into the image cache and keeps it there (a live
/// stream listener) until disposed, so the page shows it at once.
///
/// [resolve] gives the provider; it may first fetch the rest of a work that
/// only carried its first page.
class ProviderLoad implements SlideLoad<ImageProvider> {
  ProviderLoad(Future<ImageProvider> Function() resolve) {
    unawaited(_start(resolve));
  }

  final _ready = Completer<ImageProvider>();
  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _disposed = false;

  @override
  Future<ImageProvider> get ready => _ready.future;

  Future<void> _start(Future<ImageProvider> Function() resolve) async {
    final ImageProvider provider;
    try {
      provider = await resolve();
    } catch (e, s) {
      _fail(e, s);
      return;
    }
    if (_disposed) return;
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        info.dispose();
        if (!_ready.isCompleted) _ready.complete(provider);
      },
      onError: _fail,
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _fail(Object e, StackTrace? s) {
    if (!_ready.isCompleted) _ready.completeError(e, s);
  }

  @override
  void dispose() {
    _disposed = true;
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _fail(StateError('cancelled'), null);
  }
}
