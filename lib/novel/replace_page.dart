import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../me/ui.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import 'book_text.dart';
import 'books.dart';
import 'replace.dart';
import 'replace_store.dart';
import '../l10n/l10n.dart';

/// A place in the book the reader should go to: the paragraph at raw
/// [offset] of chapter [novelId].
class ReplaceJump {
  const ReplaceJump(this.novelId, this.offset, {this.title});
  final int novelId;
  final int offset;
  final String? title;
}

/// Opens the replacements of the book [novel] is read in. Comes back with
/// a [ReplaceJump] when a search result or a replaced word was tapped.
Future<ReplaceJump?> openReplacePage(BuildContext context, Novel novel) =>
    pushPage<ReplaceJump>(context, (_) => ReplacePage(novel: novel));

/// Search results listed at most; the count still covers all of them.
const _maxListed = 500;

/// 替换词: the book's word replacements, and a search through every chapter
/// of the book (spec §12: 文字替换规则).
class ReplacePage extends StatefulWidget {
  const ReplacePage({super.key, required this.novel, this.store, this.text});

  final Novel novel;

  /// For tests; the app uses the shared store and loads the book itself.
  final ReplaceStore? store;
  final BookText? text;

  @override
  State<ReplacePage> createState() => _ReplacePageState();
}

enum _Tab { rules, search }

class _ReplacePageState extends State<ReplacePage> {
  late final ReplaceStore _store = widget.store ?? ReplaceStore.instance;
  late final String _book = bookKeyOf(widget.novel);
  late final BookText _text = widget.text ?? BookText.of(widget.novel);

  var _tab = _Tab.rules;

  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';
  bool _searchReplaced = false;
  final _searchHits = <int, List<_Hit>>{};
  TextReplacer? _searchReplacer;

  final _counts = <int, Map<int, int>>{};
  TextReplacer? _countsReplacer;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    _text.addListener(_changed);
    // A single novel is already in memory (the reader handed it over):
    // count at once. A series or book downloads only when asked to.
    if (_isSingle) _text.load();
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    _text.removeListener(_changed);
    if (widget.text == null) _text.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  bool get _isSingle => _book.startsWith('novel:');

  String get _scope {
    if (_isSingle) return l10n.scopeSingle;
    if (_book.startsWith('book:')) {
      final b = BookStore.instance.bookOf(widget.novel.id);
      return b == null ? l10n.scopeBook : l10n.scopeBookNamed(b.title);
    }
    final title = widget.novel.seriesTitle?.trim() ?? '';
    return title.isEmpty ? l10n.scopeSeries : l10n.scopeSeriesNamed(title);
  }

  // ------------------------------------------------------------- counts

  /// How often each enabled rule replaces text in the chapters loaded so
  /// far, by rule id.
  Map<int, int> _countAll() {
    final replacer = _store.replacer(_book);
    if (!identical(replacer, _countsReplacer)) {
      _counts.clear();
      _countsReplacer = replacer;
    }
    final total = <int, int>{};
    for (final c in _text.chapters) {
      final counts = _counts[c.index] ??= _countChapter(c, replacer);
      counts.forEach((id, n) => total[id] = (total[id] ?? 0) + n);
    }
    return total;
  }

  static Map<int, int> _countChapter(BookChapter c, TextReplacer replacer) {
    final out = <int, int>{};
    for (final b in c.doc.blocks) {
      final inlines = blockInlines(b);
      if (inlines == null) continue;
      for (final m in inlineMatches(inlines, replacer)) {
        out[m.rule.id] = (out[m.rule.id] ?? 0) + 1;
      }
    }
    return out;
  }

  // ------------------------------------------------------------- search

  List<_Hit> _hits() {
    if (_query.isEmpty) return const [];
    final replacer = _searchReplaced ? _store.replacer(_book) : null;
    if (!identical(replacer, _searchReplacer)) {
      _searchHits.clear();
      _searchReplacer = replacer;
    }
    return [
      for (final c in _text.chapters)
        ...(_searchHits[c.index] ??= _searchChapter(c, _query, replacer)),
    ];
  }

  static List<_Hit> _searchChapter(
    BookChapter c,
    String query,
    TextReplacer? replacer,
  ) {
    final blocks = replacer == null
        ? c.doc.blocks
        : replaceBlocks(c.doc.blocks, replacer);
    final hits = <_Hit>[];
    for (var i = 0; i < blocks.length; i++) {
      final inlines = blockInlines(blocks[i]);
      if (inlines == null) continue;
      final line = inlinesText(inlines);
      for (final m in query.allMatches(line)) {
        hits.add(_Hit(c, i, line, m.start, m.end));
      }
    }
    return hits;
  }

  void _submit([String? _]) {
    final q = _search.text;
    _searchFocus.unfocus();
    setState(() {
      _query = q;
      _searchHits.clear();
    });
    if (q.isNotEmpty) _text.load();
  }

  // ------------------------------------------------------------ actions

  void _add({String? from}) =>
      showRuleDialog(context, _store, _book, from: from);

  void _openRule(ReplaceRule rule) async {
    final jump = await pushPage<ReplaceJump>(
      context,
      (_) =>
          _RulePage(store: _store, book: _book, ruleId: rule.id, text: _text),
    );
    if (jump != null && mounted) Navigator.of(context).pop(jump);
  }

  void _ruleMenu(ReplaceRule rule) {
    HapticFeedback.mediumImpact();
    showActionMenu(
      context,
      title: rule.to.isEmpty
          ? l10n.ruleDelete(rule.from)
          : l10n.ruleReplace(rule.from, rule.to),
      items: [
        ActionItem(
          l10n.edit,
          () => showRuleDialog(context, _store, _book, rule: rule),
          icon: Icons.edit_outlined,
        ),
        ActionItem(
          rule.enabled ? l10n.disable : l10n.enable,
          () => _store.update(_book, rule.copyWith(enabled: !rule.enabled)),
          icon: rule.enabled
              ? Icons.pause_circle_outline_rounded
              : Icons.play_circle_outline_rounded,
        ),
        ActionItem(
          l10n.delete,
          () => _store.remove(_book, rule),
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
  }

  void _jump(_Hit hit) {
    final b = hit.chapter.doc.blocks[hit.block];
    Navigator.of(context).pop(
      ReplaceJump(
        hit.chapter.novel.id,
        b.start,
        title: hit.chapter.novel.title,
      ),
    );
  }

  // -------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                PageBar(title: l10n.replacements),
                Positioned(
                  right: 4,
                  bottom: 0,
                  height: 44,
                  child: BarIconButton(
                    icon: Icons.add_rounded,
                    semanticLabel: l10n.addReplacement,
                    onTap: _add,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Sizes.pageMargin,
                4,
                Sizes.pageMargin,
                8,
              ),
              child: Center(
                child: CupertinoSlidingSegmentedControl<_Tab>(
                  groupValue: _tab,
                  onValueChanged: (t) {
                    if (t != null) setState(() => _tab = t);
                  },
                  children: {
                    _Tab.rules: _segment(l10n.rules),
                    _Tab.search: _segment(l10n.fullTextSearch),
                  },
                ),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _Tab.rules => _rules(context),
                _Tab.search => _searchTab(context),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _segment(String label) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Text(
      label,
      style: TextStyle(fontSize: 13, color: Palette.text(context, 0)),
    ),
  );

  Widget _rules(BuildContext context) {
    final rules = _store.rules(_book);
    final counts = _text.loadedCount > 0 ? _countAll() : null;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      physics: pixAlwaysScroll,
      padding: EdgeInsets.only(bottom: bottom + 24),
      children: [
        _Note(_scope),
        _LoadStatus(text: _text, startLabel: l10n.countEachWord),
        if (rules.isEmpty)
          _Empty(onAdd: _add)
        else
          _Group(
            children: [
              for (final r in rules)
                _RuleRow(
                  rule: r,
                  status: _status(r, counts),
                  onTap: () => _openRule(r),
                  onLongPress: () => _ruleMenu(r),
                  onToggle: (v) => _store.update(_book, r.copyWith(enabled: v)),
                ),
            ],
          ),
        if (rules.isNotEmpty) _Note(l10n.replaceNote),
      ],
    );
  }

  String? _status(ReplaceRule r, Map<int, int>? counts) {
    if (!r.enabled) return l10n.disabled;
    if (counts == null) return null;
    final n = counts[r.id] ?? 0;
    final all = _text.isComplete;
    if (n == 0) return all ? l10n.notFoundIn : l10n.notFoundLoaded;
    return all ? l10n.hitCount(n) : l10n.hitCountLoaded(n);
  }

  Widget _searchTab(BuildContext context) {
    final hits = _hits();
    final existing = _store
        .rules(_book)
        .where((r) => r.from == _query)
        .firstOrNull;
    String? summary;
    if (_query.isNotEmpty) {
      if (hits.isNotEmpty) {
        summary = hits.length > _maxListed
            ? l10n.foundNListed(hits.length, _maxListed)
            : l10n.foundN(hits.length);
      } else if (!_text.isLoading) {
        summary = l10n.nothingFound;
      }
    }
    final listed = hits.length > _maxListed
        ? hits.sublist(0, _maxListed)
        : hits;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Sizes.pageMargin),
          child: _SearchField(
            controller: _search,
            focus: _searchFocus,
            onSubmit: _submit,
          ),
        ),
        _SwitchLine(
          label: l10n.searchReplaced,
          value: _searchReplaced,
          onChanged: (v) => setState(() => _searchReplaced = v),
        ),
        _LoadStatus(text: _text),
        if (summary != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Sizes.pageMargin + 4,
              4,
              Sizes.pageMargin,
              6,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: Palette.text(context, 2),
                    ),
                  ),
                ),
                PillButton(
                  label: existing != null
                      ? l10n.editReplacement
                      : l10n.replaceWith,
                  filled: false,
                  height: 30,
                  fontSize: 13,
                  horizontalPadding: 14,
                  onPressed: () => showRuleDialog(
                    context,
                    _store,
                    _book,
                    rule: existing,
                    from: _query,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _HitList(
            hits: listed,
            showChapters: _text.total > 1,
            onTap: _jump,
          ),
        ),
      ],
    );
  }
}

/// Where a search or a replacement matched: [start]..[end] of [text], the
/// text of block [block] of [chapter].
class _Hit {
  const _Hit(this.chapter, this.block, this.text, this.start, this.end);
  final BookChapter chapter;
  final int block;
  final String text;
  final int start;
  final int end;
}

// ------------------------------------------------------------ rule page

/// One rule: every place it replaces text (or would, when it is off).
class _RulePage extends StatefulWidget {
  const _RulePage({
    required this.store,
    required this.book,
    required this.ruleId,
    required this.text,
  });

  final ReplaceStore store;
  final String book;
  final int ruleId;
  final BookText text;

  @override
  State<_RulePage> createState() => _RulePageState();
}

class _RulePageState extends State<_RulePage> {
  List<ReplaceRule>? _rules;
  TextReplacer? _replacer;
  final _hits = <int, List<_Hit>>{};

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_changed);
    widget.text.addListener(_changed);
    widget.text.load();
  }

  @override
  void dispose() {
    widget.store.removeListener(_changed);
    widget.text.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  List<_Hit> _find(ReplaceRule rule) {
    final rules = widget.store.rules(widget.book);
    if (!identical(rules, _rules)) {
      _rules = rules;
      _hits.clear();
      // A rule that is off shows what it would replace if it were on.
      _replacer = rule.enabled
          ? widget.store.replacer(widget.book)
          : TextReplacer([
              for (final r in rules)
                r.id == rule.id ? r.copyWith(enabled: true) : r,
            ]);
    }
    final replacer = _replacer!;
    return [
      for (final c in widget.text.chapters)
        ...(_hits[c.index] ??= [
          for (var i = 0; i < c.doc.blocks.length; i++)
            if (blockInlines(c.doc.blocks[i]) case final inlines?)
              for (final m in inlineMatches(inlines, replacer))
                if (m.rule.id == rule.id)
                  _Hit(c, i, inlinesText(inlines), m.start, m.end),
        ]),
    ];
  }

  void _jump(_Hit hit) {
    final b = hit.chapter.doc.blocks[hit.block];
    Navigator.of(context).pop(
      ReplaceJump(
        hit.chapter.novel.id,
        b.start,
        title: hit.chapter.novel.title,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rule = widget.store
        .rules(widget.book)
        .where((r) => r.id == widget.ruleId)
        .firstOrNull;
    Widget page(List<Widget> children) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageBar(title: l10n.replacementDetail),
            ...children,
          ],
        ),
      ),
    );
    if (rule == null) {
      return page([
        Expanded(
          child: Center(
            child: Text(
              l10n.ruleGone,
              style: TextStyle(fontSize: 14, color: Palette.text(context, 2)),
            ),
          ),
        ),
      ]);
    }
    final hits = _find(rule);
    final chapters = hits.map((h) => h.chapter.index).toSet().length;
    final listed = hits.length > _maxListed
        ? hits.sublist(0, _maxListed)
        : hits;
    final text = widget.text;
    String summary;
    if (hits.isEmpty) {
      summary = text.isLoading
          ? l10n.searching
          : l10n.notFoundInBook(rule.from);
    } else {
      final n = hits.length;
      final several = text.total > 1;
      summary = rule.enabled
          ? (several ? l10n.replacedNChapters(n, chapters) : l10n.replacedN(n))
          : (several ? l10n.pausedNChapters(n, chapters) : l10n.pausedN(n));
    }
    return page([
      _Group(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Expanded(child: _RuleText(rule, size: 17)),
                CupertinoSwitch(
                  value: rule.enabled,
                  activeTrackColor: Palette.accent,
                  onChanged: (v) => widget.store.update(
                    widget.book,
                    rule.copyWith(enabled: v),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          Sizes.pageMargin,
          10,
          Sizes.pageMargin,
          0,
        ),
        child: Row(
          children: [
            PillButton(
              label: l10n.edit,
              filled: false,
              height: 32,
              fontSize: 14,
              horizontalPadding: 18,
              onPressed: () => showRuleDialog(
                context,
                widget.store,
                widget.book,
                rule: rule,
              ),
            ),
            const SizedBox(width: 10),
            PillButton(
              label: l10n.delete,
              filled: false,
              height: 32,
              fontSize: 14,
              horizontalPadding: 18,
              onPressed: () {
                widget.store.remove(widget.book, rule);
                showToast(l10n.deleted);
                Navigator.of(context).maybePop();
              },
            ),
          ],
        ),
      ),
      _LoadStatus(text: text),
      _Note(summary),
      Expanded(
        child: _HitList(
          hits: listed,
          showChapters: text.total > 1,
          onTap: _jump,
        ),
      ),
    ]);
  }
}

// --------------------------------------------------------------- dialog

/// Asks for the words of a replacement in [book] and saves it: edits
/// [rule] when given, else adds one (replacing [from] when given).
Future<void> showRuleDialog(
  BuildContext context,
  ReplaceStore store,
  String book, {
  ReplaceRule? rule,
  String? from,
}) {
  return showCupertinoDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) =>
        _RuleDialog(store: store, book: book, rule: rule, from: from),
  );
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({
    required this.store,
    required this.book,
    this.rule,
    this.from,
  });

  final ReplaceStore store;
  final String book;
  final ReplaceRule? rule;
  final String? from;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late final _from = TextEditingController(
    text: widget.rule?.from ?? widget.from ?? '',
  );
  late final _to = TextEditingController(text: widget.rule?.to ?? '');

  /// The word is filled in already: what to type is the replacement.
  late final _hasFrom = _from.text.isNotEmpty;
  final _toFocus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _toFocus.dispose();
    super.dispose();
  }

  void _save() {
    final from = _from.text;
    final rule = widget.rule;
    if (from.isEmpty) {
      setState(() => _error = l10n.enterWordFirst);
      return;
    }
    final taken = widget.store
        .rules(widget.book)
        .any((r) => r.from == from && r.id != rule?.id);
    if (taken) {
      setState(() => _error = l10n.wordAlreadyReplaced);
      return;
    }
    if (rule == null) {
      widget.store.add(widget.book, from, _to.text);
    } else {
      widget.store.update(widget.book, rule.copyWith(from: from, to: _to.text));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    TextStyle style() =>
        TextStyle(fontSize: 16, color: Palette.text(context, 0));
    return CupertinoAlertDialog(
      title: Text(
        widget.rule == null ? l10n.addReplacement : l10n.editReplacementTitle,
      ),
      content: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CupertinoTextField(
              controller: _from,
              autofocus: !_hasFrom,
              placeholder: l10n.originalWord,
              style: style(),
              textInputAction: TextInputAction.next,
              // An empty replacement deletes the word: let it be looked at
              // before saving.
              onSubmitted: (_) => _toFocus.requestFocus(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 8),
            CupertinoTextField(
              controller: _to,
              focusNode: _toFocus,
              autofocus: _hasFrom,
              placeholder: l10n.replaceWithHint,
              style: style(),
              onSubmitted: (_) => _save(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFE5484D),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- pieces

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin + 4,
        8,
        Sizes.pageMargin + 4,
        4,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.5,
          color: Palette.text(context, 2),
        ),
      ),
    );
  }
}

/// Rounded card around rows, with hairlines between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin,
        8,
        Sizes.pageMargin,
        4,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Sizes.radius),
        child: ColoredBox(
          color: Palette.card(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Container(
                      height: 0.5,
                      color: Palette.divider(context),
                    ),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// `from → to`; an empty replacement reads 删除.
class _RuleText extends StatelessWidget {
  const _RuleText(this.rule, {this.size = 15});
  final ReplaceRule rule;
  final double size;

  @override
  Widget build(BuildContext context) {
    final strong = Palette.text(context, rule.enabled ? 0 : 2);
    final faint = Palette.text(context, rule.enabled ? 2 : 3);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: rule.from),
          TextSpan(
            text: '  →  ',
            style: TextStyle(color: faint),
          ),
          if (rule.to.isEmpty)
            TextSpan(
              text: l10n.removedMark,
              style: TextStyle(color: faint),
            )
          else
            TextSpan(text: rule.to),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        color: strong,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.rule,
    required this.status,
    required this.onTap,
    required this.onLongPress,
    required this.onToggle,
  });

  final ReplaceRule rule;
  final String? status;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      child: PressableRow(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RuleText(rule),
                    if (status != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          status!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Palette.text(context, 2),
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CupertinoSwitch(
                value: rule.enabled,
                activeTrackColor: Palette.accent,
                onChanged: onToggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
      child: Column(
        children: [
          Text(
            l10n.noReplacements,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.replaceEmptyNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: Palette.text(context, 2),
            ),
          ),
          const SizedBox(height: 20),
          PillButton(
            label: l10n.addReplacement,
            height: 38,
            fontSize: 15,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focus,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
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
                    controller: controller,
                    focusNode: focus,
                    textInputAction: TextInputAction.search,
                    onSubmitted: onSubmit,
                    cursorColor: Palette.accent,
                    style: TextStyle(
                      fontSize: 15,
                      color: Palette.text(context, 0),
                    ),
                    decoration: InputDecoration.collapsed(
                      hintText: l10n.searchBookText,
                      hintStyle: TextStyle(
                        fontSize: 15,
                        color: Palette.text(context, 3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
        CupertinoButton(
          padding: const EdgeInsets.only(left: 12),
          minimumSize: const Size(44, 36),
          onPressed: () => onSubmit(controller.text),
          child: Text(
            l10n.search,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Palette.text(context, 0),
            ),
          ),
        ),
      ],
    );
  }
}

class _SwitchLine extends StatelessWidget {
  const _SwitchLine({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return PressableRow(
      onTap: () => onChanged(!value),
      padding: const EdgeInsets.fromLTRB(Sizes.pageMargin + 4, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: Palette.text(context, 1)),
            ),
          ),
          Transform.scale(
            scale: 0.8,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: Palette.accent,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

/// How far loading the book has got; offers to start or retry.
class _LoadStatus extends StatelessWidget {
  const _LoadStatus({required this.text, this.startLabel});

  final BookText text;

  /// Shown, tappable, before anything was loaded; nothing when null.
  final String? startLabel;

  @override
  Widget build(BuildContext context) {
    final t = text;
    final style = TextStyle(
      fontSize: 12.5,
      color: Palette.text(context, 2),
      fontFeatures: tabular,
    );
    Widget line(String label, {VoidCallback? onTap, bool busy = false}) {
      return PressableRow(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(
          Sizes.pageMargin + 4,
          6,
          Sizes.pageMargin + 4,
          6,
        ),
        child: Row(
          children: [
            if (busy) ...[
              const CupertinoActivityIndicator(radius: 6),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, style: style)),
            if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(
                  busy ? '' : '›',
                  style: style.copyWith(color: Palette.accent),
                ),
              ),
          ],
        ),
      );
    }

    if (t.error != null) {
      return line(l10n.chapterListNotLoaded, onTap: t.load);
    }
    if (t.isLoading) {
      return line(
        t.novels == null
            ? l10n.fetchingChapters
            : l10n.loadingChapterN(t.loadedCount + t.failedCount, t.total),
        busy: true,
      );
    }
    if (t.novels == null) {
      final label = startLabel;
      return label == null
          ? const SizedBox.shrink()
          : line(label, onTap: t.load);
    }
    if (t.failedCount > 0) {
      return line(l10n.chaptersFailed(t.failedCount), onTap: t.load);
    }
    if (t.total > 1) return line(l10n.allChaptersLoaded(t.total));
    return const SizedBox.shrink();
  }
}

/// Hits, under a heading per chapter when the book has several.
class _HitList extends StatelessWidget {
  const _HitList({
    required this.hits,
    required this.showChapters,
    required this.onTap,
  });

  final List<_Hit> hits;
  final bool showChapters;
  final void Function(_Hit hit) onTap;

  @override
  Widget build(BuildContext context) {
    // Headings and hits in one flat list: (chapter, count) or a hit.
    final rows = <Object>[];
    BookChapter? last;
    for (final h in hits) {
      if (showChapters && !identical(h.chapter, last)) {
        last = h.chapter;
        rows.add((
          h.chapter,
          hits.where((x) => identical(x.chapter, last)).length,
        ));
      }
      rows.add(h);
    }
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView.builder(
      physics: pixAlwaysScroll,
      padding: EdgeInsets.only(bottom: bottom + 24),
      itemCount: rows.length,
      itemBuilder: (context, i) => switch (rows[i]) {
        (BookChapter c, int n) => _ChapterHeading(chapter: c, count: n),
        _Hit h => _HitRow(hit: h, onTap: () => onTap(h)),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _ChapterHeading extends StatelessWidget {
  const _ChapterHeading({required this.chapter, required this.count});
  final BookChapter chapter;
  final int count;

  @override
  Widget build(BuildContext context) {
    final title = chapter.novel.title.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin + 4,
        14,
        Sizes.pageMargin + 4,
        4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.isEmpty
                  ? l10n.chapterN(chapter.index + 1)
                  : l10n.chapterNTitle(chapter.index + 1, title),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Palette.text(context, 1),
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12.5,
              color: Palette.text(context, 2),
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({required this.hit, required this.onTap});
  final _Hit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = textExcerpt(hit.text, hit.start, hit.end);
    return PressableRow(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin + 4,
        8,
        Sizes.pageMargin + 4,
        8,
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: e.before.trimLeft()),
            TextSpan(
              text: e.match,
              style: TextStyle(
                color: Palette.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(text: e.after),
          ],
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: Palette.text(context, 1),
        ),
      ),
    );
  }
}
