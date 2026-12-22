import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../author/author_page.dart';
import '../comments/comments_sheet.dart';
import '../detail/carousel.dart' show pageHeroTag;
import '../detail/open.dart';
import '../detail/ugoira_view.dart';
import '../detail/viewer.dart';
import '../feed/feed.dart';
import '../feed/work_menu.dart';
import '../image/pixiv_image.dart';
import '../l10n/l10n.dart';
import '../save/save.dart';
import '../save/save_sheet.dart';
import '../state/bookmarks.dart';
import '../state/history.dart';
import '../state/session.dart';
import '../state/settings.dart';
import '../widgets/action_menu.dart';
import '../widgets/heart.dart';
import 'feed_source.dart';
import 'player_controller.dart';
import 'player_overlay.dart';
import 'slide_image.dart';

/// Plays the illustrations of [feed] full screen, one after another (the
/// player, from Pixes' slideshow). From [startId] when given ("play from
/// here"), else from where the last playback of this feed stopped, else
/// from the top.
Future<void> openPlayer(
  BuildContext context,
  Feed<Work> feed, {
  int? startId,
}) {
  return Navigator.of(context).push(
    PlayerRoute(builder: (_) => PlayerPage(feed: feed, startId: startId)),
  );
}

/// Loads images instead of the network in tests.
@visibleForTesting
SlideLoad<ImageProvider> Function(Slide slide)? debugPlayerLoad;

/// Fades in over the page it came from, which stays where it was.
class PlayerRoute extends PageRoute<void> {
  PlayerRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Duration get transitionDuration => Motion.fadeRoute;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: ScaleTransition(
        scale: eased.drive(Tween(begin: 0.96, end: 1.0)),
        child: child,
      ),
    );
  }
}

/// The player's own timings (§2 motion: pages use the carousel spring when
/// swiped; these are the programmatic moves and the controls).
abstract final class PlayerMotion {
  static const vertical = Duration(milliseconds: 320);
  static const horizontal = Duration(milliseconds: 260);
  static const pageCurve = Curves.easeOutCubic;
  static const controlsFade = Duration(milliseconds: 250);
  static const controlsIdle = Duration(seconds: 3);
  static const afterToggle = Duration(milliseconds: 1500);
  static const pageHint = Duration(milliseconds: 1200);
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, this.feed, this.startId, this.controller})
    : assert(feed != null || controller != null);

  final Feed<Work>? feed;
  final int? startId;

  /// A ready controller instead of one over [feed] (tests). The page
  /// disposes of it either way.
  @visibleForTesting
  final PlayerController<ImageProvider>? controller;

  @override
  State<PlayerPage> createState() => PlayerPageState();
}

class PlayerPageState extends State<PlayerPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final PlayerController<ImageProvider> _c;
  late final PageController _vertical;
  late final AnimationController _countdown;
  late final ValueNotifier<int> _workCount;
  final _controls = ValueNotifier<bool>(true);
  final _pageHint = ValueNotifier<bool>(false);
  final _hearts = GlobalKey<HeartBurstLayerState>();
  final _workKeys = <int, GlobalKey<_WorkPagerState>>{};
  final _details = <int, Future<Illust>>{};

  PlayerController<ImageProvider> get controller => _c;

  Size _viewport = Size.zero;
  double _dpr = 1;
  bool _started = false;
  int? _startAt;

  bool _touching = false;
  bool _scrolling = false;
  bool _didScroll = false;
  bool _syncing = false;
  bool _syncQueued = false;
  bool _sheetOpen = false;
  bool _wasPlaying = true;
  int _countdownRevision = -1;
  int _hintedTarget = -1;
  int? _recordedId;
  int _away = 0;
  bool _wakeHeld = false;

  Timer? _hideTimer;
  Timer? _tapTimer;
  Timer? _pageHintTimer;

  final _pointers = <int, Offset>{};
  double? _pinchStart;
  bool _pinchHandled = false;
  Duration? _lastWheel;
  Duration? _lastWheelPage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _countdown = AnimationController(vsync: this);
    final settings = Settings.instance;
    final feed = widget.feed;
    _c =
        widget.controller ??
        PlayerController<ImageProvider>(
          illusts: illustsOf(feed!),
          hasMore: !feed.loaded || (feed.hasMore && !feed.gaveUp),
          fetchMore: feedPager(feed),
          load: debugPlayerLoad ?? _load,
          interval: Duration(seconds: settings.playerInterval.value),
          waitForImageLoad: settings.playerWaitForLoad.value,
        );
    _c.addListener(_update);
    settings.playerInterval.addListener(_intervalChanged);
    settings.playerWaitForLoad.addListener(_waitChanged);
    _startAt = _startSlide();
    _vertical = PageController(
      initialPage: _startAt == null ? 0 : _c.workOf(_startAt!),
    );
    _workCount = ValueNotifier(_c.workCount);
    _wasPlaying = _c.playing;
    _setImmersive(true);
    _setWake(true);
    _showControls();
  }

  /// "Play from here", else where this feed's last playback stopped.
  int? _startSlide() {
    final id = widget.startId;
    if (id != null) return _c.firstSlideOf(id);
    final feed = widget.feed;
    final at = feed == null ? null : resumeOf(feed);
    if (at == null) return null;
    final first = _c.firstSlideOf(at.illustId);
    if (first == null) return null;
    final pages = _c.pagesOf(_c.workOf(first));
    return pages[at.page.clamp(0, pages.length - 1)];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewport = MediaQuery.sizeOf(context);
    _dpr = MediaQuery.devicePixelRatioOf(context);
    if (!_started) {
      _started = true;
      if (_c.current == null && !_c.busy) {
        final start = _startAt;
        unawaited(start == null ? _c.next() : _c.goTo(start));
      }
      _syncCountdown();
    }
  }

  // ---- Loading -------------------------------------------------------

  SlideLoad<ImageProvider> _load(Slide slide) => ProviderLoad(() async {
    var illust = slide.illust;
    if (slide.page >= illust.pages.length) illust = await _complete(illust);
    final urls = illust.pages[slide.page];
    if (urls.regular.isEmpty) throw StateError('no image');
    return slideProvider(
      urls,
      illust,
      slide.page,
      viewport: _viewport,
      dpr: _dpr,
    );
  });

  /// The rest of a work that came with only its first page (web previews,
  /// history), once per work.
  Future<Illust> _complete(Illust partial) =>
      _details.putIfAbsent(partial.id, () async {
        try {
          final full = await source.illustDetail(partial);
          if (mounted && !_c.disposed) _c.replaceIllust(full);
          return full;
        } catch (_) {
          _details.remove(partial.id);
          rethrow;
        }
      });

  // ---- Controller → screen ------------------------------------------

  void _update() {
    if (!mounted) return;
    _syncCountdown();
    _recordHistory();
    if (_workCount.value != _c.workCount) _workCount.value = _c.workCount;
    final target = _c.targetIndex;
    if (target != _hintedTarget) {
      final first = _hintedTarget < 0;
      _hintedTarget = target;
      if (!first &&
          target >= 0 &&
          target < _c.slideCount &&
          _c.pagesOf(_c.workOf(target)).length > 1) {
        _flashPageHint();
      }
    }
    if (_c.playing != _wasPlaying) {
      _wasPlaying = _c.playing;
      // Pausing or resuming shows the controls, then leaves the artwork.
      _showControls(delay: PlayerMotion.afterToggle);
    }
    _queuePagerSync();
  }

  void _syncCountdown() {
    if (_countdownRevision == _c.countdownRevision) return;
    _countdownRevision = _c.countdownRevision;
    _countdown.stop();
    _countdown.value = _c.progress.clamp(0.0, 1.0);
    if (_c.countdownRunning) {
      _countdown.animateTo(1, duration: _c.remaining, curve: Curves.linear);
    }
  }

  /// The work on screen goes into the browsing history, as its detail page
  /// would put it. History saves in the background.
  void _recordHistory() {
    final illust = _c.current?.illust;
    if (illust == null || illust.id == _recordedId) return;
    _recordedId = illust.id;
    History.instance.addIllust(illust);
  }

  /// The slide on screen. While the next one loads, the controller's
  /// current slide is still the one before it, so "this work" means the
  /// one being moved to.
  Slide? get shown {
    final target = _c.targetIndex;
    if (target >= 0 && target < _c.slideCount) return _c.slideAt(target);
    return _c.current;
  }

  void _intervalChanged() => _c.setInterval(
    Duration(seconds: Settings.instance.playerInterval.value),
  );

  void _waitChanged() =>
      _c.setWaitForImageLoad(Settings.instance.playerWaitForLoad.value);

  // ---- Controls ------------------------------------------------------

  /// Shows the controls; they fade out again after [delay], playing or
  /// paused, so the artwork is left on its own.
  void _showControls({Duration delay = PlayerMotion.controlsIdle}) {
    _hideTimer?.cancel();
    _controls.value = true;
    _hideTimer = Timer(delay, () {
      if (mounted && !_touching && !_scrolling && !_sheetOpen) {
        _controls.value = false;
      }
    });
  }

  void _hideControls() {
    _hideTimer?.cancel();
    _controls.value = false;
  }

  void _flashPageHint() {
    _pageHintTimer?.cancel();
    _pageHint.value = true;
    _pageHintTimer = Timer(PlayerMotion.pageHint, () {
      if (mounted && !_scrolling) _pageHint.value = false;
    });
  }

  // ---- Pagers --------------------------------------------------------

  void _queuePagerSync() {
    if (_syncQueued || _syncing || _scrolling || _touching || _c.busy) return;
    _syncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncQueued = false;
      if (mounted) unawaited(_syncPagers());
    });
  }

  /// Moves the pagers to the controller's image after autoplay, a key or
  /// the wheel moved it. The countdown waits for the move to finish.
  Future<void> _syncPagers() async {
    final index = _c.currentIndex;
    if (index < 0 ||
        !_vertical.hasClients ||
        !_vertical.position.haveDimensions ||
        _syncing ||
        _scrolling ||
        _touching ||
        _c.busy) {
      return;
    }
    final work = _c.workOf(index);
    final page = _c.pagesOf(work).indexOf(index);
    final verticalMatches = ((_vertical.page ?? 0) - work).abs() < 0.001;
    final horizontalMatches = _workKeys[work]?.currentState?.isAt(page) ?? true;
    if (verticalMatches && horizontalMatches) return;
    _syncing = true;
    _c.setInteracting(true);
    try {
      if (!verticalMatches) {
        await _vertical.animateToPage(
          work,
          duration: PlayerMotion.vertical,
          curve: PlayerMotion.pageCurve,
        );
      }
      if (!mounted || _touching || _scrolling || index != _c.currentIndex) {
        return;
      }
      await _workKeys[work]?.currentState?.showPage(page);
    } finally {
      _syncing = false;
      if (mounted) {
        if (!_touching && !_scrolling) {
          _c.setInteracting(false, resetCountdown: true);
        }
        _queuePagerSync();
      }
    }
  }

  // ---- Gestures ------------------------------------------------------

  void _pointerDown(PointerDownEvent e) {
    if (e.buttons & kBackMouseButton != 0) {
      Navigator.maybePop(context);
      return;
    }
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStart = _span();
      _pinchHandled = false;
    }
    _tapTimer?.cancel();
    _touching = true;
    _didScroll = false;
    _c.setInteracting(true);
  }

  double _span() {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  /// Spreading two fingers opens the image in the zoomable viewer.
  void _pointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    final start = _pinchStart;
    if (start == null || start <= 0 || _pinchHandled || _pointers.length != 2) {
      return;
    }
    if (_span() / start > 1.3) {
      _pinchHandled = true;
      unawaited(_openZoom());
    }
  }

  void _pointerUp(PointerEvent e) {
    if (_pointers.remove(e.pointer) == null) return;
    if (_pointers.length < 2) _pinchStart = null;
    _touching = _pointers.isNotEmpty;
    // Keep the clock held while a tap might still become a double tap.
    _tapTimer?.cancel();
    _tapTimer = Timer(
      kDoubleTapTimeout + const Duration(milliseconds: 30),
      _releaseTouch,
    );
    if (_didScroll && !_scrolling) _releaseTouch();
  }

  void _releaseTouch() {
    _tapTimer?.cancel();
    if (!mounted || _touching || _scrolling || _syncing || _sheetOpen) return;
    _c.setInteracting(false, resetCountdown: _didScroll);
    _didScroll = false;
    _queuePagerSync();
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _scrolling = true;
      _didScroll = true;
      _c.setInteracting(true);
      _hideTimer?.cancel();
    } else if (n is ScrollEndNotification && _scrolling) {
      _scrolling = false;
      // Scroll notifications can arrive during layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _releaseTouch();
        if (_pageHint.value) _flashPageHint();
        // While playing, a swipe shows who made the new work, then gets out
        // of the way. Paused, the artwork stays on its own.
        if (_c.playing || _controls.value) _showControls();
      });
    }
    return false;
  }

  /// The middle of the screen pauses and resumes; anywhere else shows or
  /// hides the controls.
  static Rect pauseZone(Size size) {
    final side = (size.shortestSide * 0.36).clamp(120.0, 200.0);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
  }

  void _tapUp(TapUpDetails d) {
    final size = context.size;
    if (size != null && pauseZone(size).contains(d.localPosition)) {
      _c.togglePlaying();
    } else if (_controls.value) {
      _hideControls();
    } else {
      _showControls();
    }
    _releaseTouch();
  }

  Offset? _doubleTapAt;

  /// Like a short video: a double tap only ever likes, never un-likes.
  void _doubleTap() {
    final at = _doubleTapAt;
    if (at != null) _hearts.currentState?.add(at);
    final illust = shown?.illust;
    if (illust != null) {
      final state = Toggles.instance.illust(illust.id, illust.isBookmarked);
      if (!state.value) {
        unawaited(
          Toggles.instance.toggleIllust(illust.id, illust.isBookmarked),
        );
      }
    }
    _releaseTouch();
  }

  /// A wheel moves one work (or image, sideways) per burst of scrolling;
  /// left to itself a pager would move a few pixels and spring back.
  void _pointerSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      final delta = (event as PointerScrollEvent).scrollDelta;
      // The events' own times: a burst is a run of them close together.
      final now = event.timeStamp;
      final last = _lastWheel;
      final lastPage = _lastWheelPage;
      final newBurst =
          last == null || now - last > const Duration(milliseconds: 250);
      _lastWheel = now;
      if (!newBurst &&
          lastPage != null &&
          now - lastPage < const Duration(milliseconds: 800)) {
        return;
      }
      if (delta.dy.abs() >= delta.dx.abs()) {
        if (delta.dy == 0) return;
        _lastWheelPage = now;
        unawaited(delta.dy > 0 ? _c.nextWork() : _c.previousWork());
      } else {
        _lastWheelPage = now;
        _horizontal(delta.dx > 0 ? 1 : -1);
      }
      _queuePagerSync();
    });
  }

  void _horizontal(int offset) {
    final index = _c.currentIndex;
    if (index < 0) return;
    final pages = _c.pagesOf(_c.workOf(index));
    final target = pages.indexOf(index) + offset;
    if (target >= 0 && target < pages.length) {
      unawaited(_c.goTo(pages[target]));
    }
  }

  /// Through the current work's images first, then on to the next or
  /// previous work.
  void _step(int offset) {
    final index = _c.currentIndex;
    if (index < 0) return;
    final pages = _c.pagesOf(_c.workOf(index));
    final target = pages.indexOf(index) + offset;
    if (target >= 0 && target < pages.length) {
      unawaited(_c.goTo(pages[target]));
    } else {
      unawaited(offset > 0 ? _c.nextWork() : _c.previousWork());
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final repeat = e is KeyRepeatEvent;
    if (key == LogicalKeyboardKey.escape ||
        (key == LogicalKeyboardKey.arrowLeft &&
            HardwareKeyboard.instance.isAltPressed)) {
      if (!repeat) Navigator.maybePop(context);
      return KeyEventResult.handled;
    }
    VoidCallback? action;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.keyJ) {
      action = () => unawaited(_c.nextWork());
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.keyK) {
      action = () => unawaited(_c.previousWork());
    } else if (key == LogicalKeyboardKey.arrowRight) {
      action = () => _step(1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      action = () => _step(-1);
    } else if (key == LogicalKeyboardKey.space && !repeat) {
      action = _c.togglePlaying;
    } else if (key == LogicalKeyboardKey.keyL && !repeat) {
      action = _toggleLike;
    }
    if (action == null) {
      return key == LogicalKeyboardKey.space
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    action();
    _queuePagerSync();
    return KeyEventResult.handled;
  }

  void _toggleLike() {
    final illust = shown?.illust;
    if (illust == null) return;
    unawaited(Toggles.instance.toggleIllust(illust.id, illust.isBookmarked));
  }

  // ---- Elsewhere -----------------------------------------------------

  /// Another page on top: playback, the screen lock and full screen wait
  /// until every page opened from here is closed again.
  Future<void> _whileAway(Future<void> Function() show) async {
    if (_away++ == 0) {
      _hideTimer?.cancel();
      _c.setActive(false);
      _setImmersive(false);
      _setWake(false);
    }
    try {
      await show();
    } finally {
      if (--_away == 0 && mounted) {
        _setImmersive(true);
        _setWake(true);
        _c.setActive(true);
        // A viewer closing restores the system bars when its fly-back ends.
        Timer(const Duration(milliseconds: 400), () {
          if (mounted && _away == 0) _setImmersive(true);
        });
      }
    }
  }

  static String heroTagOf(Illust illust) => 'player/${illust.id}';

  void openAuthor(Author author) => unawaited(
    _whileAway(() => pushPage<void>(context, (_) => AuthorPage(author: author))),
  );

  void openDetails(Illust illust) => unawaited(
    _whileAway(() => openIllust(context, illust, heroTag: heroTagOf(illust))),
  );

  void openComments(Illust illust) => unawaited(
    _whileAway(
      () => showComments(
        context,
        id: illust.id,
        novel: false,
        count: illust.totalComments,
        authorId: illust.author.id,
      ),
    ),
  );

  Future<void> _openZoom() async {
    final slide = shown;
    if (slide == null) return;
    await _whileAway(
      () => openViewer(
        context,
        illust: slide.illust,
        heroTag: heroTagOf(slide.illust),
        initialPage: slide.page,
      ),
    );
  }

  /// Long press or ⋯: speed, waiting, bookmark visibility, the work's
  /// pages. Playback holds while it is open.
  Future<void> openMore() async {
    final illust = shown?.illust;
    if (illust == null || _sheetOpen) return;
    _sheetOpen = true;
    _hideTimer?.cancel();
    _c.setInteracting(true);
    HapticFeedback.mediumImpact();
    final settings = Settings.instance;
    final wait = settings.playerWaitForLoad.value;
    Future<void> Function()? then;
    await showActionMenu(
      context,
      title: illust.title,
      items: [
        ActionItem(
          '${l10n.playerInterval} · ${l10n.seconds(settings.playerInterval.value)}',
          () => then = _pickInterval,
          icon: Icons.timer_outlined,
        ),
        ActionItem(
          l10n.playerWaitForLoad,
          () => settings.playerWaitForLoad.value = !wait,
          icon: wait
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded,
        ),
        ActionItem(
          l10n.bookmarkVisibility,
          () => then = () => showBookmarkChoice(
            context,
            novel: false,
            id: illust.id,
            initial: illust.isBookmarked,
          ),
          icon: Icons.lock_outline_rounded,
        ),
        ActionItem(l10n.zoomIn, () => then = _openZoom, icon: Icons.zoom_in),
        ActionItem(
          l10n.workDetails,
          () => openDetails(illust),
          icon: Icons.info_outline_rounded,
        ),
        ActionItem(
          l10n.viewAuthor(illust.author.name),
          () => openAuthor(illust.author),
          icon: Icons.person_outline_rounded,
        ),
        ...saveItems(
          context,
          illust,
          page: shown?.page,
          onPick: () => then = () => showSaveSheet(context, illust),
        ),
        ActionItem(
          l10n.share,
          () => shareWork(context, IllustWork(illust)),
          icon: Icons.ios_share_rounded,
        ),
        ActionItem(
          l10n.copyLink,
          () => copyWorkLink(IllustWork(illust)),
          icon: Icons.link_rounded,
        ),
        ActionItem(
          l10n.openInBrowser,
          () => openInBrowser(workUrl(IllustWork(illust))),
          icon: Icons.open_in_new_rounded,
        ),
      ],
    );
    final next = then;
    if (next != null && mounted) await next();
    if (!mounted) return;
    _sheetOpen = false;
    _c.setInteracting(false);
    _showControls();
  }

  Future<void> _pickInterval() {
    final current = Settings.instance.playerInterval.value;
    return showActionMenu(
      context,
      title: l10n.playerInterval,
      items: [
        for (final s in Settings.playerIntervalChoices)
          ActionItem(
            l10n.seconds(s),
            () => Settings.instance.playerInterval.value = s,
            icon: s == current ? Icons.check_rounded : null,
          ),
      ],
    );
  }

  void replayFromStart() {
    if (_c.slideCount == 0) return;
    _c.playing = true;
    unawaited(_c.goTo(0));
    _queuePagerSync();
  }

  void retry() {
    _c.retryFailed();
    _c.playing = true;
    unawaited(_c.next());
  }

  void togglePlaying() => _c.togglePlaying();

  // ---- System --------------------------------------------------------

  /// Full screen on phones: the status and navigation bars hide.
  void _setImmersive(bool on) {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      ),
    );
  }

  /// Paused or not, the screen stays on while the player is open.
  void _setWake(bool on) {
    if (on == _wakeHeld) return;
    _wakeHeld = on;
    unawaited(_toggleWake(on));
  }

  static Future<void> _toggleWake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // No plugin (tests) or the platform refused: the screen just sleeps.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _tapTimer?.cancel();
      _pointers.clear();
      _touching = false;
      _scrolling = false;
      _c.setActive(false);
      _c.setInteracting(false);
    } else if (_away == 0 && (ModalRoute.of(context)?.isCurrent ?? true)) {
      // The system may have brought the bars back while the app was away.
      _setImmersive(true);
      _c.setActive(true);
    }
  }

  @override
  void dispose() {
    final feed = widget.feed;
    final current = _c.current;
    if (feed != null) {
      saveResume(
        feed,
        current == null || _c.ended
            ? null
            : PlayerResume(current.illust.id, current.page),
      );
    }
    _setImmersive(false);
    _setWake(false);
    WidgetsBinding.instance.removeObserver(this);
    Settings.instance.playerInterval.removeListener(_intervalChanged);
    Settings.instance.playerWaitForLoad.removeListener(_waitChanged);
    _hideTimer?.cancel();
    _tapTimer?.cancel();
    _pageHintTimer?.cancel();
    _c.removeListener(_update);
    _c.dispose();
    _vertical.dispose();
    _countdown.dispose();
    _workCount.dispose();
    _controls.dispose();
    _pageHint.dispose();
    super.dispose();
  }

  // ---- Build ---------------------------------------------------------

  Widget _pager() {
    return ValueListenableBuilder<int>(
      valueListenable: _workCount,
      builder: (context, count, _) => PageView.builder(
        key: const ValueKey('player-works'),
        controller: _vertical,
        scrollDirection: Axis.vertical,
        physics: const SpringPagePhysics(pageSpring: Motion.carouselSpring),
        pageSnapping: false,
        itemCount: count,
        onPageChanged: (work) {
          if (!_syncing || _touching || _scrolling) {
            unawaited(_c.goTo(_c.pagesOf(work).first));
          }
        },
        itemBuilder: (context, work) => _WorkPager(
          key: _workKeys.putIfAbsent(work, GlobalKey<_WorkPagerState>.new),
          controller: _c,
          work: work,
          onPointerSignal: _pointerSignal,
          onChanged: (index) {
            if ((!_syncing || _touching || _scrolling) &&
                _vertical.hasClients &&
                (_vertical.page ?? -1).round() == work) {
              unawaited(_c.goTo(index));
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      overscroll: false,
      // Mice drag the pages here too, as fingers do.
      dragDevices: PointerDeviceKind.values.toSet(),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Colors.black,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: IconTheme.merge(
            data: const IconThemeData(color: Colors.white),
            child: Focus(
              autofocus: true,
              onKeyEvent: _onKey,
              child: MouseRegion(
                onHover: (e) {
                  if (e.kind == PointerDeviceKind.mouse) _showControls();
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Listener(
                      onPointerDown: _pointerDown,
                      onPointerMove: _pointerMove,
                      onPointerUp: _pointerUp,
                      onPointerCancel: _pointerUp,
                      child: GestureDetector(
                        key: const ValueKey('player-gestures'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: _tapUp,
                        onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
                        onDoubleTap: _doubleTap,
                        onLongPress: () => unawaited(openMore()),
                        child: ScrollConfiguration(
                          behavior: behavior,
                          child: NotificationListener<ScrollNotification>(
                            onNotification: _onScroll,
                            child: RepaintBoundary(child: _pager()),
                          ),
                        ),
                      ),
                    ),
                    HeartBurstLayer(key: _hearts),
                    PlayerOverlay(
                      state: this,
                      controller: _c,
                      controls: _controls,
                      pageHint: _pageHint,
                      countdown: _countdown,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One work: its images side by side.
class _WorkPager extends StatefulWidget {
  const _WorkPager({
    super.key,
    required this.controller,
    required this.work,
    required this.onChanged,
    required this.onPointerSignal,
  });

  final PlayerController<ImageProvider> controller;
  final int work;
  final ValueChanged<int> onChanged;
  final PointerSignalEventListener onPointerSignal;

  @override
  State<_WorkPager> createState() => _WorkPagerState();
}

class _WorkPagerState extends State<_WorkPager> {
  late List<int> _pages = widget.controller.pagesOf(widget.work);
  late final PageController _pc = PageController(
    initialPage: _pages.indexOf(widget.controller.targetIndex).clamp(0, 1 << 20),
  );

  @override
  void didUpdateWidget(_WorkPager old) {
    super.didUpdateWidget(old);
    _pages = widget.controller.pagesOf(widget.work);
  }

  bool isAt(int page) =>
      !_pc.hasClients ||
      !_pc.position.haveDimensions ||
      ((_pc.page ?? 0) - page).abs() < 0.001;

  Future<void> showPage(int page) async {
    if (!_pc.hasClients || isAt(page)) return;
    await _pc.animateToPage(
      page,
      duration: PlayerMotion.horizontal,
      curve: PlayerMotion.pageCurve,
    );
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    return PageView.builder(
      controller: _pc,
      physics: pages.length <= 1
          ? const NeverScrollableScrollPhysics()
          : const SpringPagePhysics(pageSpring: Motion.carouselSpring),
      pageSnapping: false,
      itemCount: pages.length,
      onPageChanged: (p) => widget.onChanged(pages[p]),
      itemBuilder: (context, p) => _SlideView(
        controller: widget.controller,
        index: pages[p],
        onPointerSignal: widget.onPointerSignal,
      ),
    );
  }
}

/// One image: its thumbnail while it loads, then the image decoded at
/// screen size, an ugoira playing over it.
class _SlideView extends StatefulWidget {
  const _SlideView({
    required this.controller,
    required this.index,
    required this.onPointerSignal,
  });

  final PlayerController<ImageProvider> controller;
  final int index;
  final PointerSignalEventListener onPointerSignal;

  @override
  State<_SlideView> createState() => _SlideViewState();
}

class _SlideViewState extends State<_SlideView> {
  late Slide _slide;
  ImageProvider? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _read();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(_SlideView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    if (old.index != widget.index) _image = null;
    _read();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  /// Keeps the last image once shown: the buffer may let go of it while it
  /// is still on screen (the Image keeps it alive meanwhile).
  void _read() {
    final c = widget.controller;
    _slide = c.slideAt(widget.index);
    _image = c.imageAt(widget.index) ?? _image;
    _failed = _image == null && c.failedAt(widget.index);
  }

  void _changed() {
    final before = (_slide.illust, _image, _failed);
    _read();
    if (before != (_slide.illust, _image, _failed)) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slide;
    final illust = slide.illust;
    final image = _image;
    final thumb = slide.urls?.thumb ?? '';
    return Listener(
      onPointerSignal: widget.onPointerSignal,
      child: Hero(
        tag: pageHeroTag(PlayerPageState.heroTagOf(illust), slide.page),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image == null && thumb.isNotEmpty)
              Image(
                image: thumbImage(thumb),
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            if (image != null)
              Image(
                image: image,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            if (image != null && illust.isUgoira && slide.page == 0)
              UgoiraView(illust: illust, fit: BoxFit.contain),
            if (_failed)
              const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 40,
                  color: Color(0x66FFFFFF),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
