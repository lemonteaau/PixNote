import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/theme.dart';
import '../feed/waterfall.dart' show PullSpinner;
import '../state/session.dart';
import 'search_history.dart';
import 'search_results.dart';
import 'suggestions.dart';
import '../l10n/l10n.dart';

const _maxWidth = 720.0;
const _fade = Duration(milliseconds: 210);

/// The search tab (§15). Lives in the shell's IndexedStack: no back button,
/// and the field takes focus when the tab is shown with nothing in it.
class SearchPage extends StatelessWidget {
  const SearchPage({super.key, @visibleForTesting this.debugSource});

  /// Replaces the session's source in tests.
  final PixivSource? debugSource;

  @override
  Widget build(BuildContext context) => SearchView(debugSource: debugSource);
}

/// Results for a word opened from elsewhere (a tag, §15): pushed, with a
/// back button and the word in the field.
class SearchResultsPage extends StatelessWidget {
  const SearchResultsPage({
    super.key,
    required this.word,
    this.novels = false,
    @visibleForTesting this.debugSource,
  });

  final String word;
  final bool novels;
  final PixivSource? debugSource;

  @override
  Widget build(BuildContext context) => SearchView(
    initialWord: word,
    initialNovels: novels,
    pushed: true,
    debugSource: debugSource,
  );
}

class SearchView extends StatefulWidget {
  const SearchView({
    super.key,
    this.initialWord,
    this.initialNovels = false,
    this.pushed = false,
    this.debugSource,
  });

  final String? initialWord;
  final bool initialNovels;
  final bool pushed;
  final PixivSource? debugSource;

  @override
  State<SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<SearchView> {
  PixivSource get _src => widget.debugSource ?? source;

  late final _text = TextEditingController(text: widget.initialWord?.trim());
  final _focus = FocusNode(debugLabel: 'search field');
  late final _suggest = SuggestionController((w) => _src.autocomplete(w));
  String _lastText = '';

  /// The word whose results are shown.
  String? _word;
  ResultFeeds? _feeds;
  int _tab = 0;

  /// Results are covered by the suggestions while the word is edited.
  bool _editing = false;

  /// Submitted; waiting a moment for the first page.
  bool _pending = false;
  int _submitSeq = 0;

  bool? _wasVisible;
  Future<List<TagSuggestion>>? _trending;

  @override
  void initState() {
    super.initState();
    SearchHistory.instance.load();
    _lastText = _text.text;
    _text.addListener(_onText);
    _focus.addListener(_onFocus);
    final w = widget.initialWord?.trim() ?? '';
    if (w.isNotEmpty) {
      _word = w;
      _tab = widget.initialNovels ? 1 : 0;
      _feeds = ResultFeeds(w, _src);
      SearchHistory.instance.add(w);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Shown as a tab: put the cursor in the empty field (§15).
    final visible = Visibility.of(context);
    if (visible && _wasVisible != true && !widget.pushed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _word == null && _text.text.isEmpty) {
          _focus.requestFocus();
        }
      });
    }
    _wasVisible = visible;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _suggest.dispose();
    super.dispose();
  }

  bool get _overlay => _word == null || _editing;

  void _onText() {
    if (_text.text == _lastText) return;
    _lastText = _text.text;
    _suggest.update(_text.text);
    setState(() {});
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      // Typing again drops a submit that is still waiting.
      if (_pending) {
        _submitSeq++;
        _pending = false;
      }
      if (_word != null && !_editing) {
        _editing = true;
        _suggest.update(_text.text);
      }
    }
    setState(() {});
  }

  void _setText(String s) {
    _text.value = TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }

  Future<void> _submit(String raw) async {
    final w = raw.trim();
    if (w.isEmpty) return;
    _focus.unfocus();
    SearchHistory.instance.add(w);
    if (_text.text != w) _setText(w);
    if (w == _word) {
      setState(() => _editing = false);
      return;
    }
    final seq = ++_submitSeq;
    final feeds = ResultFeeds(w, _src);
    final first = feeds.tab(_tab).ensureLoaded();
    setState(() => _pending = true);
    // Show the results with their first page if it comes quickly,
    // otherwise with skeletons.
    final ready = Completer<void>();
    void done() {
      if (!ready.isCompleted) ready.complete();
    }

    final timer = Timer(const Duration(milliseconds: 600), done);
    first.whenComplete(done);
    await ready.future;
    timer.cancel();
    if (!mounted || seq != _submitSeq) return;
    setState(() {
      _word = w;
      _feeds = feeds;
      _editing = false;
      _pending = false;
    });
  }

  void _cancel() {
    _submitSeq++;
    _focus.unfocus();
    _setText(_word ?? '');
    setState(() {
      _pending = false;
      _editing = false;
    });
  }

  /// Esc: clear what is typed, then leave the field.
  void _esc() {
    if (_word != null) {
      _cancel();
    } else if (_text.text.isNotEmpty) {
      _setText('');
    } else {
      _focus.unfocus();
    }
  }

  /// "↖": put a suggestion in the field to keep typing.
  void _fill(String s) {
    _setText(s);
    _focus.requestFocus();
  }

  void _clear() {
    _setText('');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final overlay = _overlay;
    return Scaffold(
      backgroundColor: Palette.feed(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ColoredBox(color: Palette.card(context), child: _bar(context)),
            Expanded(
              child: NotificationListener<ScrollStartNotification>(
                // Scrolling puts the keyboard away (§15).
                onNotification: (n) {
                  if (n.dragDetails != null && _focus.hasFocus) {
                    _focus.unfocus();
                  }
                  return false;
                },
                child: Stack(
                  children: [
                    if (_feeds != null)
                      Positioned.fill(
                        child: Offstage(
                          offstage: overlay,
                          child: TickerMode(
                            enabled: !overlay,
                            child: AnimatedSwitcher(
                              duration: _fade,
                              child: ColoredBox(
                                key: ObjectKey(_feeds),
                                color: Palette.card(context),
                                child: SearchResults(
                                  feeds: _feeds!,
                                  initialTab: _tab,
                                  onTab: (i) => _tab = i,
                                  pushed: widget.pushed,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        ignoring: !overlay,
                        child: AnimatedOpacity(
                          opacity: overlay ? 1 : 0,
                          // In at once, out with the results fading in.
                          duration: overlay ? Duration.zero : _fade,
                          child: ColoredBox(
                            color: Palette.card(context),
                            child: _overlayContent(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final showCancel =
        _editing ||
        (_word == null && (_focus.hasFocus || _text.text.isNotEmpty));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              if (widget.pushed)
                IconButton(
                  tooltip: l10n.back,
                  onPressed: () => Navigator.maybePop(context),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: Palette.text(context, 0),
                  ),
                )
              else
                const SizedBox(width: 16),
              Expanded(child: _field(context)),
              if (showCancel)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _cancel,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      l10n.cancel,
                      style: TextStyle(
                        fontSize: 15,
                        color: Palette.text(context, 0),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(BuildContext context) {
    final hasText = _text.text.isNotEmpty;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _esc},
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: Palette.skeletonOf(context),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(
              Icons.search_rounded,
              size: 18,
              color: Palette.text(context, 2),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _text,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onSubmitted: _submit,
                cursorColor: Palette.accent,
                style: TextStyle(fontSize: 15, color: Palette.text(context, 0)),
                decoration: InputDecoration.collapsed(
                  hintText: l10n.searchHint,
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: Palette.text(context, 3),
                  ),
                ),
              ),
            ),
            if (_pending)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: PullSpinner(size: 16),
              )
            else if (hasText)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _clear,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.cancel_rounded,
                    size: 17,
                    color: Palette.text(context, 3),
                  ),
                ),
              )
            else
              const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }

  Widget _overlayContent() {
    final q = _text.text.trim();
    if (q.isEmpty) {
      return SearchHome(
        trending: _trending ??= TrendingTags.of(_src),
        onPick: _submit,
        onRetry: () =>
            setState(() => _trending = TrendingTags.of(_src, retry: true)),
      );
    }
    return _SuggestionList(
      controller: _suggest,
      query: q,
      onPick: _submit,
      onFill: _fill,
    );
  }
}

/// Before typing: recent searches and 热门标签.
class SearchHome extends StatefulWidget {
  const SearchHome({
    super.key,
    required this.trending,
    required this.onPick,
    required this.onRetry,
  });

  final Future<List<TagSuggestion>> trending;
  final ValueChanged<String> onPick;
  final VoidCallback onRetry;

  @override
  State<SearchHome> createState() => _SearchHomeState();
}

class _SearchHomeState extends State<SearchHome> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final history = SearchHistory.instance;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            ValueListenableBuilder<List<String>>(
              valueListenable: history.words,
              builder: (context, words, _) {
                if (words.isEmpty) return const SizedBox.shrink();
                return _recent(context, words, history);
              },
            ),
            _Heading(title: l10n.trendingTags),
            FutureBuilder<List<TagSuggestion>>(
              future: widget.trending,
              builder: (context, snap) {
                if (snap.hasError) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onRetry,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        l10n.trendingNotLoaded,
                        style: TextStyle(
                          fontSize: 13,
                          color: Palette.text(context, 2),
                        ),
                      ),
                    ),
                  );
                }
                final tags = snap.data;
                if (tags == null) return const _TrendingSkeleton();
                if (tags.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      l10n.nothingYet,
                      style: TextStyle(
                        fontSize: 13,
                        color: Palette.text(context, 2),
                      ),
                    ),
                  );
                }
                return _TrendingGrid(tags: tags, onPick: widget.onPick);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _recent(
    BuildContext context,
    List<String> words,
    SearchHistory history,
  ) {
    final small = TextStyle(fontSize: 13, color: Palette.text(context, 1));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(
            title: l10n.recentSearches,
            trailing: _editing
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TextButton(
                        label: l10n.deleteAll,
                        style: small,
                        onTap: () {
                          history.clear();
                          setState(() => _editing = false);
                        },
                      ),
                      Container(
                        width: 1,
                        height: 12,
                        color: Palette.divider(context),
                      ),
                      _TextButton(
                        label: l10n.done,
                        style: small.copyWith(color: Palette.text(context, 0)),
                        onTap: () => setState(() => _editing = false),
                      ),
                    ],
                  )
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _editing = true),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Palette.text(context, 2),
                      ),
                    ),
                  ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in words)
                _HistoryChip(
                  word: w,
                  editing: _editing,
                  onTap: () => _editing ? history.remove(w) : widget.onPick(w),
                  onLongPress: () {
                    HapticFeedback.selectionClick();
                    setState(() => _editing = true);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Palette.text(context, 0),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _TextButton extends StatelessWidget {
  const _TextButton({
    required this.label,
    required this.style,
    required this.onTap,
  });
  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(label, style: style),
    ),
  );
}

class _HistoryChip extends StatelessWidget {
  const _HistoryChip({
    required this.word,
    required this.editing,
    required this.onTap,
    required this.onLongPress,
  });

  final String word;
  final bool editing;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: EdgeInsets.fromLTRB(12, 6, editing ? 6 : 12, 6),
          decoration: BoxDecoration(
            color: Palette.skeletonOf(context),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text(
                  word,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: Palette.text(context, 1),
                  ),
                ),
              ),
              if (editing) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Palette.text(context, 2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ranked list in two columns (three when wide).
class _TrendingGrid extends StatelessWidget {
  const _TrendingGrid({required this.tags, required this.onPick});
  final List<TagSuggestion> tags;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 600 ? 3 : 2;
        final rows = (tags.length / cols).ceil();
        return Column(
          children: [
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var k = 0; k < cols; k++)
                    Expanded(
                      child: r * cols + k < tags.length
                          ? _TrendingRow(
                              rank: r * cols + k + 1,
                              tag: tags[r * cols + k],
                              onTap: () => onPick(tags[r * cols + k].name),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _TrendingRow extends StatelessWidget {
  const _TrendingRow({
    required this.rank,
    required this.tag,
    required this.onTap,
  });
  final int rank;
  final TagSuggestion tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tag.translatedName;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabular,
                    color: rank <= 3
                        ? Palette.accent
                        : Palette.text(context, 3),
                  ),
                ),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: tag.name,
                        style: TextStyle(
                          fontSize: 14,
                          color: Palette.text(context, 0),
                        ),
                      ),
                      if (t != null && t.isNotEmpty && t != tag.name)
                        TextSpan(
                          text: '  $t',
                          style: TextStyle(
                            fontSize: 12,
                            color: Palette.text(context, 2),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendingSkeleton extends StatelessWidget {
  const _TrendingSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Palette.skeletonOf(context);
    Widget cell(double f) => SizedBox(
      height: 44,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: f,
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    );
    const widths = [0.7, 0.5, 0.6, 0.8, 0.45, 0.65];
    return Column(
      children: [
        for (var r = 0; r < 6; r++)
          Row(
            children: [
              Expanded(child: cell(widths[r % widths.length])),
              const SizedBox(width: 16),
              Expanded(child: cell(widths[(r + 3) % widths.length])),
            ],
          ),
      ],
    );
  }
}

/// Suggestions while typing: 43 high rows, the typed part in the accent
/// colour, the translation after the name, and "↖" to keep typing (§15).
class _SuggestionList extends StatelessWidget {
  const _SuggestionList({
    required this.controller,
    required this.query,
    required this.onPick,
    required this.onFill,
  });

  final SuggestionController controller;
  final String query;
  final ValueChanged<String> onPick;
  final ValueChanged<String> onFill;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.items;
        final fallback = items.isEmpty;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                top: 4,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
              ),
              itemExtent: 43,
              itemCount: fallback ? 1 : items.length,
              itemBuilder: (context, i) {
                if (fallback) {
                  return _SuggestionRow(
                    title: TextSpan(
                      text: l10n.searchFor(query),
                      style: TextStyle(
                        fontSize: 15,
                        color: Palette.text(context, 0),
                      ),
                    ),
                    onTap: () => onPick(query),
                  );
                }
                final s = items[i];
                return _SuggestionRow(
                  title: _highlight(context, s, query),
                  onTap: () => onPick(s.name),
                  onFill: () => onFill(s.name),
                );
              },
            ),
          ),
        );
      },
    );
  }

  static TextSpan _highlight(BuildContext context, TagSuggestion s, String q) {
    final base = TextStyle(fontSize: 15, color: Palette.text(context, 0));
    final name = s.name;
    final lower = name.toLowerCase();
    // Lowercasing can change the length (rare scripts): match as typed then.
    final at = lower.length == name.length
        ? lower.indexOf(q.toLowerCase())
        : name.indexOf(q);
    final t = s.translatedName;
    return TextSpan(
      style: base,
      children: [
        if (at < 0)
          TextSpan(text: name)
        else ...[
          if (at > 0) TextSpan(text: name.substring(0, at)),
          TextSpan(
            text: name.substring(at, at + q.length),
            style: TextStyle(color: Palette.accent),
          ),
          TextSpan(text: name.substring(at + q.length)),
        ],
        if (t != null && t.isNotEmpty && t != name)
          TextSpan(
            text: '  $t',
            style: TextStyle(fontSize: 13, color: Palette.text(context, 2)),
          ),
      ],
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.title, required this.onTap, this.onFill});
  final TextSpan title;
  final VoidCallback onTap;
  final VoidCallback? onFill;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(
              Icons.search_rounded,
              size: 16,
              color: Palette.text(context, 3),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onFill != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onFill,
                child: SizedBox(
                  width: 48,
                  height: 43,
                  child: Icon(
                    Icons.north_west_rounded,
                    size: 16,
                    color: Palette.text(context, 3),
                  ),
                ),
              )
            else
              const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }
}
