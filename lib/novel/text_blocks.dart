import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app/motion.dart';
import '../image/pixiv_image.dart';
import 'markup.dart';
import 'reader_settings.dart';
import '../l10n/l10n.dart';

/// What every body block needs to draw itself. One instance per page build;
/// blocks are built lazily from it by the page's slivers.
class BodyEnv {
  const BodyEnv({
    required this.look,
    required this.width,
    required this.dpr,
    required this.images,
    required this.illusts,
    required this.onImage,
    required this.onLink,
    required this.onPage,
    required this.onLongPress,
  });

  final ReaderLook look;

  /// Width of the text column.
  final double width;
  final double dpr;

  /// `[uploadedimage:]` and `[pixivimage:]` URLs from [NovelText].
  final Map<String, String> images;
  final Map<String, String> illusts;

  final void Function(String url) onImage;
  final void Function(String url) onLink;
  final void Function(int page) onPage;
  final void Function(NovelBlock block) onLongPress;

  String? urlFor(ImageBlock b) => b.isIllust
      ? (illusts[b.key] ?? (b.page == 1 ? illusts[b.illustId] : null))
      : images[b.key];

  /// Inline images get a fixed box (the picture is fitted inside), so the
  /// page never shifts when one finishes loading.
  double get imageHeight => math.min(width, 520.0).roundToDouble();
}

/// The widget for [block]. [first] drops the spacing above the first block.
Widget buildBlock(BodyEnv env, NovelBlock block, {bool first = false}) =>
    switch (block) {
      ParagraphBlock b => ParagraphView(block: b, env: env, first: first),
      ChapterBlock b => ChapterTitleView(block: b, env: env, first: first),
      PageBreakBlock b => PageBreakView(block: b, env: env),
      ImageBlock b => InlineImageView(block: b, env: env),
    };

/// Space above a paragraph: about half a line normally (§12); the author's
/// blank lines add half a line each.
double gapAbove(int gap, ReaderLook look) => switch (gap) {
  Gap.none => 0,
  Gap.normal => look.paragraphGap,
  _ => look.paragraphGap + gap * look.linePx * 0.5,
};

// ------------------------------------------------------------- paragraph

class ParagraphView extends StatelessWidget {
  const ParagraphView({
    super.key,
    required this.block,
    required this.env,
    this.first = false,
  });

  final ParagraphBlock block;
  final BodyEnv env;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final look = env.look;
    final tappable = block.inlines.any(
      (e) => e is InlineLink || e is InlinePageJump,
    );
    final Widget text = tappable
        ? _TappableText(inlines: block.inlines, env: env)
        : Text.rich(
            TextSpan(children: inlineSpans(block.inlines, env, null)),
            style: look.body,
            strutStyle: look.strut,
            textAlign: textAlignFor(block.inlines),
            textScaler: TextScaler.noScaling,
          );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => env.onLongPress(block),
      child: Padding(
        padding: EdgeInsets.only(top: first ? 0 : gapAbove(block.gap, look)),
        child: text,
      ),
    );
  }
}

/// Spans for [inlines]. Links and page jumps get tap recognizers, which are
/// added to [recognizers] so their owner can dispose them.
List<InlineSpan> inlineSpans(
  List<NovelInline> inlines,
  BodyEnv env,
  List<GestureRecognizer>? recognizers,
) {
  final look = env.look;
  TapGestureRecognizer tap(VoidCallback onTap) {
    final r = TapGestureRecognizer()..onTap = onTap;
    recognizers?.add(r);
    return r;
  }

  TextStyle? face(bool bold, bool italic) => bold || italic
      ? TextStyle(
          fontWeight: bold ? look.boldWeight : null,
          fontStyle: italic ? FontStyle.italic : null,
        )
      : null;

  return [
    for (final e in inlines)
      switch (e) {
        InlineText(:final text, :final bold, :final italic) => TextSpan(
          text: text,
          style: face(bold, italic),
        ),
        InlineRuby(:final base, :final ruby, :final bold, :final italic) =>
          look.prefs.ruby && ruby.isNotEmpty
              ? WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: RubyText(
                    base: base,
                    ruby: ruby,
                    style: look.body.merge(face(bold, italic)),
                    rubyStyle: look.ruby,
                  ),
                )
              : TextSpan(text: base, style: face(bold, italic)),
        InlineLink(:final text, :final url, :final bold, :final italic) =>
          TextSpan(
            text: text,
            style: look.link.merge(face(bold, italic)),
            recognizer: recognizers == null ? null : tap(() => env.onLink(url)),
          ),
        InlinePageJump(:final page) => TextSpan(
          text: l10n.jumpToPage(page),
          style: look.link,
          recognizer: recognizers == null ? null : tap(() => env.onPage(page)),
        ),
        // One box per character, so the run still wraps like text.
        InlineEmphasis(:final text, :final mark, :final bold, :final italic) =>
          TextSpan(
            children: [
              for (final ch in text.characters)
                ch.trim().isEmpty
                    ? TextSpan(text: ch, style: face(bold, italic))
                    : WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: RubyText(
                          base: ch,
                          ruby: mark,
                          style: look.body.merge(face(bold, italic)),
                          rubyStyle: look.emphasisMark,
                          lift: 0.14,
                        ),
                      ),
            ],
          ),
      },
  ];
}

class _TappableText extends StatefulWidget {
  const _TappableText({required this.inlines, required this.env});
  final List<NovelInline> inlines;
  final BodyEnv env;

  @override
  State<_TappableText> createState() => _TappableTextState();
}

class _TappableTextState extends State<_TappableText> {
  final _recognizers = <GestureRecognizer>[];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final look = widget.env.look;
    return Text.rich(
      TextSpan(children: inlineSpans(widget.inlines, widget.env, _recognizers)),
      style: look.body,
      strutStyle: look.strut,
      textAlign: textAlignFor(widget.inlines),
      textScaler: TextScaler.noScaling,
    );
  }
}

final _cjk = RegExp(r'[\u3000-\u30ff\u3400-\u9fff\uf900-\ufaff\uff00-\uffef]');

/// Justified only without Chinese or Japanese. Flutter justifies by
/// widening the gaps between words, and in CJK text it finds only a few of
/// them, so a line short by one character opened up a few wide holes
/// (先　生　「いやいや、これ　以　上). Left-aligned, the edge is ragged by
/// at most about a character.
TextAlign textAlignFor(List<NovelInline> inlines) {
  for (final e in inlines) {
    if (_cjk.hasMatch(e.plain)) return TextAlign.start;
  }
  return TextAlign.justify;
}

// ------------------------------------------------------------------ ruby

/// Base text with furigana above it. The box is exactly one body line high,
/// so lines with ruby keep the same rhythm; the furigana is painted into
/// the leading above the line.
class RubyText extends LeafRenderObjectWidget {
  const RubyText({
    super.key,
    required this.base,
    required this.ruby,
    required this.style,
    required this.rubyStyle,
    this.lift = 0,
  });

  final String base;
  final String ruby;
  final TextStyle style;
  final TextStyle rubyStyle;

  /// How much higher than furigana to draw [ruby], as a fraction of the
  /// base font size. Emphasis-mark glyphs sit low in their box.
  final double lift;

  @override
  RenderRuby createRenderObject(BuildContext context) => RenderRuby(
    base: base,
    ruby: ruby,
    style: style,
    rubyStyle: rubyStyle,
    lift: lift,
  );

  @override
  void updateRenderObject(BuildContext context, RenderRuby renderObject) {
    renderObject.update(
      base: base,
      ruby: ruby,
      style: style,
      rubyStyle: rubyStyle,
      lift: lift,
    );
  }
}

class RenderRuby extends RenderBox {
  RenderRuby({
    required String base,
    required String ruby,
    required TextStyle style,
    required TextStyle rubyStyle,
    double lift = 0,
  }) {
    update(
      base: base,
      ruby: ruby,
      style: style,
      rubyStyle: rubyStyle,
      lift: lift,
    );
  }

  final _base = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  );
  final _ruby = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  );
  double _fontSize = 14;
  double _lift = 0;

  void update({
    required String base,
    required String ruby,
    required TextStyle style,
    required TextStyle rubyStyle,
    double lift = 0,
  }) {
    if (lift != _lift) {
      _lift = lift;
      markNeedsPaint();
    }
    final b = TextSpan(text: base, style: style);
    final r = TextSpan(text: ruby, style: rubyStyle);
    final changed = _base.text != b || _ruby.text != r;
    if (!changed) return;
    _base.text = b;
    _ruby.text = r;
    _fontSize = style.fontSize ?? 14;
    markNeedsLayout();
  }

  void _layoutText(double maxWidth) {
    _base.layout(maxWidth: maxWidth.isFinite ? maxWidth : double.infinity);
    _ruby.layout();
  }

  Size _sizeFor(BoxConstraints c) {
    _layoutText(c.maxWidth);
    return c.constrain(Size(math.max(_base.width, _ruby.width), _base.height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeFor(constraints);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    _layoutText(constraints.maxWidth);
    return _base.computeDistanceToActualBaseline(baseline);
  }

  @override
  void performLayout() {
    size = _sizeFor(constraints);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _base.computeDistanceToActualBaseline(baseline);

  @override
  double computeMinIntrinsicWidth(double height) {
    _layoutText(double.infinity);
    return math.max(_base.width, _ruby.width);
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) {
    _layoutText(width);
    return _base.height;
  }

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    final w = size.width;
    _base.paint(context.canvas, offset + Offset((w - _base.width) / 2, 0));
    // Glyphs sit in the middle of the line box (even leading); the
    // furigana's bottom just touches their top.
    final glyphTop = (_base.preferredLineHeight - _fontSize) / 2;
    final y = glyphTop - _ruby.height + _fontSize * (0.06 - _lift);
    _ruby.paint(context.canvas, offset + Offset((w - _ruby.width) / 2, y));
  }

  @override
  void dispose() {
    _base.dispose();
    _ruby.dispose();
    super.dispose();
  }
}

// --------------------------------------------------------- other blocks

class ChapterTitleView extends StatelessWidget {
  const ChapterTitleView({
    super.key,
    required this.block,
    required this.env,
    this.first = false,
  });

  final ChapterBlock block;
  final BodyEnv env;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final look = env.look;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => env.onLongPress(block),
      child: Padding(
        padding: EdgeInsets.only(
          top: first ? 0 : look.linePx * 1.4,
          bottom: look.linePx * 0.5,
        ),
        child: Text(
          block.title,
          style: look.chapter,
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }
}

/// `[newpage]`: a short hairline each side of the page number.
class PageBreakView extends StatelessWidget {
  const PageBreakView({super.key, required this.block, required this.env});
  final PageBreakBlock block;
  final BodyEnv env;

  @override
  Widget build(BuildContext context) {
    final p = env.look.palette;
    Widget rule() => Container(width: 40, height: 0.5, color: p.text(3));
    return SizedBox(
      height: env.look.linePx * 2.6,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            rule(),
            const SizedBox(width: 12),
            Text(
              '${block.page}',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12,
                color: p.text(2),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 12),
            rule(),
          ],
        ),
      ),
    );
  }
}

class InlineImageView extends StatelessWidget {
  const InlineImageView({super.key, required this.block, required this.env});
  final ImageBlock block;
  final BodyEnv env;

  @override
  Widget build(BuildContext context) {
    final look = env.look;
    final url = env.urlFor(block);
    final p = look.palette;
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        color: p.skeleton,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    Widget child;
    if (url == null) {
      child = Stack(
        fit: StackFit.expand,
        children: [
          placeholder,
          Center(
            child: Text(
              l10n.illustration,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: 13, color: p.text(2)),
            ),
          ),
        ],
      );
    } else {
      child = GestureDetector(
        onTap: () => env.onImage(url),
        child: Image(
          image: pixivImage(url, logicalWidth: env.width, dpr: env.dpr),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          frameBuilder: (context, child, frame, sync) {
            if (sync) return child;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (frame == null) placeholder,
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: Motion.imageFadeIn,
                  curve: Curves.easeOut,
                  child: child,
                ),
              ],
            );
          },
          errorBuilder: (context, error, stack) => Stack(
            fit: StackFit.expand,
            children: [
              placeholder,
              Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 22,
                  color: p.text(3),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(vertical: look.linePx * 0.6),
      child: SizedBox(
        height: env.imageHeight,
        width: double.infinity,
        child: child,
      ),
    );
  }
}

/// Grey bars in the rhythm of the text while it loads (no spinner, §4).
class BodySkeleton extends StatelessWidget {
  const BodySkeleton({super.key, required this.look, this.lines = 10});
  final ReaderLook look;
  final int lines;

  static const _widths = [1.0, 0.94, 0.98, 0.62, 1.0, 0.9, 0.97, 0.45];

  @override
  Widget build(BuildContext context) {
    final bar = look.prefs.fontSize * 0.8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines; i++)
          SizedBox(
            height: look.linePx + (i % 4 == 3 ? look.paragraphGap : 0),
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.only(top: (look.linePx - bar) / 2),
                child: FractionallySizedBox(
                  widthFactor: _widths[i % _widths.length],
                  child: Container(
                    height: bar,
                    decoration: BoxDecoration(
                      color: look.palette.skeleton,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
