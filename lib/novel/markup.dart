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
library;

import 'dart:isolate';

// ---------------------------------------------------------------- inlines

sealed class NovelInline {
  const NovelInline();

  /// Text this inline contributes when copied.
  String get plain;
}

class InlineText extends NovelInline {
  const InlineText(this.text);
  final String text;
  @override
  String get plain => text;
}

class InlineRuby extends NovelInline {
  const InlineRuby(this.base, this.ruby);
  final String base;
  final String ruby;
  @override
  String get plain => base;
}

class InlineLink extends NovelInline {
  const InlineLink(this.text, this.url);
  final String text;
  final String url;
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

final _chapterLine = RegExp(r'^\s*\[chapter:(.*)\]\s*$');

final _blockTag = RegExp(
  r'\[newpage\]|\[uploadedimage:(\d+)\]|\[pixivimage:(\d+)(?:-(\d+))?\]',
);

final _inlineTag = RegExp(
  r'\[\[rb:(.+?)>(.+?)\]\]|\[\[jumpuri:(.+?)>(.+?)\]\]|\[jump:(\d+)\]',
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
    final chapter = _chapterLine.firstMatch(text);
    if (chapter != null) {
      final block = ChapterBlock(start, end, parseInlines(chapter[1]!.trim()));
      chapters.add(NovelChapter(blocks.length, block.title));
      add(block);
      return;
    }
    var at = 0;
    for (final m in _blockTag.allMatches(text)) {
      addText(start + at, start + m.start);
      at = m.end;
      final s = start + m.start, e = start + m.end;
      if (m[1] != null) {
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
    final last = nl < 0;
    if (last) nl = len;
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

List<NovelInline> parseInlines(String text) {
  final out = <NovelInline>[];
  var at = 0;
  for (final m in _inlineTag.allMatches(text)) {
    if (m.start > at) out.add(InlineText(text.substring(at, m.start)));
    at = m.end;
    if (m[1] != null) {
      out.add(InlineRuby(m[1]!.trim(), m[2]!.trim()));
    } else if (m[3] != null) {
      out.add(InlineLink(m[3]!.trim(), m[4]!.trim()));
    } else {
      out.add(InlinePageJump(int.parse(m[5]!)));
    }
  }
  if (at < text.length) out.add(InlineText(text.substring(at)));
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
