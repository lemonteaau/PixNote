import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../api/models.dart';

/// One image of the player: page [page] of [illust].
@immutable
class Slide {
  const Slide(this.illust, this.page);

  final Illust illust;
  final int page;

  /// The page's URLs, or null while an incomplete work (a web preview that
  /// only carries its first page) hasn't been filled in.
  ImageUrls? get urls => page < illust.pages.length ? illust.pages[page] : null;

  /// What plays: the `large` tier (master1200), never the original.
  String get url => urls?.regular ?? '';
}

/// A cancellable load whose result stays valid until [dispose].
abstract class SlideLoad<T> {
  Future<T> get ready;
  void dispose();
}

/// What a page of the feed brought: every illustration it holds so far (the
/// controller skips those it already has) and whether there is more.
@immutable
class PlayerBatch {
  const PlayerBatch(this.illusts, {required this.hasMore});
  final List<Illust> illusts;
  final bool hasMore;
}

/// Why playback stopped on its own.
enum PlayerError {
  /// The next page of the feed didn't load.
  loadMore,

  /// Thirty images in a row failed or were filtered out.
  nothingPlayable,
}

class _Buffered<T> {
  final ready = Completer<T?>();
  SlideLoad<T>? load;
  T? image;
  bool loading = false;

  void dispose() {
    load?.dispose();
    if (!ready.isCompleted) ready.complete(null);
  }
}

/// The player's flat sequence of images, grouped by work for the two paging
/// axes (works up and down, a work's pages left and right), with the
/// countdown that moves it on.
///
/// Owns a bounded buffer: at most six images held, three loading at once,
/// in order of what is needed next. Everything else stays in the disk cache.
///
/// Adapted from Pixes' SlideshowController.
class PlayerController<T> extends ChangeNotifier {
  PlayerController({
    required List<Illust> illusts,
    required this.load,
    required this.fetchMore,
    bool hasMore = true,
    Duration interval = const Duration(seconds: 5),
    this.waitForImageLoad = true,
    DateTime Function()? now,
  }) : _moreToFetch = hasMore,
       _interval = interval,
       _remaining = interval,
       _now = now ?? DateTime.now {
    _append(illusts);
  }

  /// Starts loading a slide's image.
  final SlideLoad<T> Function(Slide slide) load;

  /// Asks the feed for its next page.
  final Future<PlayerBatch> Function() fetchMore;

  /// While playing, wait for an image that is still loading; off, skip it.
  bool waitForImageLoad;

  final DateTime Function() _now;
  final _slides = <Slide>[];
  final _works = <List<int>>[];
  final _workIndices = <int>[];
  final _seen = <int>{};
  final _failed = <int>{};
  final _buffer = <int, _Buffered<T>>{};
  bool _moreToFetch;
  Future<bool>? _pageRequest;
  Timer? _timer;
  Duration _interval;
  Duration _remaining;
  DateTime? _startedAt;
  int _index = -1;
  int _navigation = 0;
  int _target = 0;
  bool _disposed = false;
  bool _active = true;
  bool _interacting = false;
  bool _automaticNavigation = false;

  bool playing = true;

  /// Moving to [targetIndex]: its image is loading.
  bool busy = false;

  /// Played to the end of the feed.
  bool ended = false;
  PlayerError? error;

  /// The image on screen.
  T? image;

  /// Bumped whenever the countdown starts or stops, so a progress animation
  /// knows to start again from [progress].
  int countdownRevision = 0;

  Slide? get current => _index < 0 ? null : _slides[_index];
  bool get hasMore => _moreToFetch;
  bool get disposed => _disposed;

  /// The works in order, those fetched along the way included.
  List<Illust> get illusts => [
    for (final pages in _works) _slides[pages.first].illust,
  ];

  int get currentIndex => _index;

  /// The slide being moved to while [busy], otherwise the current one.
  int get targetIndex => busy ? _target : _index;
  Duration get interval => _interval;
  int get workCount => _works.length;
  int get slideCount => _slides.length;
  int workOf(int index) => _workIndices[index];
  List<int> pagesOf(int work) => List.unmodifiable(_works[work]);
  Slide slideAt(int index) => _slides[index];
  T? imageAt(int index) => _buffer[index]?.image;
  bool failedAt(int index) => _failed.contains(index);
  bool get countdownRunning => _startedAt != null;

  /// The first slide of the work [illustId], if it is in the sequence.
  int? firstSlideOf(int illustId) {
    for (final pages in _works) {
      if (_slides[pages.first].illust.id == illustId) return pages.first;
    }
    return null;
  }

  Duration get remaining {
    final start = _startedAt;
    final elapsed = start == null ? Duration.zero : _now().difference(start);
    final micros = (_remaining - elapsed).inMicroseconds;
    return Duration(microseconds: micros.clamp(0, _interval.inMicroseconds));
  }

  /// How much of the current image's time has passed, 0–1.
  double get progress =>
      1 - remaining.inMicroseconds / _interval.inMicroseconds;

  /// How many images a work has. A web preview carries only its first page;
  /// the rest are filled in when they are reached ([replaceIllust]).
  static int slidesOf(Illust illust) =>
      math.max(1, math.max(illust.pages.length, illust.pageCount));

  void _append(List<Illust> illusts) {
    for (final illust in illusts) {
      if (!_seen.add(illust.id)) continue;
      final pages = <int>[];
      for (var page = 0; page < slidesOf(illust); page++) {
        pages.add(_slides.length);
        _workIndices.add(_works.length);
        _slides.add(Slide(illust, page));
      }
      _works.add(pages);
    }
  }

  /// The full work, once loaded, for every slide of it. The number of slides
  /// stays as it was; a page the work turns out not to have fails to load
  /// and is skipped.
  void replaceIllust(Illust illust) {
    if (_disposed) return;
    var changed = false;
    for (final pages in _works) {
      if (_slides[pages.first].illust.id != illust.id) continue;
      for (final i in pages) {
        _slides[i] = Slide(illust, _slides[i].page);
      }
      changed = true;
      break;
    }
    if (changed) notifyListeners();
  }

  Future<bool> _fetchPage() {
    final pending = _pageRequest;
    if (pending != null) return pending;
    if (!_moreToFetch || _disposed) return Future.value(false);
    final request = () async {
      try {
        final page = await fetchMore();
        if (_disposed) return false;
        _append(page.illusts);
        _moreToFetch = page.hasMore;
        notifyListeners();
        return true;
      } catch (_) {
        if (!_disposed) error = PlayerError.loadMore;
        return false;
      }
    }();
    _pageRequest = request;
    request.whenComplete(() => _pageRequest = null);
    return request;
  }

  void _fillBuffer(int target, {bool fetchMore = true}) {
    if (_disposed || target < 0 || target >= _slides.length) return;
    final work = workOf(target);
    // The target first, then what autoplay shows next and the next work a
    // swipe up reaches, then a step back. Six at most, the image still on
    // screen included while another loads.
    final wanted = <int>{
      target,
      if (_index >= 0) _index,
      if (target + 1 < _slides.length) target + 1,
      if (work + 1 < _works.length) _works[work + 1].first,
      if (target + 2 < _slides.length) target + 2,
      if (target > 0) target - 1,
      if (work > 0) _works[work - 1].first,
      if (target + 3 < _slides.length) target + 3,
    }.take(6).toSet();
    for (final index in _buffer.keys.toList()) {
      if (!wanted.contains(index) || _failed.contains(index)) {
        _buffer.remove(index)!.dispose();
      }
    }
    // Put back in priority order so a newly chosen image jumps the queue.
    final ordered = <int, _Buffered<T>>{};
    for (final index in wanted) {
      if (!_failed.contains(index)) {
        ordered[index] = _buffer[index] ?? _Buffered<T>();
      }
    }
    _buffer
      ..clear()
      ..addAll(ordered);
    _pumpLoads();
    if (fetchMore &&
        _slides.length - target <= 4 &&
        error == null &&
        _active) {
      unawaited(
        _fetchPage().then((loaded) {
          // No second request from here: a page that brought nothing new
          // would otherwise ask again at once, for ever.
          if (loaded && !_disposed) {
            _fillBuffer(busy ? _target : _index, fetchMore: false);
          }
        }),
      );
    }
  }

  void _pumpLoads() {
    if (_disposed || !_active) return;
    var running = _buffer.values.where((e) => e.loading).length;
    for (final item in _buffer.entries.toList()) {
      if (running >= 3) break;
      final entry = item.value;
      if (entry.load != null || entry.ready.isCompleted) continue;
      running++;
      entry.loading = true;
      try {
        final started = load(_slides[item.key]);
        entry.load = started;
        started.ready.then(
          (value) => _loaded(item.key, entry, value),
          onError: (Object _) => _loaded(item.key, entry, null),
        );
      } catch (_) {
        scheduleMicrotask(() => _loaded(item.key, entry, null));
      }
    }
  }

  void _loaded(int index, _Buffered<T> entry, T? value) {
    if (_disposed || _buffer[index] != entry) return;
    entry.loading = false;
    entry.image = value;
    if (value == null) _failed.add(index);
    entry.ready.complete(value);
    _pumpLoads();
    notifyListeners();
  }

  /// After a failed image: forget it failed, so going back to it tries
  /// again.
  void retryFailed() {
    _failed.clear();
    if (_index >= 0) _fillBuffer(_index);
  }

  Future<void> next({bool automatic = false}) {
    if (ended) return Future.value();
    return _moveTo(_index + 1, automatic: automatic);
  }

  Future<void> goTo(int index) => _moveTo(index);

  Future<void> previousWork() {
    if (_index < 0 || workOf(_index) == 0) return Future.value();
    return goTo(_works[workOf(_index) - 1].first);
  }

  Future<void> nextWork() {
    if (_index < 0) return next();
    final work = workOf(_index);
    return goTo(work + 1 < workCount ? _works[work + 1].first : _slides.length);
  }

  Future<void> _moveTo(int index, {bool automatic = false}) async {
    if (_disposed || !_active || index < 0) return;
    if (automatic && (!playing || _interacting || busy)) return;
    final navigation = ++_navigation;
    final direction = index < _index ? -1 : 1;
    _automaticNavigation = automatic;
    _stopClock();
    busy = true;
    ended = false;
    error = null;
    _target = index;
    notifyListeners();
    var skipped = 0;
    try {
      while (!_disposed && navigation == _navigation && _active) {
        if (skipped >= 30) {
          error = PlayerError.nothingPlayable;
          playing = false;
          break;
        }
        if (index < 0) break;
        if (index >= _slides.length) {
          if (!_moreToFetch) {
            ended = true;
            playing = false;
            break;
          }
          if (!await _fetchPage()) {
            playing = false;
            break;
          }
          skipped++;
          continue;
        }
        _target = index;
        _fillBuffer(index);
        if (automatic &&
            !waitForImageLoad &&
            !_buffer[index]!.ready.isCompleted) {
          index += direction;
          skipped++;
          continue;
        }
        final decoded = _failed.contains(index)
            ? null
            : await _buffer[index]!.ready.future;
        if (_disposed || navigation != _navigation || !_active) return;
        if (decoded == null) {
          index += direction;
          skipped++;
          continue;
        }
        _index = index;
        image = decoded;
        _remaining = _interval;
        _fillBuffer(index);
        break;
      }
    } finally {
      if (!_disposed && navigation == _navigation) {
        busy = false;
        _automaticNavigation = false;
        _startClock();
        notifyListeners();
      }
    }
  }

  void _stopClock() {
    _remaining = remaining;
    _startedAt = null;
    _timer?.cancel();
    countdownRevision++;
  }

  void _startClock() {
    _timer?.cancel();
    if (!_disposed &&
        _active &&
        playing &&
        !busy &&
        !ended &&
        !_interacting &&
        image != null) {
      _startedAt = _now();
      _timer = Timer(_remaining, () {
        _startedAt = null;
        _remaining = Duration.zero;
        unawaited(next(automatic: true));
      });
    }
    countdownRevision++;
  }

  void _cancelAutomaticNavigation() {
    if (!_automaticNavigation) return;
    _navigation++;
    _automaticNavigation = false;
    busy = false;
    _target = _index;
    if (_index >= 0) _fillBuffer(_index);
  }

  /// Holds the countdown from a finger going down until a swipe settles. A
  /// finished swipe starts the next image's full time; a pause tap keeps
  /// what was left.
  void setInteracting(bool value, {bool resetCountdown = false}) {
    if (_disposed) return;
    _stopClock();
    _interacting = value;
    if (value) _cancelAutomaticNavigation();
    if (resetCountdown) _remaining = _interval;
    _startClock();
    notifyListeners();
  }

  void togglePlaying() {
    if (_disposed) return;
    _stopClock();
    playing = !playing;
    if (!playing) _cancelAutomaticNavigation();
    if (playing && (image == null || error != null || ended)) {
      ended = false;
      unawaited(next());
    } else {
      _startClock();
      notifyListeners();
    }
  }

  void setInterval(Duration value) {
    if (value < const Duration(seconds: 1) ||
        value > const Duration(seconds: 60) ||
        _disposed) {
      return;
    }
    _stopClock();
    _interval = value;
    _remaining = value;
    _startClock();
    notifyListeners();
  }

  void setWaitForImageLoad(bool value) {
    if (_disposed || waitForImageLoad == value) return;
    waitForImageLoad = value;
    notifyListeners();
  }

  /// Off while another page covers the player or the app is in the
  /// background: the countdown and new loads wait.
  void setActive(bool value) {
    if (_active == value || _disposed) return;
    _stopClock();
    _active = value;
    if (!value) {
      _navigation++;
      busy = false;
      _automaticNavigation = false;
    } else {
      _pumpLoads();
      if (image == null || _target != _index) {
        unawaited(goTo(_target));
      } else {
        _startClock();
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _navigation++;
    _timer?.cancel();
    for (final entry in _buffer.values) {
      entry.dispose();
    }
    _buffer.clear();
    super.dispose();
  }
}
