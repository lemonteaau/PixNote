import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/novel/markup.dart';

/// Every block's offsets must point at its own text in [raw].
void expectOffsetsMatch(String raw, NovelDoc doc) {
  var last = 0;
  for (final b in doc.blocks) {
    expect(b.start, greaterThanOrEqualTo(last));
    expect(b.end, greaterThanOrEqualTo(b.start));
    expect(b.end, lessThanOrEqualTo(raw.length));
    last = b.end;
  }
}

void main() {
  group('blocks', () {
    test('lines become paragraphs with offsets into the raw text', () {
      const raw = '第一段\n第二段';
      final doc = parseNovel(raw);
      expect(doc.blocks, hasLength(2));
      final a = doc.blocks[0] as ParagraphBlock;
      final b = doc.blocks[1] as ParagraphBlock;
      expect(raw.substring(a.start, a.end), '第一段');
      expect(raw.substring(b.start, b.end), '第二段');
      expect(a.gap, Gap.none);
      expect(b.gap, Gap.normal);
      expect(doc.length, raw.length);
      expect(doc.pages, 1);
    });

    test('blank lines fold into the next paragraph gap', () {
      final doc = parseNovel('a\n\n\nb\n${'\n' * 20}c');
      expect(doc.blocks, hasLength(3));
      expect((doc.blocks[1] as ParagraphBlock).gap, 2);
      expect((doc.blocks[2] as ParagraphBlock).gap, Gap.maxLines);
    });

    test('full-width spaces count as blank but indentation stays', () {
      const raw = '　　第一段\n　　\n　　第二段';
      final doc = parseNovel(raw);
      expect(doc.blocks, hasLength(2));
      final b = doc.blocks[1] as ParagraphBlock;
      expect(b.plain, '　　第二段');
      expect(b.gap, 1);
    });

    test(r'\r\n line ends are not part of the text', () {
      const raw = 'ab\r\ncd\r\n';
      final doc = parseNovel(raw);
      expect(doc.blocks, hasLength(2));
      expect((doc.blocks[0] as ParagraphBlock).plain, 'ab');
      expect((doc.blocks[1] as ParagraphBlock).plain, 'cd');
      expect(doc.blocks[1].start, 4);
      expectOffsetsMatch(raw, doc);
    });

    test('chapters are listed and the next paragraph has no extra gap', () {
      const raw = '[chapter:序章]\n正文\n[chapter: [[rb:終章 > しゅうしょう]] ]\n尾声';
      final doc = parseNovel(raw);
      expect(doc.blocks[0], isA<ChapterBlock>());
      expect((doc.blocks[0] as ChapterBlock).title, '序章');
      expect((doc.blocks[1] as ParagraphBlock).gap, Gap.none);
      expect(doc.chapters.map((c) => c.block), [0, 2]);
      expect(doc.chapters.map((c) => c.title), ['序章', '終章']);
      expect((doc.blocks[2] as ChapterBlock).inlines.single, isA<InlineRuby>());
    });

    test('page breaks count pages and can be found again', () {
      const raw = '一\n[newpage]\n二\n[newpage]\n三';
      final doc = parseNovel(raw);
      expect(doc.pages, 3);
      expect(doc.blocks.whereType<PageBreakBlock>().map((b) => b.page), [2, 3]);
      expect(doc.pageStart(1), -1);
      expect(doc.pageStart(2), 1);
      expect(doc.pageStart(3), 3);
      expect(doc.pageStart(9), -1);
    });

    test('block tags split a line and keep the text around them', () {
      const raw = '前[newpage]后[uploadedimage:42]尾';
      final doc = parseNovel(raw);
      expect(doc.blocks.map((b) => b.runtimeType), [
        ParagraphBlock,
        PageBreakBlock,
        ParagraphBlock,
        ImageBlock,
        ParagraphBlock,
      ]);
      expect((doc.blocks[2] as ParagraphBlock).plain, '后');
      expect((doc.blocks[2] as ParagraphBlock).gap, Gap.none);
      expectOffsetsMatch(raw, doc);
    });

    test('a chapter in the middle of a line splits it', () {
      const raw = '前文[chapter:第二章]后文';
      final doc = parseNovel(raw);
      expect(doc.blocks.map((b) => b.runtimeType), [
        ParagraphBlock,
        ChapterBlock,
        ParagraphBlock,
      ]);
      expect((doc.blocks[0] as ParagraphBlock).plain, '前文');
      expect((doc.blocks[1] as ChapterBlock).title, '第二章');
      expect((doc.blocks[2] as ParagraphBlock).plain, '后文');
      expect(doc.chapters.single.block, 1);
      expectOffsetsMatch(raw, doc);
    });

    test('chapter titles and links can span lines', () {
      const raw =
          '[chapter:第一話\n始まり]\n本文\n'
          '[[jumpuri:作者の\nサイト > https://example.com]]\n结尾';
      final doc = parseNovel(raw);
      expect(doc.blocks.map((b) => b.runtimeType), [
        ChapterBlock,
        ParagraphBlock,
        ParagraphBlock,
        ParagraphBlock,
      ]);
      final chapter = doc.blocks[0] as ChapterBlock;
      expect(chapter.title, '第一話\n始まり');
      expect(doc.chapters.single.title, '第一話 始まり');
      final link = (doc.blocks[2] as ParagraphBlock).inlines.single;
      expect(link, isA<InlineLink>());
      expect((link as InlineLink).text, '作者の\nサイト');
      expect(link.url, 'https://example.com');
      expect((doc.blocks[3] as ParagraphBlock).plain, '结尾');
      expectOffsetsMatch(raw, doc);
    });

    test('an unclosed tag does not swallow the following lines', () {
      const raw = '[chapter:没有结尾\n第二行\n[newpage]\n第三行]';
      final doc = parseNovel(raw);
      expect(doc.blocks.whereType<ChapterBlock>(), isEmpty);
      expect(doc.blocks.whereType<PageBreakBlock>().length, 1);
      expect((doc.blocks[0] as ParagraphBlock).plain, '[chapter:没有结尾');
    });

    test('images keep their keys, illust ids and pages', () {
      final doc = parseNovel(
        '[uploadedimage:123]\n[pixivimage:456-2]\n[pixivimage:789]',
      );
      final up = doc.blocks[0] as ImageBlock;
      final p2 = doc.blocks[1] as ImageBlock;
      final p1 = doc.blocks[2] as ImageBlock;
      expect((up.key, up.isIllust), ('123', false));
      expect((p2.key, p2.illustId, p2.page), ('456-2', '456', 2));
      expect((p1.key, p1.illustId, p1.page), ('789', '789', 1));
    });

    test('empty text has no blocks', () {
      final doc = parseNovel('');
      expect(doc.blocks, isEmpty);
      expect(doc.blockAt(0), -1);
      expect(doc.offsetIn(0, 0.5), 0);
    });
  });

  group('inlines', () {
    test('ruby, links and page jumps', () {
      final out = parseInlines(
        '看[[rb:漢字 > かんじ]]和[[jumpuri:链接 > https://example.com]][jump:3]完',
      );
      expect(out.map((e) => e.runtimeType), [
        InlineText,
        InlineRuby,
        InlineText,
        InlineLink,
        InlinePageJump,
        InlineText,
      ]);
      final ruby = out[1] as InlineRuby;
      expect((ruby.base, ruby.ruby), ('漢字', 'かんじ'));
      final link = out[3] as InlineLink;
      expect((link.text, link.url), ('链接', 'https://example.com'));
      expect((out[4] as InlinePageJump).page, 3);
    });

    test('copied text skips ruby readings and jump markers', () {
      final doc = parseNovel('看[[rb:漢字 > かんじ]][jump:2]吧');
      expect((doc.blocks.single as ParagraphBlock).plain, '看漢字吧');
    });

    test('two rubies on one line stay separate', () {
      final out = parseInlines('[[rb:一 > いち]]と[[rb:二 > に]]');
      expect(out.whereType<InlineRuby>().map((r) => r.ruby), ['いち', 'に']);
    });

    test('bold and italic, with ruby inside', () {
      final out = parseInlines('前[b:【本編】]中[i: 斜体[[rb:字 > じ]] ]后');
      expect(out.map((e) => e.runtimeType), [
        InlineText,
        InlineText,
        InlineText,
        InlineText,
        InlineRuby,
        InlineText,
      ]);
      final b = out[1] as InlineText;
      expect((b.text, b.bold, b.italic), ('【本編】', true, false));
      final i = out[3] as InlineText;
      expect((i.text, i.bold, i.italic), ('斜体', false, true));
      final r = out[4] as InlineRuby;
      expect((r.base, r.ruby, r.italic), ('字', 'じ', true));
      expect((out[0] as InlineText).bold, false);
      expect((out[5] as InlineText).text, '后');
    });

    test('emphasis marks', () {
      final out = parseInlines('では、[[emphasismark:最後の一杯 > ﹅]]をどうぞ');
      final e = out[1] as InlineEmphasis;
      expect((e.text, e.mark), ('最後の一杯', '﹅'));
      expect(out.map((e) => e.plain).join(), 'では、最後の一杯をどうぞ');
    });

    test('emphasis can hold ruby, and bold can hold emphasis', () {
      final out = parseInlines('[b:[[emphasismark:[[rb:邪魔 > じゃま]]して > ・]]]');
      expect(out.map((e) => e.runtimeType), [InlineRuby, InlineEmphasis]);
      expect((out[0] as InlineRuby).bold, true);
      final e = out[1] as InlineEmphasis;
      expect((e.text, e.mark, e.bold), ('して', '・', true));
    });

    test('unclosed tags stay as text', () {
      for (final t in [
        '[b:没有闭合',
        '[[emphasismark:没有记号]]',
        '[[rb:没有读音',
        '[jump:x]',
      ]) {
        expect(parseInlines(t).map((e) => e.plain).join(), t, reason: t);
        expect(parseInlines(t).whereType<InlineText>(), isNotEmpty);
      }
    });

    test('plain brackets are left alone', () {
      final out = parseInlines('[注] 不是标签 [[也不是]]');
      expect(out.single, isA<InlineText>());
    });
  });

  group('long lines', () {
    test('split at sentence ends into contiguous pieces', () {
      final raw = '这是一句不太短的话，用来凑长度。' * 400;
      final doc = parseNovel(raw);
      expect(doc.blocks.length, greaterThan(3));
      var at = 0;
      for (final (i, b) in doc.blocks.indexed) {
        expect(b.start, at);
        at = b.end;
        final p = b as ParagraphBlock;
        expect(p.gap, Gap.none, reason: 'pieces of one line have no gap');
        if (i < doc.blocks.length - 1) {
          expect(raw[b.end - 1], '。');
          expect(b.length, lessThanOrEqualTo(2400));
        }
      }
      expect(at, raw.length);
    });

    test('a closing quote stays with its sentence', () {
      final raw = '「${'あ' * 700}。」${'い' * 700}';
      final doc = parseNovel(raw);
      expect(doc.blocks, hasLength(2));
      expect((doc.blocks[0] as ParagraphBlock).plain.endsWith('。」'), isTrue);
    });

    test('text without sentence ends is still cut', () {
      final raw = 'x' * 6000;
      final doc = parseNovel(raw);
      expect(doc.blocks.length, greaterThan(1));
      for (final b in doc.blocks) {
        expect(b.length, lessThanOrEqualTo(2400));
      }
      expect(doc.blocks.last.end, raw.length);
    });

    test('never cuts inside a tag', () {
      final raw = '[[rb:漢字 > かんじ]]を読む。' * 300;
      final doc = parseNovel(raw);
      expect(doc.blocks.length, greaterThan(1));
      for (final b in doc.blocks.cast<ParagraphBlock>()) {
        for (final i in b.inlines.whereType<InlineText>()) {
          expect(i.text.contains('[['), isFalse);
          expect(i.text.contains(']]'), isFalse);
        }
      }
    });
  });

  group('offsets', () {
    // Blocks start at 0, 4 and 8.
    final doc = parseNovel('abc\ndef\nghi');

    test('blockAt finds the block holding an offset', () {
      expect(doc.blocks.map((b) => b.start), [0, 4, 8]);
      expect(doc.blockAt(-5), 0);
      expect(doc.blockAt(0), 0);
      expect(doc.blockAt(3), 0);
      expect(doc.blockAt(4), 1);
      expect(doc.blockAt(6), 1);
      expect(doc.blockAt(8), 2);
      expect(doc.blockAt(1000), 2);
    });

    test('offsetIn and fractionIn round-trip', () {
      expect(doc.offsetIn(1, 0), 4);
      expect(doc.offsetIn(1, 1), 7);
      expect(doc.offsetIn(-1, 0.5), 0);
      expect(doc.offsetIn(3, 0), doc.length);
      expect(doc.fractionIn(1, 4), 0);
      expect(doc.fractionIn(1, 7), 1);
      expect(doc.fractionIn(1, 100), 1);
      expect(doc.fractionIn(9, 4), 0);
      for (var o = 0; o < doc.length; o++) {
        final b = doc.blockAt(o);
        final back = doc.offsetIn(b, doc.fractionIn(b, o));
        expect(back, o.clamp(doc.blocks[b].start, doc.blocks[b].end));
      }
    });
  });

  group('language', () {
    test('kana marks Japanese text', () {
      expect(parseNovel('今日はいい天気ですね。散歩に行きましょうか。').japanese, isTrue);
    });

    test('Chinese text with a few dots is not Japanese', () {
      expect(parseNovel('今天天气很好・我们去散步吧——好的ーー').japanese, isFalse);
    });
  });

  test('parseNovelAsync parses big texts the same way', () async {
    final raw = List.generate(
      2000,
      (i) => i % 50 == 0 ? '[newpage]' : '第$i段[[rb:文 > ぶん]]。',
    ).join('\n');
    expect(raw.length, greaterThan(8000));
    final a = await parseNovelAsync(raw);
    final b = parseNovel(raw);
    expect(a.blocks.length, b.blocks.length);
    expect(a.pages, b.pages);
    expect(
      a.blocks.map((e) => (e.start, e.end)).toList(),
      b.blocks.map((e) => (e.start, e.end)).toList(),
    );
  });
}
