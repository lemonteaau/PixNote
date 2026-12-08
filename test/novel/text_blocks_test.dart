import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixnote/novel/markup.dart';
import 'package:pixnote/novel/reader_settings.dart';
import 'package:pixnote/novel/text_blocks.dart';

BodyEnv env({
  bool ruby = true,
  void Function(int)? onPage,
  void Function(NovelBlock)? onLongPress,
}) {
  final look = ReaderLook(
    prefs: ReaderPrefs(ruby: ruby),
    palette: ReaderPalette.of(ReaderBg.auto, Brightness.light),
    japanese: true,
  );
  return BodyEnv(
    look: look,
    width: 300,
    dpr: 2,
    images: const {},
    illusts: const {},
    onImage: (_) {},
    onLink: (_) {},
    onPage: onPage ?? (_) {},
    onLongPress: onLongPress ?? (_) {},
  );
}

Widget host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 300, child: child),
    ),
  ),
);

ParagraphBlock paragraph(String raw) =>
    parseNovel(raw).blocks.single as ParagraphBlock;

void main() {
  testWidgets('ruby keeps the line height of plain text', (tester) async {
    final e = env();
    await tester.pumpWidget(
      host(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ParagraphView(
              key: const ValueKey('plain'),
              block: paragraph('漢字です'),
              env: e,
              first: true,
            ),
            ParagraphView(
              key: const ValueKey('ruby'),
              block: paragraph('[[rb:漢字 > かんじ]]です'),
              env: e,
              first: true,
            ),
          ],
        ),
      ),
    );
    expect(find.byType(RubyText), findsOneWidget);
    final plain = tester.getSize(find.byKey(const ValueKey('plain'))).height;
    final ruby = tester.getSize(find.byKey(const ValueKey('ruby'))).height;
    expect(ruby, closeTo(plain, 1));
  });

  testWidgets('ruby off shows the base text only', (tester) async {
    await tester.pumpWidget(
      host(
        ParagraphView(
          block: paragraph('[[rb:漢字 > かんじ]]です'),
          env: env(ruby: false),
        ),
      ),
    );
    expect(find.byType(RubyText), findsNothing);
    expect(find.text('漢字です', findRichText: true), findsOneWidget);
  });

  testWidgets('page jumps are tappable and paragraphs long-pressable', (
    tester,
  ) async {
    int? page;
    NovelBlock? pressed;
    final block = paragraph('[jump:2]');
    await tester.pumpWidget(
      host(
        ParagraphView(
          block: block,
          env: env(onPage: (p) => page = p, onLongPress: (b) => pressed = b),
          first: true,
        ),
      ),
    );
    final text = find.text('跳到第 2 页', findRichText: true);
    expect(text, findsOneWidget);
    // The line is wider than the words: tap on the first glyph.
    final box = tester.getRect(text);
    await tester.tapAt(Offset(box.left + 8, box.center.dy));
    expect(page, 2);
    await tester.longPress(text);
    expect(pressed, same(block));
  });

  testWidgets('every block type builds', (tester) async {
    final doc = parseNovel(
      '[chapter:第一章]\n正文\n[newpage]\n[uploadedimage:1]\n结尾',
    );
    final e = env();
    await tester.pumpWidget(
      host(
        SingleChildScrollView(
          child: Column(
            children: [
              for (final (i, b) in doc.blocks.indexed)
                buildBlock(e, b, first: i == 0),
              BodySkeleton(look: e.look),
            ],
          ),
        ),
      ),
    );
    expect(find.text('第一章', findRichText: true), findsOneWidget);
    expect(find.byType(PageBreakView), findsOneWidget);
    expect(find.byType(InlineImageView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
