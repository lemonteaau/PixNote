import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../api/models.dart';
import '../image/ugoira.dart';
import '../state/session.dart';

/// Plays an ugoira over its still first frame, which the caller draws
/// underneath with the same [fit] and [alignment]. Nothing is painted until
/// a frame is decoded, so the switch from the still is seamless; failures
/// leave the still alone, without a message.
///
/// Each frame stays for its own delay, looping. Playback holds while the
/// view is off screen, while its page is not the top route (the viewer or a
/// sheet is over it), under a disabled [TickerMode] (a page pushed on top,
/// a Hero in flight) and while the app is in the background, and resumes
/// where it stopped.
///
/// Frames stay compressed in the [UgoiraClip] and decode at the drawn size
/// a few frames ahead; all of them stay decoded only if they fit in
/// [_decodedBudget].
class UgoiraView extends StatefulWidget {
  const UgoiraView({
    super.key,
    required this.illust,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    @visibleForTesting this.loadClip,
  });

  final Illust illust;
  final BoxFit fit;
  final Alignment alignment;

  /// Replaces [UgoiraClips.load] (given the drawn width in device pixels).
  final Future<UgoiraClip> Function(double needPx)? loadClip;

  @override
  State<UgoiraView> createState() => _UgoiraViewState();
}

class _UgoiraViewState extends State<UgoiraView>
    with SingleTickerProviderStateMixin {
  static const _decodedBudget = 64 * 1024 * 1024;
  static const _lookahead = 3;

  /// A gap between ticks longer than this is a pause (muted ticker, app in
  /// the background), not playing time.
  static const _resumeGap = 250.0;

  late final Ticker _ticker = createTicker(_tick);
  final _shown = ValueNotifier<ui.Image?>(null);

  UgoiraClip? _clip;
  bool _loading = false;
  bool _failed = false;
  int _gen = 0;
  int _targetWidth = 0;

  final _decoded = <int, ui.Image>{};
  final _decoding = <int>{};
  bool? _keepAll;
  bool _parked = false;

  int? _shownIndex;

  /// The next frame, when it is due but not decoded yet.
  int? _waiting;
  double _pos = 0;
  double? _lastMs;
  double? _seek;
  bool _wasCurrent = true;

  ModalRoute<Object?>? _route;
  Size _screen = Size.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _screen = MediaQuery.sizeOf(context);
    final parked = !TickerMode.valuesOf(context).enabled;
    if (parked != _parked) {
      _parked = parked;
      if (parked) _dropDecoded(keepShown: true);
    }
  }

  @override
  void didUpdateWidget(UgoiraView old) {
    super.didUpdateWidget(old);
    if (old.illust.id != widget.illust.id) _reset();
  }

  @override
  void dispose() {
    _gen++;
    _ticker.dispose();
    _dropDecoded(keepShown: false);
    _shown.dispose();
    super.dispose();
  }

  void _reset() {
    _gen++;
    if (_ticker.isActive) _ticker.stop();
    _dropDecoded(keepShown: false);
    _shown.value = null;
    _clip = null;
    _loading = false;
    _failed = false;
    _keepAll = null;
    _shownIndex = null;
    _waiting = null;
    _pos = 0;
    _lastMs = null;
    _seek = null;
  }

  void _dropDecoded({required bool keepShown}) {
    final keep = keepShown ? _shownIndex : null;
    _decoded.removeWhere((i, img) {
      if (i == keep) return false;
      img.dispose();
      return true;
    });
    if (!keepShown) _shownIndex = null;
  }

  // ---- loading ----

  void _start(double needPx, int targetWidth) {
    if (_loading || _clip != null || _failed) return;
    _loading = true;
    _targetWidth = targetWidth;
    final gen = _gen;
    final load =
        widget.loadClip?.call(needPx) ??
        UgoiraClips.load(
          widget.illust,
          needPx: needPx,
          fetchMeta: (id) => source.ugoiraMeta(id),
        );
    load.then(
      (clip) {
        if (!mounted || gen != _gen) return;
        _clip = clip;
        _loading = false;
        if (clip.frames.isEmpty) return;
        // Start where another view of the clip got to (usually 0).
        _seek = clip.position;
        _want(clip.timeline.frameAt(clip.position));
        _ticker.start();
      },
      onError: (Object _) {
        if (gen != _gen) return;
        _loading = false;
        _failed = true;
      },
    );
  }

  /// Decode [from] and the few frames after it.
  void _want(int from) {
    final clip = _clip;
    if (clip == null || _parked) return;
    final n = clip.frames.length;
    for (var k = 0; k <= _lookahead && k < n; k++) {
      _decode((from + k) % n);
    }
  }

  /// Whether frame [i] is worth keeping decoded: it is next to the frame
  /// being waited for, or to the one on screen.
  bool _inWindow(int i) {
    if (_keepAll ?? false) return true;
    final clip = _clip;
    if (clip == null) return false;
    final from = _waiting ?? _seekFrame ?? _shownIndex;
    if (from == null) return true;
    final n = clip.frames.length;
    return (i - from) % n <= _lookahead;
  }

  int? get _seekFrame {
    final s = _seek;
    return s == null ? null : _clip!.timeline.frameAt(s);
  }

  Future<void> _decode(int i) async {
    final clip = _clip;
    if (clip == null || _decoded.containsKey(i) || !_decoding.add(i)) return;
    final gen = _gen;
    final target = _targetWidth;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(clip.frames[i]);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) => w <= target
            ? ui.TargetImageSize(width: w, height: h)
            : ui.TargetImageSize(width: target),
      );
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted || gen != _gen || _parked || !_inWindow(i)) {
        image.dispose();
        return;
      }
      _keepAll ??=
          clip.frames.length * image.width * image.height * 4 <= _decodedBudget;
      _decoded[i]?.dispose();
      _decoded[i] = image;
    } catch (_) {
      // A frame that will not decode: stop on what is showing.
      if (gen == _gen) {
        _failed = true;
        if (_ticker.isActive) _ticker.stop();
      }
    } finally {
      if (gen == _gen) _decoding.remove(i);
    }
  }

  // ---- playback ----

  void _tick(Duration elapsed) {
    final clip = _clip;
    if (clip == null) return;
    final now = elapsed.inMicroseconds / 1000;
    var dt = _lastMs == null ? 0.0 : now - _lastMs!;
    _lastMs = now;
    if (dt > _resumeGap) dt = 0;

    final current = _route?.isCurrent ?? true;
    if (!current) {
      _wasCurrent = false;
      return;
    }
    if (!_wasCurrent) {
      // Back from the viewer: continue from where it got to.
      _wasCurrent = true;
      _seek = clip.position;
    }

    final tl = clip.timeline;
    final seek = _seek;
    if (seek != null) {
      final f = tl.frameAt(seek);
      if (f != _shownIndex) {
        final image = _decoded[f];
        if (image == null) {
          _want(f);
          return;
        }
        _show(f, image);
      }
      _pos = seek;
      _seek = null;
      return;
    }

    final shown = _shownIndex!;
    if (tl.length < 2 || dt == 0) return;
    final next = _pos + dt;
    final f = tl.frameAt(next);
    if (f != shown) {
      // Off screen (scrolled away): hold, keeping the time where it is.
      if (!_onScreen()) return;
      final image = _decoded[f];
      if (image == null) {
        // Not decoded yet: keep this frame up until it is, without
        // skipping ahead.
        _waiting = f;
        _want(f);
        _pos = tl.endOf(shown) - 0.01;
        clip.position = _pos;
        return;
      }
      _show(f, image);
    }
    _pos = next % tl.total;
    clip.position = _pos;
  }

  void _show(int f, ui.Image image) {
    _shownIndex = f;
    _waiting = null;
    _shown.value = image;
    if (!(_keepAll ?? false)) {
      _decoded.removeWhere((i, img) {
        if (i == f || _inWindow(i)) return false;
        img.dispose();
        return true;
      });
    }
    _want(f + 1);
  }

  bool _onScreen() {
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return false;
    final r = MatrixUtils.transformRect(
      ro.getTransformTo(null),
      Offset.zero & ro.size,
    );
    return r.overlaps(Offset.zero & _screen);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        final box = c.biggest;
        final w = box.width.isFinite ? box.width : _screen.width;
        final h = box.height.isFinite ? box.height : w;
        final aspect = widget.illust.aspect;
        // Width the frame is drawn at.
        final drawn = widget.fit == BoxFit.cover
            ? (h / aspect > w ? h / aspect : w)
            : (h / aspect < w ? h / aspect : w);
        final needPx = drawn * dpr;
        // Same 240 px steps as pixivImage.
        final target = ((needPx / 240).ceil() * 240).clamp(240, 2400);
        _start(needPx, target);
        return RepaintBoundary(
          child: CustomPaint(
            size: Size(w, h),
            painter: _FramePainter(_shown, widget.fit, widget.alignment),
          ),
        );
      },
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.frame, this.fit, this.alignment) : super(repaint: frame);

  final ValueListenable<ui.Image?> frame;
  final BoxFit fit;
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final image = frame.value;
    if (image == null) return;
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: image,
      fit: fit,
      alignment: alignment,
      filterQuality: FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.frame != frame || old.fit != fit || old.alignment != alignment;
}
