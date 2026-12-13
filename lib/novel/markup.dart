/// Pixiv novel markup → blocks the reader can render lazily.
///
/// Ported from Pixes `utils/novel_markup.dart`, with these changes:
/// - every block keeps its offsets into the raw text, so reading progress is
///   stored by text position and survives font-size changes (spec §12);
/// - blank lines fold into the next paragraph's spacing instead of being
///   their own list items (fewer children, no empty rows to lay out);
/// - very long lines are split at sentence ends, so no single list item
///   is thousands of characters tall;
/// - [parseNovelAsync] parses big texts off the UI isolate
///   (Pixes parsed them on the UI isolate and stalled).
///
/// Markup:
/// * `[newpage]` starts a new page.
/// * `[chapter:title]` is a chapter heading (on its own line).
/// * `[uploadedimage:id]` is an image uploaded with the novel.
/// * `[pixivimage:id]` / `[pixivimage:id-page]` embeds an illustration.
/// * `[[rb:base > ruby]]` is ruby (furigana).
/// * `[[jumpuri:text > url]]` is a link.
/// * `[jump:n]` links to page `n` of the novel.
/// * `[b:text]` is bold, `[i:text]` italic.
/// * `[[emphasismark:text > ﹅]]` puts emphasis marks (傍点) over each
///   character; the mark is whatever character follows the `>`.
///
/// Pixiv's own reader (its PEG grammar on pixiv.net) lets bold, italic and
/// emphasis hold other inline tags, such as ruby; so does this parser.
library;

import 'dart:isolate';
import 'dart:math' as math;

// ---------------------------------------------------------------- inlines

sealed class NovelInline {
  const NovelInline();

  /// Text this inline contributes when copied.
  String get plain;
}

/// Bold and italic come from `[b:]` / `[i:]` around the inline.
class InlineText extends NovelInline {
  const InlineText(this.text, {this.bold = false, this.italic = false});
  final String text;
  final bool bold;
  final bool italic;
  @override
  String get plain => text;
}

class InlineRuby extends NovelInline {
  const InlineRuby(
    this.base,
    this.ruby, {
    this.bold = false,
    this.italic = false,
  });
  final String base;
  final String ruby;
  final bool bold;
  final bool italic;
  @override
  String get plain => base;
}

class InlineLink extends NovelInline {
  const InlineLink(
    this.text,
    this.url, {
    this.bold = false,
    this.italic = false,
  });
  final String text;
  final String url;
  final bool bold;
  final bool italic;
  @override
  String get plain => text;
}

/// `[[emphasismark:text > mark]]`: [mark] (one character, such as ﹅ or ・)
/// over every character of [text].
class InlineEmphasis extends NovelInline {
  const InlineEmphasis(
    this.text,
    this.mark, {
    this.bold = false,
    this.italic = false,
  });
  final String text;
  final String mark;
  final bool bold;
  final bool italic;
  @override
  String get plain => text;
}

class InlinePageJump extends NovelInline {
  const InlinePageJump(this.page);
  final int page;
  @override
  String get plain => '';
}

// ----------------------------------------------------------------- blocks

sealed class NovelBlock {
  const NovelBlock(this.start, this.end);

  /// Offsets into the raw text, `[start, end)`.
  final int start;
  final int end;

  int get length => end - start;
}

/// Spacing above a paragraph.
abstract final class Gap {
  /// Continues the block above (a split long line, or right after a
  /// heading, page break or image, which bring their own spacing).
  static const none = -1;

  /// Ordinary paragraph spacing (about half a line).
  static const normal = 0;

  /// The author's blank lines are kept, up to this many.
  static const maxLines = 6;
}

class ParagraphBlock extends NovelBlock {
  const ParagraphBlock(
    super.start,
    super.end,
    this.inlines, {
    this.gap = Gap.normal,
  });

  final List<NovelInline> inlines;

  /// [Gap.none], [Gap.normal], or the number of blank lines above.
  final int gap;

  String get plain => inlines.map((e) => e.plain).join();
}

class ChapterBlock extends NovelBlock {
  const ChapterBlock(super.start, super.end, this.inlines);

  final List<NovelInline> inlines;

  String get title => inlines.map((e) => e.plain).join().trim();

  /// [title] on one line, for the table of contents.
  String get tocTitle => title.replaceAll(RegExp(r'\s*\n\s*'), ' ');
}

/// The start of page [page] (the first page has no break).
class PageBreakBlock extends NovelBlock {
  const PageBreakBlock(super.start, super.end, this.page);
  final int page;
}

/// `[uploadedimage:id]` → [key] is the id; `[pixivimage:id-page]` → [key]
/// is `id` or `id-page` as written, [illustId] and the 1-based [page].
class ImageBlock extends NovelBlock {
  const ImageBlock(
    super.start,
    super.end, {
    required this.key,
    this.illustId,
    this.page = 1,
  });

  final String key;
  final String? illustId;
  final int page;

  bool get isIllust => illustId != null;
}

// -------------------------------------------------------------------- doc

class NovelChapter {
  const NovelChapter(this.block, this.title);

  /// Index into [NovelDoc.blocks].
  final int block;
  final String title;
}

class NovelDoc {
  const NovelDoc({
    required this.blocks,
    required this.length,
    this.chapters = const [],
    this.pages = 1,
    this.japanese = false,
  });

  final List<NovelBlock> blocks;

  /// Length of the raw text.
  final int length;

  final List<NovelChapter> chapters;
  final int pages;

  /// Contains kana: render with a Japanese locale so kanji use Japanese
  /// glyph forms.
  final bool japanese;

  static const empty = NovelDoc(blocks: [], length: 0);

  /// Index of the block holding raw [offset] (the last block that starts at
  /// or before it). -1 when there are no blocks.
  int blockAt(int offset) {
    if (blocks.isEmpty) return -1;
    var lo = 0, hi = blocks.length - 1;
    if (offset <= blocks.first.start) return 0;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (blocks[mid].start <= offset) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// Raw offset [fraction] of the way through block [index].
  int offsetIn(int index, double fraction) {
    if (index < 0 || blocks.isEmpty) return 0;
    if (index >= blocks.length) return length;
    final b = blocks[index];
    return b.start + (b.length * fraction.clamp(0.0, 1.0)).round();
  }

  /// How far through block [index] raw [offset] is.
  double fractionIn(int index, int offset) {
    if (index < 0 || index >= blocks.length) return 0;
    final b = blocks[index];
    if (b.length <= 0) return 0;
    return ((offset - b.start) / b.length).clamp(0.0, 1.0);
  }

  /// Block index where page [page] starts; -1 for page 1 (the top).
  int pageStart(int page) {
    if (page <= 1) return -1;
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (b is PageBreakBlock && b.page == page) return i;
    }
    return -1;
  }
}

// ----------------------------------------------------------------- parser

/// Texts shorter than this parse on the calling isolate: spawning costs
/// more than parsing.
const _isolateThreshold = 8000;

/// Parses [text], off the UI isolate when it is long.
Future<NovelDoc> parseNovelAsync(String text) {
  if (text.length < _isolateThreshold) return Future.value(parseNovel(text));
  return Isolate.run(() => parseNovel(text));
}

/// Lines longer than this are split near a sentence end.
const _splitAt = 1200;

/// Never cut a piece shorter than this.
const _minPiece = 600;

/// Cut anyway when no sentence end shows up by this length.
const _hardCut = 2400;

const _chapterOpen = '[chapter:';

final _blockTag = RegExp(
  r'\[newpage\]|\[uploadedimage:(\d+)\]|\[pixivimage:(\d+)(?:-(\d+))?\]',
);

NovelDoc parseNovel(String raw) {
  final blocks = <NovelBlock>[];
  final chapters = <NovelChapter>[];
  var page = 1;
  var blank = 0;

  int gapForNext() {
    if (blocks.isEmpty || blocks.last is! ParagraphBlock) return Gap.none;
    return blank == 0 ? Gap.normal : blank.clamp(1, Gap.maxLines);
  }

  void add(NovelBlock b) {
    blocks.add(b);
    blank = 0;
  }

  void addText(int start, int end) {
    // Trim only for the emptiness test: leading full-width spaces are the
    // author's indentation and stay.
    if (raw.substring(start, end).trim().isEmpty) return;
    var gap = gapForNext();
    for (final (s, e) in _pieces(raw, start, end)) {
      add(ParagraphBlock(s, e, parseInlines(raw.substring(s, e)), gap: gap));
      gap = Gap.none;
    }
  }

  void line(int start, int end) {
    final text = raw.substring(start, end);
    if (text.trim().isEmpty) {
      blank++;
      return;
    }
    var at = 0;
    for (final (ms, me, m) in _blockTags(text)) {
      addText(start + at, start + ms);
      at = me;
      final s = start + ms, e = start + me;
      if (m == null) {
        // A chapter heading; in the middle of a line it splits the line,
        // as on Pixiv.
        final title = text.substring(ms + _chapterOpen.length, me - 1).trim();
        final block = ChapterBlock(s, e, parseInlines(title));
        chapters.add(NovelChapter(blocks.length, block.tocTitle));
        add(block);
      } else if (m[1] != null) {
        add(ImageBlock(s, e, key: m[1]!));
      } else if (m[2] != null) {
        final p = int.tryParse(m[3] ?? '') ?? 1;
        add(
          ImageBlock(
            s,
            e,
            key: m[3] == null ? m[2]! : '${m[2]}-${m[3]}',
            illustId: m[2],
            page: p < 1 ? 1 : p,
          ),
        );
      } else {
        page++;
        add(PageBreakBlock(s, e, page));
      }
    }
    addText(start + at, end);
  }

  var pos = 0;
  final len = raw.length;
  while (true) {
    var nl = raw.indexOf('\n', pos);
    if (nl < 0) nl = len;
    // Pixiv lets chapter titles and link texts run over several lines:
    // read the lines such a tag spans as one.
    nl = _tagSpanEnd(raw, pos, nl);
    final last = nl >= len;
    var end = nl;
    if (end > pos && raw.codeUnitAt(end - 1) == 0x0D) end--;
    line(pos, end);
    if (last) break;
    pos = nl + 1;
  }

  return NovelDoc(
    blocks: blocks,
    length: len,
    chapters: chapters,
    pages: page,
    japanese: _hasKana(raw),
  );
}

/// The inlines of one line of text. Markup that does not close properly is
/// left as plain text, as Pixiv does.
List<NovelInline> parseInlines(String text) {
  if (!text.contains('[')) return text.isEmpty ? const [] : [InlineText(text)];
  return _Inlines(text).seq(0, const {}).$1;
}

/// A small recursive-descent parser for inline markup.
class _Inlines {
  _Inlines(this.s);
  final String s;

  /// Inlines from [at] until the end of the text or the first of [stops]
  /// outside a tag; returns them and where it stopped.
  (List<NovelInline>, int) seq(
    int at,
    Set<int> stops, {
    bool bold = false,
    bool italic = false,
  }) {
    final out = <NovelInline>[];
    var from = at;
    var i = at;
    void flush(int to) {
      if (to > from) {
        out.add(InlineText(s.substring(from, to), bold: bold, italic: italic));
      }
    }

    while (i < s.length) {
      final c = s.codeUnitAt(i);
      if (stops.contains(c)) break;
      if (c == 0x5B) {
        final t = _tag(i, bold, italic);
        if (t != null) {
          flush(i);
          out.addAll(t.$1);
          i = from = t.$2;
          continue;
        }
      }
      i++;
    }
    flush(i);
    return (out, i);
  }

  /// The tag starting at [at] (a `[`), or null when there is none.
  (List<NovelInline>, int)? _tag(int at, bool bold, bool italic) {
    if (s.startsWith('[[rb:', at)) {
      final p = _pair(at + 5);
      if (p == null) return null;
      final (trimmed, ruby, end) = p;
      // Ruby over spaces is a known trick: keep the spaces then.
      final base = trimmed.isEmpty
          ? s.substring(at + 5, s.indexOf('>', at + 5))
          : trimmed;
      if (base.isEmpty) return null;
      return ([InlineRuby(base, ruby, bold: bold, italic: italic)], end);
    }
    if (s.startsWith('[[jumpuri:', at)) {
      final p = _pair(at + 10);
      if (p == null) return null;
      final (title, url, end) = p;
      if (url.isEmpty) return null;
      final text = title.isEmpty ? url : title;
      return ([InlineLink(text, url, bold: bold, italic: italic)], end);
    }
    if (s.startsWith('[jump:', at)) {
      var i = at + 6;
      while (i < s.length && _isDigit(s.codeUnitAt(i))) {
        i++;
      }
      if (i == at + 6 || i >= s.length || s.codeUnitAt(i) != 0x5D) return null;
      return ([InlinePageJump(int.parse(s.substring(at + 6, i)))], i + 1);
    }
    if (s.startsWith('[b:', at) || s.startsWith('[i:', at)) {
      final isBold = s.codeUnitAt(at + 1) == 0x62;
      final (inner, end) = seq(
        at + 3,
        const {0x5D},
        bold: bold || isBold,
        italic: italic || !isBold,
      );
      if (end >= s.length) return null; // no closing ]
      final trimmed = _trim(inner);
      if (trimmed.isEmpty) return null;
      return (trimmed, end + 1);
    }
    if (s.startsWith('[[emphasismark:', at)) {
      final (inner, gt) = seq(
        at + 15,
        const {0x3E, 0x5D}, // > ]
        bold: bold,
        italic: italic,
      );
      if (gt >= s.length || s.codeUnitAt(gt) != 0x3E) return null;
      final close = s.indexOf(']]', gt + 1);
      if (close < 0) return null;
      final mark = _firstChar(s.substring(gt + 1, close).trim());
      final content = _trim(inner);
      if (content.isEmpty) return null;
      return (
        [
          for (final e in content)
            if (e is InlineText && mark.isNotEmpty)
              InlineEmphasis(e.text, mark, bold: e.bold, italic: e.italic)
            else
              e,
        ],
        close + 2,
      );
    }
    return null;
  }

  /// `a > b]]` from [at]: both sides trimmed, and the offset after `]]`.
  /// The left side may not hold `]]`.
  (String, String, int)? _pair(int at) {
    final gt = s.indexOf('>', at);
    if (gt < 0) return null;
    final early = s.indexOf(']]', at);
    if (early >= 0 && early < gt) return null;
    final close = s.indexOf(']]', gt + 1);
    if (close < 0) return null;
    return (
      s.substring(at, gt).trim(),
      s.substring(gt + 1, close).trim(),
      close + 2,
    );
  }
}

/// The block tags of [text] in order: `(start, end, match)`, where a null
/// match is a `[chapter:…]` heading.
Iterable<(int, int, RegExpMatch?)> _blockTags(String text) sync* {
  var i = 0;
  while (i < text.length) {
    final m = _blockTag.allMatches(text, i).firstOrNull;
    final c = text.indexOf(_chapterOpen, i);
    final ce = c < 0 ? -1 : _chapterEnd(text, c);
    if (ce > 0 && (m == null || c <= m.start)) {
      yield (c, ce, null);
      i = ce;
      continue;
    }
    if (m == null) return;
    yield (m.start, m.end, m);
    i = m.end;
  }
}

/// The offset after the `]` closing the `[chapter:` at [at] (tags inside
/// the title nest), or -1. Stops looking at [limit].
int _chapterEnd(String text, int at, {int? limit}) {
  var depth = 1;
  final stop = math.min(text.length, limit ?? text.length);
  for (var i = at + _chapterOpen.length; i < stop; i++) {
    final c = text.codeUnitAt(i);
    if (c == 0x5B) {
      depth++;
    } else if (c == 0x5D && --depth == 0) {
      return i + 1;
    }
  }
  return -1;
}

/// Tags whose text may hold line breaks, and what closes each.
const _spanning = [
  ('[chapter:', ']'),
  ('[[jumpuri:', ']]'),
  ('[[rb:', ']]'),
  ('[[emphasismark:', ']]'),
  ('[b:', ']'),
  ('[i:', ']'),
];

/// How far a tag spans past a line break, in characters, at most.
const _maxSpan = 400;

/// The end of the line starting at [start] (ending at [end]), extended to
/// the end of a later line when a tag opened on it closes there.
int _tagSpanEnd(String raw, int start, int end) {
  if (raw.indexOf('[', start) case final b when b < 0 || b >= end) {
    return end;
  }
  var i = start;
  while (i < end) {
    final open = raw.indexOf('[', i);
    if (open < 0 || open >= end) break;
    var next = open + 1;
    for (final (opener, closer) in _spanning) {
      if (!raw.startsWith(opener, open)) continue;
      final close = opener == _chapterOpen
          ? _chapterEnd(raw, open, limit: end + _maxSpan) - 1
          : raw.indexOf(closer, open + opener.length);
      if (close < 0) break;
      if (close >= end) {
        if (close - end > _maxSpan) break;
        if (raw.substring(open, close + 1).contains('[newpage]')) break;
        final nl = raw.indexOf('\n', close);
        end = nl < 0 ? raw.length : nl;
      }
      next = close + closer.length;
      break;
    }
    i = next;
  }
  return end;
}

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

/// The first character of [s] (a surrogate pair counts as one).
String _firstChar(String s) {
  if (s.isEmpty) return s;
  final c = s.codeUnitAt(0);
  final pair = c >= 0xD800 && c <= 0xDBFF && s.length > 1;
  return s.substring(0, pair ? 2 : 1);
}

/// [inlines] without whitespace at either end, as Pixiv trims tag content.
List<NovelInline> _trim(List<NovelInline> inlines) {
  final out = List.of(inlines);
  if (out.isNotEmpty && out.first is InlineText) {
    final t = out.first as InlineText;
    final text = t.text.trimLeft();
    if (text.isEmpty) {
      out.removeAt(0);
    } else {
      out[0] = InlineText(text, bold: t.bold, italic: t.italic);
    }
  }
  if (out.isNotEmpty && out.last is InlineText) {
    final t = out.last as InlineText;
    final text = t.text.trimRight();
    if (text.isEmpty) {
      out.removeLast();
    } else {
      out[out.length - 1] = InlineText(text, bold: t.bold, italic: t.italic);
    }
  }
  return out;
}

/// Splits `raw[start, end)` into pieces of at most about [_splitAt]
/// characters, cutting after a sentence end (and any closing brackets
/// after it), never inside `[[…]]` or `[…]`.
Iterable<(int, int)> _pieces(String raw, int start, int end) sync* {
  if (end - start <= _splitAt) {
    yield (start, end);
    return;
  }
  var pieceStart = start;
  var depth = 0;
  var i = start;
  while (i < end) {
    final c = raw.codeUnitAt(i);
    if (c == 0x5B) {
      depth++;
    } else if (c == 0x5D && depth > 0) {
      depth--;
    }
    final size = i - pieceStart + 1;
    // An unclosed "[" in plain text must not block splitting for ever.
    if (size >= _hardCut * 2) depth = 0;
    var cut = -1;
    if (depth == 0 && size >= _minPiece && end - (i + 1) >= _minPiece / 2) {
      if (_sentenceEnd(c)) {
        var j = i + 1;
        while (j < end && _closing(raw.codeUnitAt(j))) {
          j++;
        }
        cut = j;
      } else if (size >= _hardCut) {
        cut = i + 1;
      }
    }
    if (cut > 0 && cut < end) {
      yield (pieceStart, cut);
      pieceStart = cut;
      i = cut;
      continue;
    }
    i++;
  }
  if (pieceStart < end) yield (pieceStart, end);
}

bool _sentenceEnd(int c) =>
    c == 0x3002 || // 。
    c == 0xFF01 || // ！
    c == 0xFF1F || // ？
    c == 0x2026 || // …
    c == 0x21 || // !
    c == 0x3F || // ?
    c == 0x2E; // .

bool _closing(int c) =>
    c == 0x300D || // 」
    c == 0x300F || // 』
    c == 0xFF09 || // ）
    c == 0x201D || // ”
    c == 0x2019 || // ’
    c == 0x3011 || // 】
    c == 0x29 || // )
    c == 0x22 || // "
    c == 0x3002 || // 。 (e.g. "…。")
    c == 0xFF01 ||
    c == 0xFF1F ||
    c == 0x2026;

bool _hasKana(String raw) {
  final n = raw.length < 4000 ? raw.length : 4000;
  var kana = 0;
  for (var i = 0; i < n; i++) {
    final c = raw.codeUnitAt(i);
    // Hiragana and katakana, minus the middle dot and prolonged sound mark
    // that Chinese text also uses.
    if (c >= 0x3041 && c <= 0x30FA && c != 0x30FB) {
      if (++kana >= 12) return true;
    }
  }
  return false;
}
