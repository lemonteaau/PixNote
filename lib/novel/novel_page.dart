import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/motion.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../author/author_page.dart';
import '../comments/comments_sheet.dart';
import '../detail/detail_route.dart';
import '../feed/work_menu.dart';
import '../search/open_search.dart';
import '../state/bookmarks.dart';
import '../state/history.dart';
import '../state/session.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import 'chrome.dart';
import 'countdown.dart';
import 'header.dart';
import 'image_view.dart';
import 'book_page.dart';
import 'series_page.dart';
import 'book_text.dart';
import 'books.dart';
import 'markup.dart';
import 'offline.dart';
import 'progress.dart';
import 'reader_settings.dart';
import 'replace.dart';
import 'replace_page.dart';
import 'replace_store.dart';
import 'scrollbar.dart';
import 'settings_sheet.dart';
import 'text_blocks.dart';
import '../l10n/l10n.dart';

/// The novel reading page (§12).
///
/// One continuous scroll: header (drawn at once from the card's [Novel],
/// cover flies in with the Hero), the text, then the end section. The text
/// is parsed off the UI isolate and built lazily, one list item per
/// paragraph, so a 100k-character novel scrolls like a short one.
///
/// Jumps (继续阅读, contents, `[jump:]`, re-anchoring after a font change)
/// cost the same wherever they land: the list is split at the target block
/// and the scroll view's `center` moves there, so nothing above has to be
/// laid out first. Progress is kept as a text offset (block + fraction).
///
/// Pulling past the end opens the next chapter in place: the route, the
/// back swipe and the card underneath stay as they were, nothing stacks up
/// however many chapters are read, and closing returns straight to the
/// waterfall (the cover Hero only flies for the novel the card opened).
///
/// Auto-scroll keeps the screen on, and at the end of a chapter with a next
/// one it counts down ([ReaderPrefs.autoNextDelay]) and carries on there.
class NovelPage extends StatefulWidget {
  const NovelPage({super.key, required this.novel, required this.heroTag});

  final Novel novel;
  final String heroTag;

  @override
  State<NovelPage> createState() => _NovelPageState();
}

/// §12: bars hide and come back in 150–200 ms.
const _barsDuration = Duration(milliseconds: 180);

/// §12: text column at most 680–720 wide.
const _maxColumn = 700.0;

class _NovelPageState extends State<NovelPage> with TickerProviderStateMixin {
  // ------------------------------------------------------------ chapter

  late Novel _novel = widget.novel;

  /// Showing the novel the card opened (its cover is the Hero).
  bool _first = true;

  /// Counts and dates are known (always for the first novel; for later
  /// chapters once the detail is in).
  bool _hasStats = true;
  late bool _bookmarkInitial = widget.novel.isBookmarked;
  final _noBookmark = ValueNotifier<bool>(false);

  NovelText? _text;
  NovelDoc _doc = NovelDoc.empty;
  Object? _error;

  /// The replacements [_doc] was built with, and the ones being applied.
  TextReplacer _replacer = TextReplacer.empty;
  TextReplacer? _replacing;

  /// Bumped on every chapter change; late results of older loads are
  /// dropped.
  int _gen = 0;

  ReadingProgress? _resumeAt;
  bool _resumeUsed = false;
  int? _jumpAfterLoad;

  // ------------------------------------------------------------- scroll

  final _scroll = ScrollController();
  final _headerKey = GlobalKey();

  /// False: the header is the scroll view's center and every block follows
  /// it. True: the center is block [_start]; blocks above it are in a list
  /// that grows upwards.
  bool _split = false;
  int _start = 0;
  GlobalKey _beforeKey = GlobalKey();
  GlobalKey _afterKey = GlobalKey();

  /// How far into block [_start] to scroll once it has been laid out.
  double? _pendingFraction;

  late final _fade = AnimationController(
    vsync: this,
    duration: Motion.fadeRoute,
    value: 1,
  );

  // ------------------------------------------------------------ reading

  late final _bars = AnimationController(
    vsync: this,
    duration: _barsDuration,
    value: 1,
  );
  final _percent = ValueNotifier<double>(-1);

  /// Stands in as the Scaffold's PrimaryScrollController; nothing attaches
  /// to it.
  late final _statusBar = _StatusBarTap(
    () => mounted && _scroll.hasClients,
    () => _scrollToTop(),
  );
  final _pull = ValueNotifier<double>(0);
  final _heroOn = ValueNotifier<bool>(true);
  final _titleShown = ValueNotifier<bool>(false);

  /// More than a screen past the header: the back-to-top button may show.
  final _far = ValueNotifier<bool>(false);

  int? _readBlock;
  int? _readOffset;
  int? _savedOffset;
  bool _userScrolled = false;
  bool _armed = false;
  bool _dragging = false;
  bool _trackScheduled = false;
  double _barsDelta = 0;
  double? _keyTarget;
  bool _tapWhileScrolling = false;

  /// Time since the last scroll update: a tap that stops a fling should
  /// not also toggle the bars.
  final _sinceScroll = Stopwatch()..start();
  double _dpr = 2;

  // -------------------------------------------------------- auto scroll

  Ticker? _ticker;

  /// Reading with auto-scroll: from starting it until it is stopped. The
  /// ticker only runs while the text is actually moving; at the end of a
  /// chapter [_countdown] runs instead, then [_waitForText] while the next
  /// chapter loads.
  bool _auto = false;
  bool _waitForText = false;
  Duration _lastTick = Duration.zero;
  double _carry = 0;
  late final _countdown = ChapterCountdown(onDone: _autoNext);

  /// The screen stays on while auto-scrolling, as long as the page is on
  /// top ([_visible]) and the app in front ([_foreground]); see [_syncWake].
  bool _visible = true;
  bool _foreground = true;
  bool _wakeHeld = false;
  late final AppLifecycleListener _life;

  late ReaderPrefs _prefs = ReaderSettings.instance.prefs.value;
  ModalRoute<dynamic>? _route;

  static final _themes = <Brightness, ThemeData>{};

  @override
  void initState() {
    super.initState();
    History.instance.addNovel(widget.novel);
    _resumeAt = _savedProgress(widget.novel.id);
    ReaderSettings.instance.prefs.addListener(_prefsChanged);
    ReplaceStore.instance.addListener(_rulesChanged);
    BookStore.instance.markRead(widget.novel.id);
    BookStore.instance.addListener(_booksChanged);
    unawaited(ReaderSettings.instance.ensureLoaded());
    HardwareKeyboard.instance.addHandler(_onKey);
    _life = AppLifecycleListener(onStateChange: _onLifecycle);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    // Off while another page covers this one.
    _visible = TickerMode.valuesOf(context).enabled;
    _syncWake();
  }

  @override
  void dispose() {
    _saveNow();
    HardwareKeyboard.instance.removeHandler(_onKey);
    ReaderSettings.instance.prefs.removeListener(_prefsChanged);
    _life.dispose();
    _countdown.dispose();
    _setWake(false);
    ReplaceStore.instance.removeListener(_rulesChanged);
    BookStore.instance.removeListener(_booksChanged);
    _ticker?.dispose();
    _fade.dispose();
    _bars.dispose();
    _scroll.dispose();
    _statusBar.dispose();
    _percent.dispose();
    _pull.dispose();
    _heroOn.dispose();
    _titleShown.dispose();
    _far.dispose();
    _noBookmark.dispose();
    super.dispose();
  }

  ReadingProgress? _savedProgress(int id) {
    final p = NovelProgressStore.instance.of(id).value;
    if (p == null || p.offset <= 0 || p.percent < 0.01 || p.percent > 0.98) {
      return null;
    }
    return p;
  }

  // ------------------------------------------------------------ loading

  Future<void> _load() async {
    final gen = _gen;
    final id = _novel.id;
    unawaited(_loadDetail(id, gen));
    try {
      final saved = await OfflineNovels.instance.text(id);
      final text = saved ?? await source.novelText(id);
      final replacer = ReplaceStore.instance.replacer(_bookKey);
      final doc = await parseNovelReplaced(text.text, replacer);
      if (!mounted || gen != _gen) return;
      setState(() {
        _text = text;
        _doc = doc;
        _replacer = replacer;
        _error = null;
      });
      final jump = _jumpAfterLoad;
      _jumpAfterLoad = null;
      if (jump != null && doc.blocks.isNotEmpty) _jumpToOffset(jump);
      _scheduleTrack();
      if (_waitForText) {
        // Moved on by auto-scroll: carry on from the top once laid out.
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!mounted || gen != _gen || !_waitForText) return;
          _waitForText = false;
          if (_auto) _runTicker();
        });
      }
      _rulesChanged();
      if (saved != null) unawaited(_refreshSaved(saved, gen));
    } catch (e) {
      if (!mounted || gen != _gen) return;
      setState(() => _error = e);
      if (_waitForText) {
        _stopAuto();
        _showBars();
      }
    }
  }

  /// The text came from the device: see whether Pixiv has a newer one. A
  /// changed text shows the next time, not under the reader's eyes; a next
  /// chapter that came out since can be turned to at once.
  Future<void> _refreshSaved(NovelText saved, int gen) async {
    final now = await OfflineNovels.instance.refresh(saved);
    if (now == null || !mounted || gen != _gen) return;
    if (now.text == saved.text && now.nextId != null) {
      setState(() => _text = now);
    }
  }

  Future<void> _loadDetail(int id, int gen) async {
    try {
      final d = await source.novelDetail(id);
      if (!mounted || gen != _gen) return;
      final wasKnown = _hasStats;
      setState(() {
        _novel = _merge(_novel, d, keepCover: _first);
        if (!wasKnown) _bookmarkInitial = d.isBookmarked;
        _hasStats = true;
      });
      if (!_first) History.instance.addNovel(_novel);
      BookStore.instance.refresh(_novel);
      // Knowing the series can change which book's replacements apply.
      _rulesChanged();
    } catch (_) {
      // The header already shows what the card knew; counts stay hidden
      // for later chapters.
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  /// Detail fields over what we had. The first novel keeps the card's
  /// cover so the Hero lands on the same image.
  static Novel _merge(Novel had, Novel d, {required bool keepCover}) {
    final author =
        d.author.avatar.isEmpty &&
            had.author.avatar.isNotEmpty &&
            had.author.id == d.author.id
        ? d.author.copyWith(avatar: had.author.avatar)
        : d.author;
    return Novel(
      id: had.id,
      title: d.title.isEmpty ? had.title : d.title,
      author: author.name.isEmpty ? had.author : author,
      createDate: d.createDate.millisecondsSinceEpoch > 0
          ? d.createDate
          : had.createDate,
      caption: d.caption.isEmpty ? had.caption : d.caption,
      isOriginal: d.isOriginal,
      cover: keepCover || d.cover.isEmpty ? had.cover : d.cover,
      tags: d.tags.isEmpty ? had.tags : d.tags,
      pageCount: d.pageCount,
      textLength: d.textLength > 0 ? d.textLength : had.textLength,
      seriesId: d.seriesId ?? had.seriesId,
      seriesTitle: d.seriesTitle ?? had.seriesTitle,
      isBookmarked: d.isBookmarked,
      totalBookmarks: d.totalBookmarks ?? had.totalBookmarks,
      totalView: d.totalView ?? had.totalView,
      totalComments: d.totalComments ?? had.totalComments,
      isAi: d.isAi,
      xRestrict: d.xRestrict,
      readingTime: d.readingTime ?? had.readingTime,
    );
  }

  // ----------------------------------------------------------- chapters

  /// Opens chapter [id] in place. With [auto], auto-scroll carries on there
  /// from the top and the bars stay hidden.
  void _goChapter(int id, {String? title, bool auto = false}) {
    if (!mounted || id == _novel.id) return;
    _saveNow();
    if (auto && _auto) {
      _ticker?.stop();
      _countdown.cancel();
      _waitForText = true;
    } else {
      _stopAuto();
    }
    final cur = _novel;
    // A chapter of a book: what the book knows draws the header at once.
    final known = BookStore.instance
        .bookOf(id)
        ?.chapters
        .where((n) => n.id == id)
        .firstOrNull ??
        OfflineNovels.instance.novel(id);
    _resetScroll(0);
    setState(() {
      _gen++;
      _novel = Novel(
        id: id,
        title: title ?? known?.title ?? '',
        author: cur.author,
        createDate: known?.createDate ?? DateTime.fromMillisecondsSinceEpoch(0),
        cover: known?.cover ?? '',
        textLength: known?.textLength ?? 0,
        seriesId: cur.seriesId,
        seriesTitle: cur.seriesTitle,
      );
      _first = false;
      _hasStats = false;
      _bookmarkInitial = false;
      _text = null;
      _doc = NovelDoc.empty;
      _error = null;
      _resumeAt = _savedProgress(id);
      _resumeUsed = false;
      _jumpAfterLoad = null;
      _readBlock = null;
      _readOffset = null;
      _savedOffset = null;
      _userScrolled = false;
    });
    _percent.value = -1;
    _pull.value = 0;
    _armed = false;
    _heroOn.value = false;
    if (!_waitForText) _showBars();
    _fade.forward(from: 0);
    BookStore.instance.markRead(id);
    _load();
  }

  /// The book the user put this novel in: its order wins over pixiv's.
  NovelBook? get _inBook => BookStore.instance.bookOf(_novel.id);

  /// The chapter after this one, once the text is in.
  int? get _nextId {
    final t = _text;
    if (t == null) return null;
    final b = _inBook;
    return b != null ? b.after(_novel.id)?.id : t.nextId;
  }

  String? get _nextTitle {
    final b = _inBook;
    return b != null ? b.after(_novel.id)?.title : _text?.nextTitle;
  }

  int? get _prevId {
    final t = _text;
    if (t == null) return null;
    final b = _inBook;
    return b != null ? b.before(_novel.id)?.id : t.prevId;
  }

  void _booksChanged() {
    if (!mounted) return;
    setState(() {});
    // Put in or taken out of a book: other replacements apply.
    _rulesChanged();
  }

  void _next() {
    final id = _nextId;
    if (id != null) _goChapter(id, title: _nextTitle);
  }

  /// The countdown at the end of a chapter ran out (or was skipped).
  void _autoNext() {
    final id = _nextId;
    if (!mounted || !_auto || id == null) {
      _stopAuto();
      _showBars();
      return;
    }
    _goChapter(id, title: _nextTitle, auto: true);
  }

  void _prev() {
    final id = _prevId;
    if (id != null) {
      _goChapter(id, title: _inBook?.before(_novel.id)?.title);
    }
  }

  // ------------------------------------------------------- replacements

  /// The book whose replacements apply here.
  String get _bookKey => bookKeyOf(_novel);

  /// Applies changed replacements to the text on screen and stays at the
  /// same paragraph (blocks keep their raw offsets, so progress stays
  /// valid). Runs while the 替换词 page covers the reader too.
  void _rulesChanged() {
    if (_text == null || !mounted) return;
    final replacer = ReplaceStore.instance.replacer(_bookKey);
    if (identical(replacer, _replacer) || identical(replacer, _replacing)) {
      return;
    }
    _replacing = replacer;
    unawaited(_reparse(replacer));
  }

  Future<void> _reparse(TextReplacer replacer) async {
    final gen = _gen;
    final text = _text!;
    final NovelDoc doc;
    try {
      doc = await parseNovelReplaced(text.text, replacer);
    } catch (_) {
      return;
    } finally {
      if (identical(_replacing, replacer)) _replacing = null;
    }
    if (!mounted || gen != _gen || !identical(text, _text)) return;
    // A newer change is on its way.
    if (!identical(replacer, ReplaceStore.instance.replacer(_bookKey))) return;
    // A jump still waiting for layout (the reader is covered) keeps its
    // target; otherwise read where the reading line is now.
    final pending = _pendingFraction;
    final anchor = _split && pending != null ? (_start, pending) : _anchorAt();
    setState(() {
      _doc = doc;
      _replacer = replacer;
    });
    if (anchor != null) {
      final keep = _userScrolled;
      _jumpToBlock(anchor.$1, anchor.$2);
      _userScrolled = keep;
    }
  }

  Future<void> _openReplace() async {
    final text = _text;
    if (text != null) BookText.remember(_novel.id, text.text);
    final jump = await openReplacePage(context, _novel);
    if (jump == null || !mounted) return;
    if (jump.novelId != _novel.id) {
      _goChapter(jump.novelId, title: jump.title);
      _jumpAfterLoad = jump.offset;
    } else if (_text == null) {
      _jumpAfterLoad = jump.offset;
    } else {
      _jumpToOffset(jump.offset);
    }
  }

  // -------------------------------------------------------------- jumps

  /// Back to the header-centred layout at [pixels].
  void _resetScroll(double pixels) {
    if (_scroll.hasClients) {
      final p = _scroll.position;
      if (p is ScrollPositionWithSingleContext) p.goIdle();
      p.correctPixels(pixels);
    }
    _split = false;
    _start = 0;
    _pendingFraction = null;
    _beforeKey = GlobalKey();
    _afterKey = GlobalKey();
    _keyTarget = null;
  }

  /// iOS status-bar tap: glide back to the header. From deep in the text,
  /// first move to a few screens below the header (without laying out
  /// everything in between), then animate the rest of the way.
  void _scrollToTop() {
    if (!_scroll.hasClients) return;
    if (_auto) _stopAuto();
    _keyTarget = null;
    final p = _scroll.position;
    final vp = p.viewportDimension;
    if (!_split && p.pixels <= vp * 3) {
      _showBars();
      p.animateTo(
        0,
        duration: Motion.statusBarScroll,
        curve: Curves.easeOutCirc,
      );
      return;
    }
    _resetScroll(vp * 2);
    setState(() {});
    _showBars();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final q = _scroll.position;
      if (q.pixels > q.maxScrollExtent) q.jumpTo(q.maxScrollExtent);
      q.animateTo(
        0,
        duration: Motion.statusBarScroll,
        curve: Curves.easeOutCirc,
      );
    });
    _scheduleTrack();
  }

  /// The scrollbar was dragged to [fraction] of the text.
  void _seek(double fraction) {
    if (_text == null || _doc.blocks.isEmpty || !_scroll.hasClients) return;
    _keyTarget = null;
    _userScrolled = true;
    if (fraction <= 0) {
      if (_split || _scroll.position.pixels != 0) {
        _resetScroll(0);
        setState(() {});
        _scheduleTrack();
      }
      return;
    }
    final last = math.max(0, _doc.length - 1);
    _jumpToOffset((fraction * _doc.length).round().clamp(0, last));
  }

  /// Straight to the header, without scrolling through everything above.
  void _jumpToTop() {
    if (!_scroll.hasClients) return;
    _resetScroll(0);
    setState(() {});
    _showBars();
    _scheduleTrack();
  }

  void _jumpToOffset(int offset) {
    final b = _doc.blockAt(offset);
    if (b < 0) return;
    _jumpToBlock(b, _doc.fractionIn(b, offset));
  }

  /// Puts [fraction] of block [block] just under the top bar, in one frame
  /// and without laying out anything above it.
  void _jumpToBlock(int block, double fraction) {
    if (!_scroll.hasClients || _doc.blocks.isEmpty) return;
    final p = _scroll.position;
    if (p is ScrollPositionWithSingleContext) p.goIdle();
    p.correctPixels(-readerTopBarHeight);
    _keyTarget = null;
    _userScrolled = true;
    setState(() {
      _split = true;
      _start = block.clamp(0, _doc.blocks.length - 1);
      _pendingFraction = fraction.clamp(0.0, 1.0);
      _beforeKey = GlobalKey();
      _afterKey = GlobalKey();
    });
    _scheduleTrack();
  }

  /// Read once by [_JumpAnchor] while the center list is laid out.
  double? _takeFraction() {
    final f = _pendingFraction;
    _pendingFraction = null;
    return f;
  }

  void _resume() {
    final r = _resumeAt;
    if (r == null) return;
    setState(() => _resumeUsed = true);
    if (_text == null) {
      _jumpAfterLoad = r.offset;
    } else {
      _jumpToOffset(r.offset);
    }
  }

  void _jumpToPage(int page) {
    final b = _doc.pageStart(page);
    _jumpToBlock(b < 0 ? 0 : b, 0);
  }

  // ----------------------------------------------------------- settings

  void _prefsChanged() {
    final next = ReaderSettings.instance.prefs.value;
    if (next == _prefs || !mounted) return;
    final anchor = next.relayoutFrom(_prefs) ? _anchorAt() : null;
    setState(() => _prefs = next);
    if (anchor != null) {
      final keep = _userScrolled;
      _jumpToBlock(anchor.$1, anchor.$2);
      _userScrolled = keep;
    }
  }

  void _openSettings() {
    showReaderSettings(
      context,
      autoScrolling: _auto,
      onToggleAuto: _toggleAuto,
      onReplace: _openReplace,
      replaceCount: ReplaceStore.instance.rules(_bookKey).length,
    );
  }

  List<TocEntry> _tocEntries() {
    final d = _doc;
    if (d.chapters.isNotEmpty) {
      return [
        for (final (i, c) in d.chapters.indexed)
          TocEntry(c.title.isEmpty ? l10n.chapterN(i + 1) : c.title, c.block),
      ];
    }
    if (d.pages > 1) {
      return [
        TocEntry(l10n.pageN(1), -1),
        for (var i = 0; i < d.blocks.length; i++)
          if (d.blocks[i] case PageBreakBlock(:final page))
            TocEntry(l10n.pageN(page), i),
      ];
    }
    return const [];
  }

  void _openToc() {
    final entries = _tocEntries();
    if (entries.isEmpty) return;
    final at = _readBlock ?? -1;
    var current = 0;
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].block <= at) current = i;
    }
    showReaderToc(
      context,
      entries: entries,
      current: current,
      onSelect: (e) => _jumpToBlock(e.block < 0 ? 0 : e.block, 0),
    );
  }

  // ----------------------------------------------------------- tracking

  void _scheduleTrack() {
    if (_trackScheduled) return;
    _trackScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _trackScheduled = false;
      if (mounted) _track();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// The block and fraction under the reading line (just below the top
  /// bar), or null in the header or past the end.
  (int, double)? _anchorAt([double y = readerTopBarHeight + 1]) {
    if (_text == null) return null;
    for (final after in [true, false]) {
      var ro = (after ? _afterKey : _beforeKey).currentContext
          ?.findRenderObject();
      if (ro is _RenderJumpAnchor) ro = ro.child;
      if (ro is! RenderSliverMultiBoxAdaptor || !ro.attached) continue;
      final vp = RenderAbstractViewport.maybeOf(ro);
      if (vp == null) continue;
      for (var c = ro.firstChild; c != null; c = ro.childAfter(c)) {
        if (!c.hasSize) continue;
        final top = c.localToGlobal(Offset.zero, ancestor: vp).dy;
        final h = c.size.height;
        if (y >= top && y < top + h) {
          final i = ro.indexOf(c);
          final block = after ? (_split ? _start + i : i) : _start - 1 - i;
          if (block < 0 || block >= _doc.blocks.length) return null;
          return (block, h <= 0 ? 0.0 : (y - top) / h);
        }
      }
    }
    return null;
  }

  /// Bottom of the header in viewport coordinates.
  double? _headerBottom() {
    final ro = _headerKey.currentContext?.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    final vp = RenderAbstractViewport.maybeOf(ro);
    if (vp == null) return null;
    return ro.localToGlobal(Offset(0, ro.size.height), ancestor: vp).dy;
  }

  void _track() {
    if (!_scroll.hasClients) return;
    final view = _scroll.position.viewportDimension;
    final headerBottom = _headerBottom();
    // A cover far above the screen would fly in from nowhere: only let the
    // Hero fly when the header is near.
    _heroOn.value = _first && (headerBottom == null || headerBottom > -view);
    _titleShown.value = headerBottom != null && headerBottom < view * 0.3;
    _far.value =
        _text != null && (headerBottom == null || headerBottom < -view);
    if (_text == null) return;
    final inHeader =
        headerBottom != null && headerBottom > readerTopBarHeight + 1;
    final at = inHeader ? null : _anchorAt();
    if (at != null) {
      final (b, f) = at;
      final off = _doc.offsetIn(b, f);
      _readBlock = b;
      _readOffset = off;
      _percent.value = _doc.length == 0 ? 0 : off / _doc.length;
      _maybeSave(off);
    } else if (inHeader) {
      _readBlock = null;
      _percent.value = -1;
      if (_bars.value < 1 && !_auto) _showBars();
    } else {
      _readBlock = _doc.blocks.length;
      _readOffset = _doc.length;
      _percent.value = 1;
      _maybeSave(_doc.length);
    }
    final r = _resumeAt;
    if (r != null && !_resumeUsed && (_readOffset ?? 0) >= r.offset) {
      setState(() => _resumeUsed = true);
    }
  }

  void _maybeSave(int offset) {
    if (!_userScrolled || _text == null) return;
    final last = _savedOffset;
    if (last != null && (offset - last).abs() < 200 && offset != _doc.length) {
      return;
    }
    if (last == offset) return;
    _savedOffset = offset;
    NovelProgressStore.instance.save(
      _novel.id,
      offset,
      _doc.length == 0 ? 0 : offset / _doc.length,
    );
  }

  void _saveNow() {
    final o = _readOffset;
    if (!_userScrolled || o == null || _text == null || o == _savedOffset) {
      return;
    }
    _savedOffset = o;
    NovelProgressStore.instance.save(
      _novel.id,
      o,
      _doc.length == 0 ? 0 : o / _doc.length,
    );
  }

  // ---------------------------------------------------------- scrolling

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final m = n.metrics;
    if (n is ScrollStartNotification) {
      if (n.dragDetails != null) {
        _dragging = true;
        _userScrolled = true;
        _keyTarget = null;
      }
    } else if (n is ScrollUpdateNotification) {
      _sinceScroll.reset();
      if (n.dragDetails != null) _userScrolled = true;
      if (_countdown.running && m.extentAfter > 1) {
        // Scrolled back from the end: keep auto-scrolling from wherever the
        // user stops, and count down again if that is the end.
        _countdown.cancel();
        _runTicker();
      }
      _barsFor(n.scrollDelta ?? 0, m);
      _pullFor(n, m);
      _scheduleTrack();
    } else if (n is ScrollEndNotification) {
      _dragging = false;
      if (_armed) {
        _armed = false;
        scheduleMicrotask(_next);
      }
      _pull.value = 0;
      _scheduleTrack();
    }
    return false;
  }

  void _barsFor(double dy, ScrollMetrics m) {
    if (_auto) return;
    if (m.extentAfter < 1) {
      _barsDelta = 0;
      _showBars();
      return;
    }
    if (dy == 0) return;
    if ((dy > 0) != (_barsDelta > 0)) _barsDelta = 0;
    _barsDelta += dy;
    if (_barsDelta > 24 && (_readBlock != null)) {
      _hideBars();
    } else if (_barsDelta < -24) {
      _showBars();
    }
  }

  void _pullFor(ScrollUpdateNotification n, ScrollMetrics m) {
    if (_nextId == null || _auto) return;
    final over = m.pixels - m.maxScrollExtent;
    if (n.dragDetails != null) {
      _pull.value = math.max(0, over);
      final armed = over >= Motion.refreshTrigger;
      if (armed != _armed) {
        _armed = armed;
        if (armed) HapticFeedback.lightImpact();
      }
    } else if (_armed) {
      // Released past the line: go on once this frame's work is done.
      _armed = false;
      _pull.value = 0;
      scheduleMicrotask(_next);
    } else {
      _pull.value = math.max(0, over);
    }
  }

  // A hide asked for in the same frame has not moved the bars yet: still
  // turn it around.
  void _showBars() {
    final s = _bars.status;
    if ((_bars.value < 1 || s == AnimationStatus.reverse) &&
        s != AnimationStatus.forward) {
      _bars.animateTo(1, curve: Curves.easeOut);
    }
  }

  void _hideBars() {
    final s = _bars.status;
    if ((_bars.value > 0 || s == AnimationStatus.forward) &&
        s != AnimationStatus.reverse) {
      _bars.animateBack(0, curve: Curves.easeOut);
    }
  }

  void _onPointerDown(PointerDownEvent _) {
    _tapWhileScrolling = !_auto && _sinceScroll.elapsedMilliseconds < 100;
  }

  void _onTapBody() {
    if (_tapWhileScrolling) return;
    if (_auto) {
      _stopAuto();
      _showBars();
      return;
    }
    if (_bars.value > 0.5) {
      if (_readBlock != null) _hideBars();
    } else {
      _showBars();
    }
  }

  // --------------------------------------------------------------- keys

  bool _onKey(KeyEvent e) {
    if (e is KeyUpEvent || !mounted) return false;
    if (!(_route?.isCurrent ?? false)) return false;
    final hk = HardwareKeyboard.instance;
    if (hk.isAltPressed || hk.isMetaPressed || hk.isControlPressed) {
      return false;
    }
    final k = e.logicalKey;
    final repeat = e is KeyRepeatEvent;
    if (k == LogicalKeyboardKey.space) {
      _page(hk.isShiftPressed ? -1 : 1);
    } else if (k == LogicalKeyboardKey.pageDown) {
      _page(1);
    } else if (k == LogicalKeyboardKey.pageUp) {
      _page(-1);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      _step(1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _step(-1);
    } else if (k == LogicalKeyboardKey.home && !repeat) {
      _jumpToTop();
    } else if (k == LogicalKeyboardKey.arrowRight && !repeat) {
      if (_nextId == null) return false;
      _next();
    } else if (k == LogicalKeyboardKey.arrowLeft && !repeat) {
      if (_prevId == null) return false;
      _prev();
    } else if ((k == LogicalKeyboardKey.keyL || k == LogicalKeyboardKey.keyB) &&
        !repeat) {
      _toggleBookmark();
    } else {
      return false;
    }
    return true;
  }

  /// Space / PageDown: a screen less a line and a half, so the last lines
  /// stay in view.
  void _page(int dir) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final line = _prefs.fontSize * _prefs.lineHeight;
    final dist = p.viewportDimension - readerTopBarHeight - line * 1.5;
    _keyScrollTo(
      (_keyTarget ?? p.pixels) + dir * math.max(dist, 100),
      Motion.pushPage,
    );
  }

  void _step(int dir) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    _keyScrollTo((_keyTarget ?? p.pixels) + dir * 64, Motion.hover);
  }

  void _keyScrollTo(double target, Duration duration) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final t = target.clamp(p.minScrollExtent, p.maxScrollExtent);
    _userScrolled = true;
    _keyTarget = t;
    p.animateTo(t, duration: duration, curve: Curves.easeOutCubic).whenComplete(
      () {
        if (_keyTarget == t) _keyTarget = null;
      },
    );
  }

  // -------------------------------------------------------- auto scroll

  void _toggleAuto() => _auto ? _stopAuto() : _startAuto();

  void _startAuto() {
    if (_auto || _error != null) return;
    final loading = _text == null;
    if (!loading && !_scroll.hasClients) return;
    _countdown.cancel();
    // Still loading: [_load] starts moving once the text is laid out.
    _waitForText = loading;
    setState(() => _auto = true);
    _syncWake();
    _hideBars();
    if (!loading) _runTicker();
  }

  /// (Re)starts moving the text; [_tick] waits out drags and flings.
  void _runTicker() {
    final t = _ticker ??= createTicker(_tick);
    if (t.isActive) t.stop();
    _lastTick = Duration.zero;
    _carry = 0;
    _userScrolled = true;
    t.start();
  }

  void _stopAuto() {
    _ticker?.stop();
    _countdown.cancel();
    _waitForText = false;
    if (_auto && mounted) setState(() => _auto = false);
    _syncWake();
  }

  /// Auto-scroll reached the bottom: count down to the next chapter, or
  /// stop when there is none or moving on is turned off.
  void _reachedEnd() {
    _ticker?.stop();
    final delay = _prefs.autoNextDelay;
    if (_nextId == null || delay <= 0) {
      _stopAuto();
      _showBars();
      return;
    }
    if (!_countdown.running) _countdown.start(delay);
  }

  void _onLifecycle(AppLifecycleState s) {
    _foreground =
        s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
    _syncWake();
  }

  /// Holds the screen on while auto-scrolling on screen, and keeps the
  /// countdown from running out behind another page or in the background.
  void _syncWake() {
    _countdown.paused = !_visible || !_foreground;
    _setWake(_auto && _visible && _foreground);
  }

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

  void _tick(Duration elapsed) {
    final dt = elapsed - _lastTick;
    _lastTick = elapsed;
    if (!_scroll.hasClients || _dragging) return;
    final p = _scroll.position;
    // Let a fling or a key scroll finish first.
    if (p.isScrollingNotifier.value) return;
    if (p.pixels >= p.maxScrollExtent - 0.5) {
      _reachedEnd();
      return;
    }
    // Move in whole device pixels so text never shimmers between them.
    final px = 1 / _dpr;
    _carry += _prefs.autoPixelsPerSecond * dt.inMicroseconds / 1e6;
    if (_carry < px) return;
    final move = (_carry / px).floor() * px;
    _carry -= move;
    p.jumpTo(math.min(p.pixels + move, p.maxScrollExtent));
  }

  void _setSpeed(int delta) {
    final s = ReaderSettings.instance;
    s.update(
      s.prefs.value.copyWith(autoSpeed: s.prefs.value.autoSpeed + delta),
    );
  }

  // ------------------------------------------------------------ actions

  ValueNotifier<bool> get _bookmark => _hasStats
      ? Toggles.instance.novel(_novel.id, _bookmarkInitial)
      : _noBookmark;

  void _toggleBookmark() {
    if (!_hasStats) return;
    Toggles.instance.toggleNovel(_novel.id, _bookmarkInitial);
  }

  void _bookmarkChoice() {
    if (!_hasStats) return;
    showBookmarkChoice(
      context,
      novel: true,
      id: _novel.id,
      initial: _bookmarkInitial,
    );
  }

  void _openComments() => showComments(
    context,
    id: _novel.id,
    novel: true,
    count: _novel.totalComments,
    authorId: _novel.author.id,
  );

  void _openAuthor() =>
      pushPage(context, (_) => AuthorPage(author: _novel.author));

  void _close() {
    final scope = DetailScope.maybeOf(context);
    if (scope != null) {
      scope.close();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _onLongPress(NovelBlock block) {
    final piece = switch (block) {
      ParagraphBlock(:final plain) => plain,
      ChapterBlock(:final title) => title,
      _ => '',
    };
    if (piece.trim().isEmpty) return;
    HapticFeedback.mediumImpact();
    showActionMenu(
      context,
      items: [
        ActionItem(
          l10n.copyParagraph,
          () => _copy(piece.trim()),
          icon: Icons.content_copy_rounded,
        ),
        ActionItem(
          l10n.copyAll,
          () => _copy(_plainText()),
          icon: Icons.notes_rounded,
        ),
      ],
    );
  }

  String _plainText() {
    final out = StringBuffer();
    for (final b in _doc.blocks) {
      switch (b) {
        case ParagraphBlock(:final plain):
          out.writeln(plain);
        case ChapterBlock(:final title):
          out
            ..writeln()
            ..writeln(title)
            ..writeln();
        case PageBreakBlock():
          out.writeln();
        case ImageBlock():
          break;
      }
    }
    return out.toString().trim();
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    showToast(l10n.copied);
  }

  // -------------------------------------------------------------- build

  ReaderLook _look(ReaderPalette palette) =>
      ReaderLook(prefs: _prefs, palette: palette, japanese: _doc.japanese);

  ThemeData _themeFor(ThemeData app, ReaderPalette p) {
    final b = p.dark ? Brightness.dark : Brightness.light;
    if (app.brightness == b) return app;
    return _themes.putIfAbsent(b, () => buildTheme(b));
  }

  String _errorText(Object e) =>
      e is NeedLogin ? l10n.loginForText : l10n.textNotLoaded;

  @override
  Widget build(BuildContext context) {
    final appTheme = Theme.of(context);
    final p = ReaderPalette.of(_prefs.bg, appTheme.brightness);
    final media = MediaQuery.of(context);
    final size = media.size;
    final side = size.width < 600 ? 20.0 : 32.0;
    final colW = math.min(size.width - side * 2, _maxColumn);
    final hPad = ((size.width - colW) / 2).floorToDouble();
    _dpr = media.devicePixelRatio;
    final look = _look(p);
    final env = BodyEnv(
      look: look,
      width: colW,
      dpr: media.devicePixelRatio,
      images: _text?.images ?? const {},
      illusts: _text?.illusts ?? const {},
      onImage: (url) => openNovelImage(context, url),
      onLink: openInBrowser,
      onPage: _jumpToPage,
      onLongPress: _onLongPress,
    );
    final toc = _text != null && _tocEntries().isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: p.dark ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness: p.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Theme(
        data: _themeFor(appTheme, p),
        // A Scaffold of its own so an iOS status-bar tap reaches this page
        // (the home Scaffold underneath is offstage); _statusBar turns the
        // tap into [_scrollToTop].
        child: PrimaryScrollController(
          controller: _statusBar,
          automaticallyInheritForPlatforms: const {},
          child: Scaffold(
            backgroundColor: p.bg,
            resizeToAvoidBottomInset: false,
            body: Material(
              color: p.bg,
              child: Stack(
                children: [
                  Positioned.fill(
                    top: media.padding.top,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: FadeTransition(
                        opacity: _fade,
                        child: _scrollView(
                          context,
                          env,
                          p,
                          appTheme,
                          hPad,
                          colW,
                          media.padding.bottom,
                        ),
                      ),
                    ),
                  ),
                  if (_text != null && _doc.blocks.isNotEmpty)
                    Positioned(
                      top: media.padding.top + readerTopBarHeight + 8,
                      bottom: media.padding.bottom + readerBottomBarHeight + 8,
                      right: media.padding.right,
                      width: 120,
                      child: ReaderScrollbar(
                        palette: p,
                        percent: _percent,
                        bars: _bars,
                        onSeek: _seek,
                        onSeekStart: () {
                          if (_auto) _stopAuto();
                        },
                        onSeekEnd: _saveNow,
                      ),
                    ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ReaderTopBar(
                      palette: p,
                      shown: _bars,
                      title: _novel.title,
                      showTitle: _titleShown,
                      percent: _percent,
                      onBack: _close,
                      onSettings: _openSettings,
                      onMore: () => showWorkMenu(context, NovelWork(_novel)),
                    ),
                  ),
                  if (_nextId != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: media.padding.bottom + readerBottomBarHeight + 16,
                      child: Center(
                        child: PullNextHint(
                          pull: _pull,
                          palette: p,
                          title: _nextTitle,
                        ),
                      ),
                    ),
                  Positioned(
                    right: media.padding.right + ReaderScrollbar.hitWidth + 4,
                    bottom: media.padding.bottom + readerBottomBarHeight + 16,
                    child: BackToTopButton(
                      palette: p,
                      bars: _bars,
                      far: _far,
                      onTap: _scrollToTop,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ReaderBottomBar(
                      palette: p,
                      shown: _bars,
                      bookmark: _bookmark,
                      bookmarkInitial: _bookmarkInitial,
                      bookmarkCount: _hasStats ? _novel.totalBookmarks : null,
                      comments: _novel.totalComments,
                      onBookmark: _toggleBookmark,
                      onBookmarkLongPress: _bookmarkChoice,
                      onComments: _openComments,
                      onAuto: _startAuto,
                      onToc: toc ? _openToc : null,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: media.padding.bottom + 20,
                    child: Center(
                      child: ValueListenableBuilder<int?>(
                        valueListenable: _countdown,
                        // The fading-out pill must not catch taps meant for the
                        // bottom bar that comes back.
                        builder: (context, left, _) => IgnorePointer(
                          ignoring: !_auto,
                          child: AnimatedSwitcher(
                            duration: Motion.imageFadeIn,
                            child: !_auto
                                ? const SizedBox.shrink()
                                : left != null
                                ? NextChapterPrompt(
                                    key: const ValueKey('next'),
                                    palette: p,
                                    seconds: _countdown,
                                    title: _text?.nextTitle,
                                    onNow: _countdown.finishNow,
                                    onCancel: () {
                                      _stopAuto();
                                      _showBars();
                                    },
                                  )
                                : AutoScrollPill(
                                    key: const ValueKey('auto'),
                                    palette: p,
                                    speed: _prefs.autoSpeed,
                                    onSlower:
                                        _prefs.autoSpeed > ReaderPrefs.minSpeed
                                        ? () => _setSpeed(-1)
                                        : null,
                                    onFaster:
                                        _prefs.autoSpeed < ReaderPrefs.maxSpeed
                                        ? () => _setSpeed(1)
                                        : null,
                                    onStop: () {
                                      _stopAuto();
                                      _showBars();
                                    },
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _scrollView(
    BuildContext context,
    BodyEnv env,
    ReaderPalette p,
    ThemeData appTheme,
    double hPad,
    double colW,
    double bottomInset,
  ) {
    const headerKey = ValueKey('header');
    final pad = EdgeInsets.symmetric(horizontal: hPad);
    final text = _text;
    final r = _resumeAt;

    final slivers = <Widget>[
      SliverToBoxAdapter(
        key: headerKey,
        child: Padding(
          padding: pad,
          child: NovelHeader(
            key: _headerKey,
            novel: _novel,
            palette: p,
            appTheme: appTheme,
            width: colW,
            topPadding: readerTopBarHeight,
            showStats: _hasStats,
            signedIn: Session.instance.signedIn,
            onAuthor: _openAuthor,
            onTag: (t) => openSearch(context, t, novels: true),
            heroTag: _first ? widget.heroTag : null,
            heroEnabled: _first ? _heroOn : null,
            resume: r != null && !_resumeUsed
                ? ResumeChip(percent: r.percent, palette: p, onTap: _resume)
                : null,
            book: _inBook,
            onBook: () {
              final b = _inBook;
              if (b != null) openBook(context, b.id);
            },
            onSeries: () => openSeries(context, _novel),
          ),
        ),
      ),
    ];

    if (text == null) {
      final e = _error;
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: pad,
            child: e == null
                ? BodySkeleton(look: env.look)
                : _ErrorBox(
                    message: _errorText(e),
                    palette: p,
                    onRetry: e is NeedLogin ? null : _retry,
                  ),
          ),
        ),
      );
    } else {
      final n = _doc.blocks.length;
      Widget block(int i) => Padding(
        padding: pad,
        child: buildBlock(env, _doc.blocks[i], first: i == 0),
      );
      slivers
        ..add(
          SliverList(
            key: _beforeKey,
            delegate: SliverChildBuilderDelegate(
              (context, i) => block(_start - 1 - i),
              childCount: _split ? _start : 0,
              addAutomaticKeepAlives: false,
            ),
          ),
        )
        ..add(
          _JumpAnchor(
            key: _afterKey,
            take: _takeFraction,
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => block(_split ? _start + i : i),
                childCount: _split ? n - _start : n,
                addAutomaticKeepAlives: false,
              ),
            ),
          ),
        )
        ..add(
          SliverToBoxAdapter(
            child: Padding(
              padding: pad,
              child: NovelEnd(
                novel: _novel,
                palette: p,
                bookmark: _bookmark,
                bookmarkInitial: _bookmarkInitial,
                onBookmark: _toggleBookmark,
                onBookmarkLongPress: _bookmarkChoice,
                onComments: _openComments,
                nextTitle: _nextTitle,
                onNext: _nextId == null ? null : _next,
                onPrev: _prevId == null ? null : _prev,
                bottomPadding: readerBottomBarHeight + bottomInset,
              ),
            ),
          ),
        );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Listener(
        onPointerDown: _onPointerDown,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: _onTapBody,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: false),
            child: CustomScrollView(
              controller: _scroll,
              physics: const TopClampedPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              center: _split && text != null ? _afterKey : headerKey,
              scrollCacheExtent: const ScrollCacheExtent.pixels(600),
              slivers: slivers,
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({
    required this.message,
    required this.palette,
    required this.onRetry,
  });

  final String message;
  final ReaderPalette palette;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Text(
            message,
            style: TextStyle(fontSize: 14.5, color: palette.text(1)),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            Pressable(
              onTap: onRetry,
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: palette.text(3), width: 0.5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.retry,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: palette.text(0),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Wraps the center list and finishes a jump inside the same layout pass:
/// once its first block has a size, it asks the viewport to scroll into
/// that block by the pending fraction (via a scroll-offset correction, so
/// the viewport lays out again before anything is painted).
class _JumpAnchor extends SingleChildRenderObjectWidget {
  const _JumpAnchor({super.key, required this.take, required Widget sliver})
    : super(child: sliver);

  /// Returns the pending fraction once, then null.
  final double? Function() take;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderJumpAnchor(take);

  @override
  void updateRenderObject(BuildContext context, _RenderJumpAnchor ro) {
    ro.take = take;
  }
}

class _RenderJumpAnchor extends RenderProxySliver {
  _RenderJumpAnchor(this.take);
  double? Function() take;

  @override
  void performLayout() {
    super.performLayout();
    // Let the list settle its own corrections first.
    if (geometry!.scrollOffsetCorrection != null) return;
    final list = child;
    if (list is! RenderSliverMultiBoxAdaptor) return;
    final first = list.firstChild;
    if (first == null) return;
    final f = take();
    if (f == null || list.indexOf(first) != 0) return;
    // The first child's height from the list's own offsets: reading its
    // size here (we are not its parent) trips a debug-mode assertion.
    final top = list.childScrollOffset(first) ?? 0;
    final next = list.childAfter(first);
    final h = next != null
        ? (list.childScrollOffset(next) ?? top) - top
        : list.geometry!.scrollExtent - top;
    final d = h * f;
    if (d.abs() >= 0.5) geometry = SliverGeometry(scrollOffsetCorrection: d);
  }
}

/// Turns the Scaffold's status-bar tap (iOS) into a call of [onTap], which
/// knows where the top of the reader is (§12). No scroll view attaches.
class _StatusBarTap extends ScrollController {
  _StatusBarTap(this.ready, this.onTap);
  final bool Function() ready;
  final VoidCallback onTap;

  @override
  bool get hasClients => ready();

  @override
  Future<void> animateTo(
    double offset, {
    required Duration duration,
    required Curve curve,
  }) async => onTap();
}
