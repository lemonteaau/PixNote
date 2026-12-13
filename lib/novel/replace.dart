/// Words the reader replaces in the text of a novel (spec §12: 文字替换规则).
///
/// Ported from Pixes `utils/novel_replace.dart`. Replacements only touch
/// what is read: plain text, the base text of ruby and the text of links.
/// Markup, link targets and ruby readings are left alone, and every block
/// keeps its offsets into the raw text, so reading progress (stored as a
/// text offset) stays valid whatever the rules do.
library;

import 'dart:isolate';

import 'markup.dart';

class ReplaceRule {
  const ReplaceRule({
    required this.id,
    required this.from,
    required this.to,
    this.enabled = true,
  });

  final int id;

  /// The text to replace.
  final String from;

  /// What [from] becomes. Empty removes it.
  final String to;

  final bool enabled;

  ReplaceRule copyWith({String? from, String? to, bool? enabled}) =>
      ReplaceRule(
        id: id,
        from: from ?? this.from,
        to: to ?? this.to,
        enabled: enabled ?? this.enabled,
      );

  /// The same rule under another id (a copy in another book).
  ReplaceRule copyWithId(int id) =>
      ReplaceRule(id: id, from: from, to: to, enabled: enabled);

  Map<String, dynamic> toJson() => {
    'i': id,
    'f': from,
    't': to,
    if (!enabled) 'x': 1,
  };

  /// Null for an entry this version cannot read.
  static ReplaceRule? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['i'], from = j['f'], to = j['t'];
    if (id is! int || from is! String || to is! String) return null;
    return ReplaceRule(id: id, from: from, to: to, enabled: j['x'] != 1);
  }

  @override
  bool operator ==(Object other) =>
      other is ReplaceRule &&
      other.id == id &&
      other.from == from &&
      other.to == to &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, from, to, enabled);

  @override
  String toString() => 'ReplaceRule($id, $from → $to${enabled ? '' : ', off'})';
}

/// Text that [rule] replaces, from [start] to [end].
class ReplaceMatch {
  const ReplaceMatch(this.rule, this.start, this.end);

  final ReplaceRule rule;
  final int start;
  final int end;
}

/// Replaces the words of a set of rules in one pass. Where words overlap the
/// longest one wins, and text put in by a rule is not replaced again, so the
/// order of the rules does not matter.
class TextReplacer {
  TextReplacer._(this.rules, this._byWord, this._pattern);

  factory TextReplacer(Iterable<ReplaceRule> rules) {
    final byWord = <String, ReplaceRule>{};
    for (final rule in rules) {
      if (rule.enabled && rule.from.isNotEmpty) {
        byWord.putIfAbsent(rule.from, () => rule);
      }
    }
    if (byWord.isEmpty) return empty;
    // Alternatives are tried in order, so the longest word has to come first.
    final words = byWord.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return TextReplacer._(
      List.unmodifiable(byWord.values),
      byWord,
      RegExp(words.map(RegExp.escape).join('|')),
    );
  }

  static final empty = TextReplacer._(const [], const {}, null);

  /// The rules that take part: enabled, with a word, first of each word.
  final List<ReplaceRule> rules;

  final Map<String, ReplaceRule> _byWord;
  final RegExp? _pattern;

  bool get isEmpty => _pattern == null;

  Iterable<ReplaceMatch> matches(String text) sync* {
    final pattern = _pattern;
    if (pattern == null) return;
    for (final m in pattern.allMatches(text)) {
      yield ReplaceMatch(_byWord[m[0]]!, m.start, m.end);
    }
  }

  String apply(String text) {
    final pattern = _pattern;
    if (pattern == null) return text;
    return text.replaceAllMapped(pattern, (m) => _byWord[m[0]]!.to);
  }
}

// ------------------------------------------------------------------ blocks

/// [doc] with the replacements of [replacer] applied. Every block keeps its
/// index and raw offsets; chapter titles follow their headings.
NovelDoc replaceDoc(NovelDoc doc, TextReplacer replacer) {
  if (replacer.isEmpty) return doc;
  final blocks = replaceBlocks(doc.blocks, replacer);
  if (identical(blocks, doc.blocks)) return doc;
  return NovelDoc(
    blocks: blocks,
    length: doc.length,
    chapters: [
      for (final c in doc.chapters)
        switch (blocks[c.block]) {
          ChapterBlock b => NovelChapter(c.block, b.tocTitle),
          _ => c,
        },
    ],
    pages: doc.pages,
    japanese: doc.japanese,
  );
}

/// [blocks] with the replacements applied; blocks nothing changed in are
/// the same objects, and the list itself when nothing changed at all.
List<NovelBlock> replaceBlocks(List<NovelBlock> blocks, TextReplacer replacer) {
  if (replacer.isEmpty) return blocks;
  List<NovelBlock>? out;
  for (var i = 0; i < blocks.length; i++) {
    final NovelBlock? next;
    switch (blocks[i]) {
      case ParagraphBlock b:
        final r = _replaceInlines(b.inlines, replacer);
        next = r == null ? null : ParagraphBlock(b.start, b.end, r, gap: b.gap);
      case ChapterBlock b:
        final r = _replaceInlines(b.inlines, replacer);
        next = r == null ? null : ChapterBlock(b.start, b.end, r);
      default:
        next = null;
    }
    if (next != null) (out ??= List.of(blocks))[i] = next;
  }
  return out ?? blocks;
}

/// Null when nothing changed.
List<NovelInline>? _replaceInlines(
  List<NovelInline> inlines,
  TextReplacer replacer,
) {
  List<NovelInline>? out;
  for (var i = 0; i < inlines.length; i++) {
    final e = inlines[i];
    final NovelInline next = switch (e) {
      InlineText(:final text, :final bold, :final italic) => _changed(
        e,
        text,
        replacer,
        (t) => InlineText(t, bold: bold, italic: italic),
      ),
      InlineRuby(:final base, :final ruby, :final bold, :final italic) =>
        _changed(
          e,
          base,
          replacer,
          (t) => InlineRuby(t, ruby, bold: bold, italic: italic),
        ),
      InlineLink(:final text, :final url, :final bold, :final italic) =>
        _changed(
          e,
          text,
          replacer,
          (t) => InlineLink(t, url, bold: bold, italic: italic),
        ),
      InlineEmphasis(:final text, :final mark, :final bold, :final italic) =>
        _changed(
          e,
          text,
          replacer,
          (t) => InlineEmphasis(t, mark, bold: bold, italic: italic),
        ),
      InlinePageJump() => e,
    };
    if (!identical(next, e)) (out ??= List.of(inlines))[i] = next;
  }
  return out;
}

NovelInline _changed(
  NovelInline had,
  String text,
  TextReplacer replacer,
  NovelInline Function(String) make,
) {
  final r = replacer.apply(text);
  return r == text ? had : make(r);
}

/// The inlines of a block of text, or null when [block] has no text.
List<NovelInline>? blockInlines(NovelBlock block) => switch (block) {
  ParagraphBlock(:final inlines) || ChapterBlock(:final inlines) => inlines,
  _ => null,
};

/// The text of [inlines] as it reads, without markup.
String inlinesText(List<NovelInline> inlines) {
  if (inlines.length == 1) return inlines.first.plain;
  return inlines.map((e) => e.plain).join();
}

/// What [replacer] replaces in [inlines], with offsets into [inlinesText].
/// A word split across inlines is not replaced.
Iterable<ReplaceMatch> inlineMatches(
  List<NovelInline> inlines,
  TextReplacer replacer,
) sync* {
  var offset = 0;
  for (final e in inlines) {
    final text = e.plain;
    for (final m in replacer.matches(text)) {
      yield ReplaceMatch(m.rule, m.start + offset, m.end + offset);
    }
    offset += text.length;
  }
}

/// A line cut down to the part around [start]..[end].
typedef TextExcerpt = ({String before, String match, String after});

TextExcerpt textExcerpt(
  String text,
  int start,
  int end, {
  int before = 24,
  int after = 48,
}) {
  final from = start - before;
  final to = end + after;
  return (
    before: from > 0
        ? '…${text.substring(from, start)}'
        : text.substring(0, start),
    match: text.substring(start, end),
    after: to < text.length
        ? '${text.substring(end, to)}…'
        : text.substring(end),
  );
}

// ----------------------------------------------------------------- parsing

/// Texts shorter than this parse on the calling isolate (as in markup.dart).
const _isolateThreshold = 8000;

/// Parses [raw] and applies [replacer], off the UI isolate when it is long.
Future<NovelDoc> parseNovelReplaced(String raw, TextReplacer replacer) {
  if (replacer.isEmpty) return parseNovelAsync(raw);
  final job = _parseJob(raw, replacer.rules);
  if (raw.length < _isolateThreshold) return Future.value(job());
  return Isolate.run(job);
}

/// Only the raw text and the plain rules go to the other isolate; the
/// pattern is built again there.
NovelDoc Function() _parseJob(String raw, List<ReplaceRule> rules) =>
    () => replaceDoc(parseNovel(raw), TextReplacer(rules));
