import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import '../novel/progress.dart';
import '../state/bookmarks.dart';
import '../novel/books.dart';
import '../state/settings.dart';
import '../widgets/format.dart';
import '../widgets/heart.dart';
import '../l10n/l10n.dart';

/// Image height / width, clamped to [0.75, 1.5] (§4). Out-of-range works
/// are cropped from the top.
double cardAspect(Illust i) => i.aspect.clamp(0.75, 1.5);

/// Base for both card kinds: no pressed state (the transition starting is the
/// feedback, §0-2), dark overlay on desktop hover (§4 点按).
class _CardShell extends StatefulWidget {
  const _CardShell({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.radius = Sizes.cardRadius,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double radius;

  @override
  State<_CardShell> createState() => _CardShellState();
}

class _CardShellState extends State<_CardShell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (r) => r
                    ..onTap = widget.onTap
                    ..onSecondaryTap = widget.onLongPress,
                ),
            if (widget.onLongPress != null)
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    // 0.4 s instead of Flutter's 0.5 s (§2.3).
                    () =>
                        LongPressGestureRecognizer(duration: Motion.longPress),
                    (r) => r..onLongPress = widget.onLongPress,
                  ),
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.radius),
            child: ColoredBox(
              color: Palette.card(context),
              child: Stack(
                children: [
                  widget.child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _hover ? 1 : 0,
                        duration: Motion.hover,
                        child: const ColoredBox(color: Color(0x33000000)),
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
}

class IllustCard extends StatelessWidget {
  const IllustCard({
    super.key,
    required this.illust,
    required this.heroTag,
    required this.onTap,
    this.onLongPress,
    this.compact = false,
  });

  final Illust illust;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Related works in a narrow column: smaller text.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final i = illust;
    return _CardShell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1 / cardAspect(i),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  curve: Motion.openDetailCurve,
                  reverseCurve: Motion.closeDetailCurve.flipped,
                  createRectTween: (a, b) => RectTween(begin: a, end: b),
                  child: NetImage(
                    thumbImage(i.thumb),
                    alignment: Alignment.topCenter,
                  ),
                ),
                Positioned(top: 6, right: 6, child: _badges(i)),
                if (i.isR18)
                  _RatingPill(
                    x: i.xRestrict,
                    mode: Settings.instance.illustR18Badge,
                  ),
              ],
            ),
          ),
          ValueListenableBuilder<CardText>(
            valueListenable: Settings.instance.illustCardText,
            builder: (context, text, _) => text == CardText.none
                ? const SizedBox.shrink()
                : _CardText(
                    title: text == CardText.noTitle ? '' : i.title,
                    author: i.author,
                    bookmarks: i.totalBookmarks,
                    bookmarked: Toggles.instance.illust(i.id, i.isBookmarked),
                    compact: compact,
                    tight: text == CardText.noTitle,
                  ),
          ),
        ],
      ),
    );
  }

  /// Height of the text under an illustration card's picture, for working
  /// out where a card sits before it is laid out.
  static double textHeight(CardText t) => switch (t) {
    CardText.all => Sizes.cardTextHeight,
    // Top padding, the 17 pt author row, bottom padding.
    CardText.noTitle => 8.5 + 17 + 10,
    CardText.none => 0,
  };

  Widget _badges(Illust i) {
    final pills = <Widget>[
      if (i.isAi) const _Pill('AI'),
      if (i.isUgoira) _Pill(l10n.ugoira),
      if (i.pageCount > 1) _Pill('${i.pageCount}', icon: Icons.filter_none),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var k = 0; k < pills.length; k++) ...[
          if (k > 0) const SizedBox(width: 4),
          pills[k],
        ],
      ],
    );
  }
}

/// The red rating pill in a card's top-left corner, as Settings → 卡片上的
/// 分级角标 allows. Sits directly in the cover's Stack.
class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.x, required this.mode});
  final int x;
  final ValueListenable<R18Badge> mode;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<R18Badge>(
    valueListenable: mode,
    builder: (context, m, _) {
      final label = m.label(x);
      return Positioned(
        top: 6,
        left: 6,
        child: label == null
            ? const SizedBox.shrink()
            : _Pill(label, red: true),
      );
    },
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.icon, this.red = false});

  final String text;
  final IconData? icon;
  final bool red;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: red
            ? const Color(0xE6FF3B30)
            : Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: Colors.white),
            const SizedBox(width: 2),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              height: 1.2,
              fontFeatures: tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardText extends StatelessWidget {
  const _CardText({
    required this.title,
    required this.author,
    required this.bookmarks,
    required this.bookmarked,
    this.meta,
    this.compact = false,
    this.tight = false,
  });

  final String title;
  final Author author;
  final int? bookmarks;
  final ValueNotifier<bool> bookmarked;
  final String? meta;
  final bool compact;

  /// Only the author row: no gap above it where the title would be.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Measured against Xiaohongshu's feed on an iPhone Air (2026-12-06):
      // 14 pt titles on a 21 pt line, 12 pt author, 13 pt count.
      padding: const EdgeInsets.fromLTRB(10, 8.5, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 13 : 14,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: Palette.text(context, 0),
              ),
            ),
          if (meta != null) ...[
            const SizedBox(height: 3),
            Text(
              meta!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Palette.text(context, 2),
                fontFeatures: tabular,
              ),
            ),
          ],
          if (!tight) const SizedBox(height: 8.5),
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 17,
                  height: 17,
                  child: author.avatar.isEmpty
                      ? ColoredBox(color: Palette.skeletonOf(context))
                      : NetImage(thumbImage(author.avatar)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  author.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.text(context, 1),
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: bookmarked,
                builder: (context, on, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CardHeart(
                      filled: on,
                      color: on ? Palette.accent : Palette.text(context, 2),
                    ),
                    if (bookmarks != null) ...[
                      const SizedBox(width: 3),
                      Text(
                        compactCount(bookmarks),
                        style: TextStyle(
                          fontSize: 13,
                          // Xiaohongshu's digits are PingFang's, a shade
                          // heavier than SF Regular.
                          fontWeight: FontWeight.w500,
                          color: Palette.text(context, 1),
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Soft colours for novels without their own cover (§12), with matching
/// dark-mode tones. Picked stably from the novel id.
const _textCardLight = [
  Color(0xFFFFF1E6),
  Color(0xFFFDE2E4),
  Color(0xFFE2ECE9),
  Color(0xFFDFE7FD),
  Color(0xFFF0EFEB),
  Color(0xFFE8E0F5),
  Color(0xFFFFF5CC),
  Color(0xFFDDF1F7),
  Color(0xFFEAF4D3),
];
const _textCardDark = [
  Color(0xFF3A2C22),
  Color(0xFF3A2528),
  Color(0xFF223330),
  Color(0xFF242C42),
  Color(0xFF302F2B),
  Color(0xFF2E2638),
  Color(0xFF38331C),
  Color(0xFF1F3238),
  Color(0xFF2B3520),
];

Color textCardColor(BuildContext context, int id) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final list = dark ? _textCardDark : _textCardLight;
  return list[id % list.length];
}

/// Cover cards are 0.7 wide : 1 high; text cards 3 : 4 (§12).
double novelAspect(Novel n) => n.hasDefaultCover ? 4 / 3 : 1 / 0.7;

class NovelCard extends StatelessWidget {
  const NovelCard({
    super.key,
    required this.novel,
    required this.heroTag,
    required this.onTap,
    this.onLongPress,
  });

  final Novel novel;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final n = novel;
    final meta = '${wordCount(n.textLength)} · ${readingMinutes(n.minutes)}';
    return _CardShell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1 / novelAspect(n),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: heroTag,
                  curve: Motion.openDetailCurve,
                  reverseCurve: Motion.closeDetailCurve.flipped,
                  createRectTween: (a, b) => RectTween(begin: a, end: b),
                  child: NovelCover(novel: n),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (n.isAi) const _Pill('AI'),
                      if (n.seriesId != null) ...[
                        const SizedBox(width: 4),
                        _Pill(l10n.serialized),
                      ] else
                        ListenableBuilder(
                          listenable: BookStore.instance,
                          builder: (context, _) =>
                              BookStore.instance.bookOf(n.id) == null
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: _Pill(l10n.bookPill),
                                ),
                        ),
                    ],
                  ),
                ),
                if (n.xRestrict >= 1)
                  _RatingPill(
                    x: n.xRestrict,
                    mode: Settings.instance.novelR18Badge,
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _ReadBar(novelId: n.id),
                ),
              ],
            ),
          ),
          _CardText(
            title: n.hasDefaultCover ? '' : n.title,
            meta: meta,
            author: n.author,
            bookmarks: n.totalBookmarks,
            bookmarked: Toggles.instance.novel(n.id, n.isBookmarked),
          ),
        ],
      ),
    );
  }
}

/// The cover image, or the text card when the novel has the stock cover.
/// Used on the card and on the reading page header (same Hero child).
class NovelCover extends StatelessWidget {
  const NovelCover({super.key, required this.novel, this.large = false});

  final Novel novel;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final n = novel;
    if (!n.hasDefaultCover) {
      return NetImage(thumbImage(n.cover), alignment: Alignment.topCenter);
    }
    final caption = plainText(n.caption);
    return ColoredBox(
      color: textCardColor(context, n.id),
      child: LayoutBuilder(
        builder: (context, c) {
          final scale = (c.maxWidth / 180).clamp(0.6, 2.4);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14 * scale,
              16 * scale,
              14 * scale,
              12 * scale,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.title,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18 * scale,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Palette.text(context, 0),
                  ),
                ),
                SizedBox(height: 8 * scale),
                if (caption.isNotEmpty)
                  Expanded(
                    child: Text(
                      caption,
                      overflow: TextOverflow.fade,
                      style: TextStyle(
                        fontSize: 12 * scale,
                        height: 1.5,
                        color: Palette.text(context, 1),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Novel rows side by side on wide windows: one on phones, two from about
/// 840 wide, three from 1260.
int novelRowColumnsFor(double width) => (width / 420).floor().clamp(1, 3);

const _rowPadding = EdgeInsets.fromLTRB(
  Sizes.pageMargin,
  14,
  Sizes.pageMargin,
  14,
);
const _rowCoverWidth = 72.0;
const _rowCoverHeight = 100.0;

/// A novel in a novel-only list: a small cover on the left, and beside it
/// the title, author, caption, tags and counts. Covers carry little of a
/// novel, so the row gives the words the room instead.
class NovelRow extends StatelessWidget {
  const NovelRow({
    super.key,
    required this.novel,
    required this.heroTag,
    required this.onTap,
    this.onLongPress,
  });

  final Novel novel;
  final String heroTag;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final n = novel;
    final caption = plainText(n.caption).replaceAll(RegExp(r'\s+'), ' ');
    final tags = [
      for (final t in n.tags)
        if (t.name.isNotEmpty) '#${t.name}',
    ].join('  ');
    final meta = '${wordCount(n.textLength)} · ${readingMinutes(n.minutes)}';
    final secondary = Palette.text(context, 2);
    return _CardShell(
      onTap: onTap,
      onLongPress: onLongPress,
      radius: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Palette.divider(context), width: 0.5),
          ),
        ),
        child: Padding(
          padding: _rowPadding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Sizes.cardRadius),
                child: SizedBox(
                  width: _rowCoverWidth,
                  height: _rowCoverHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: heroTag,
                        curve: Motion.openDetailCurve,
                        reverseCurve: Motion.closeDetailCurve.flipped,
                        createRectTween: (a, b) => RectTween(begin: a, end: b),
                        child: n.hasDefaultCover
                            ? _RowTextCover(novel: n)
                            : NovelCover(novel: n),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _ReadBar(novelId: n.id),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      n.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: Palette.text(context, 0),
                      ),
                    ),
                    const SizedBox(height: 5),
                    _RowAuthor(author: n.author),
                    if (caption.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Palette.text(context, 1),
                        ),
                      ),
                    ],
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        tags,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: secondary),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ..._badges(n),
                        Expanded(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: secondary,
                              fontFeatures: tabular,
                            ),
                          ),
                        ),
                        _RowBookmarks(novel: n),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _badges(Novel n) => [
    if (n.xRestrict >= 1)
      ValueListenableBuilder<R18Badge>(
        valueListenable: Settings.instance.novelR18Badge,
        builder: (context, m, _) {
          final label = m.label(n.xRestrict);
          return label == null
              ? const SizedBox.shrink()
              : _RowBadge(label, red: true);
        },
      ),
    if (n.isAi) const _RowBadge('AI'),
    if (n.seriesId != null)
      _RowBadge(l10n.serialized)
    else
      ListenableBuilder(
        listenable: BookStore.instance,
        builder: (context, _) => BookStore.instance.bookOf(n.id) == null
            ? const SizedBox.shrink()
            : _RowBadge(l10n.bookPill),
      ),
  ];
}

/// A novel with pixiv's stock cover: its colour, and a page mark.
class _RowTextCover extends StatelessWidget {
  const _RowTextCover({required this.novel});
  final Novel novel;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: textCardColor(context, novel.id),
    child: Center(
      child: Icon(
        Icons.notes_rounded,
        size: 26,
        color: Palette.text(context, 3),
      ),
    ),
  );
}

class _RowAuthor extends StatelessWidget {
  const _RowAuthor({required this.author});
  final Author author;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipOval(
        child: SizedBox(
          width: 16,
          height: 16,
          child: author.avatar.isEmpty
              ? ColoredBox(color: Palette.skeletonOf(context))
              : NetImage(thumbImage(author.avatar)),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          author.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: Palette.text(context, 1)),
        ),
      ),
    ],
  );
}

class _RowBookmarks extends StatelessWidget {
  const _RowBookmarks({required this.novel});
  final Novel novel;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: Toggles.instance.novel(novel.id, novel.isBookmarked),
    builder: (context, on, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CardHeart(
          filled: on,
          color: on ? Palette.accent : Palette.text(context, 2),
        ),
        if (novel.totalBookmarks != null) ...[
          const SizedBox(width: 3),
          Text(
            compactCount(novel.totalBookmarks),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Palette.text(context, 1),
              fontFeatures: tabular,
            ),
          ),
        ],
      ],
    ),
  );
}

/// R-18 / AI / 连载 in a row's count line.
class _RowBadge extends StatelessWidget {
  const _RowBadge(this.text, {this.red = false});
  final String text;
  final bool red;

  @override
  Widget build(BuildContext context) {
    final color = red ? const Color(0xFFFF3B30) : Palette.text(context, 2);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: color.withValues(alpha: 0.6), width: 0.6),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// A [NovelRow] before the first page arrives.
class SkeletonNovelRow extends StatelessWidget {
  const SkeletonNovelRow({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Palette.skeletonOf(context);
    Widget bar(double factor, double height) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: factor,
      child: Container(height: height, color: c),
    );
    return ColoredBox(
      color: Palette.card(context),
      child: Padding(
        padding: _rowPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Sizes.cardRadius),
              child: Container(
                width: _rowCoverWidth,
                height: _rowCoverHeight,
                color: c,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 3),
                  bar(0.7, 13),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ClipOval(
                        child: Container(width: 16, height: 16, color: c),
                      ),
                      const SizedBox(width: 6),
                      Container(width: 56, height: 9, color: c),
                    ],
                  ),
                  const SizedBox(height: 11),
                  bar(1, 10),
                  const SizedBox(height: 8),
                  bar(0.8, 10),
                  const SizedBox(height: 14),
                  bar(0.4, 9),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadBar extends StatelessWidget {
  const _ReadBar({required this.novelId});
  final int novelId;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ReadingProgress?>(
      valueListenable: NovelProgressStore.instance.of(novelId),
      builder: (context, p, _) {
        if (p == null || p.percent <= 0.01) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: p.percent.clamp(0.0, 1.0),
            child: Container(height: 2.5, color: Palette.accent),
          ),
        );
      },
    );
  }
}

/// Grey card of the same shape as a real one: the first screen shows these
/// instead of a spinner (§4 加载).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, required this.aspect});
  final double aspect;

  @override
  Widget build(BuildContext context) {
    final c = Palette.skeletonOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Sizes.cardRadius),
      child: ColoredBox(
        color: Palette.card(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1 / aspect,
              child: ColoredBox(color: c),
            ),
            Padding(
              // Two title lines and the author row where _CardText puts
              // them: 11 pt bars centred on 21 pt lines.
              padding: const EdgeInsets.fromLTRB(10, 13.5, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(height: 11, color: c),
                  const SizedBox(height: 10),
                  FractionallySizedBox(
                    widthFactor: 0.6,
                    child: Container(height: 11, color: c),
                  ),
                  const SizedBox(height: 13.5),
                  Row(
                    children: [
                      ClipOval(
                        child: Container(width: 17, height: 17, color: c),
                      ),
                      const SizedBox(width: 6),
                      Container(width: 48, height: 9, color: c),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
