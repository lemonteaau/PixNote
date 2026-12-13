import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app/motion.dart';
import '../app/theme.dart';
import '../detail/illust_page.dart' show FollowButton;
import '../feed/cards.dart';
import '../image/pixiv_image.dart';
import '../widgets/format.dart';
import '../widgets/heart.dart';
import 'books.dart';
import 'reader_settings.dart';
import '../l10n/l10n.dart';
import 'settings_sheet.dart' show Pressable;

/// The top of the reading page (§12): cover, title, author, stats, tags,
/// caption, series and the 继续阅读 chip. Everything comes from the
/// [Novel] the card passed in, so it draws on the first frame.
class NovelHeader extends StatelessWidget {
  const NovelHeader({
    super.key,
    required this.novel,
    required this.palette,
    required this.appTheme,
    required this.width,
    required this.topPadding,
    required this.showStats,
    required this.signedIn,
    required this.onAuthor,
    required this.onTag,
    this.heroTag,
    this.heroEnabled,
    this.resume,
    this.book,
    this.onBook,
    this.onSeries,
  });

  final Novel novel;
  final ReaderPalette palette;

  /// The app's theme: the cover is drawn with it, like the card and the
  /// Hero shuttle, even when the reader uses another background.
  final ThemeData appTheme;

  /// Width of the text column.
  final double width;
  final double topPadding;

  /// False until a later chapter's detail has loaded (counts unknown).
  final bool showStats;
  final bool signedIn;
  final VoidCallback onAuthor;
  final void Function(String tag) onTag;

  /// Set for the novel the card opened: its cover flies in from the card.
  final String? heroTag;
  final ValueListenable<bool>? heroEnabled;

  /// The 继续阅读 chip, when there is saved progress.
  final Widget? resume;

  /// The book the user put this novel in, and opening it.
  final NovelBook? book;
  final VoidCallback? onBook;

  /// Opens the series' chapter list from the series bar.
  final VoidCallback? onSeries;

  @override
  Widget build(BuildContext context) {
    final n = novel;
    final p = palette;
    final coverW = _coverWidth(width);
    final coverH = (coverW * novelAspect(n)).roundToDouble();

    Widget cover = Theme(
      data: appTheme,
      child: NovelCover(novel: n),
    );
    if (heroTag != null) {
      final hero = Hero(
        tag: heroTag!,
        curve: Motion.openDetailCurve,
        reverseCurve: Motion.closeDetailCurve.flipped,
        createRectTween: (a, b) => RectTween(begin: a, end: b),
        child: cover,
      );
      cover = heroEnabled == null
          ? hero
          : ValueListenableBuilder<bool>(
              valueListenable: heroEnabled!,
              child: hero,
              builder: (context, on, child) =>
                  HeroMode(enabled: on, child: child!),
            );
    }

    final stats = [
      if (n.textLength > 0) wordCount(n.textLength),
      if (n.textLength > 0 || n.readingTime != null) readingMinutes(n.minutes),
      if (n.totalBookmarks != null && n.totalBookmarks! > 0)
        l10n.bookmarksCount(compactCount(n.totalBookmarks)),
      if (n.totalView != null && n.totalView! > 0)
        l10n.views(compactCount(n.totalView)),
      if (n.createDate.millisecondsSinceEpoch > 0) shortDate(n.createDate),
    ].join(' · ');
    final caption = plainText(n.caption);
    final badges = [
      if (n.xRestrict >= 2) 'R-18G' else if (n.xRestrict == 1) 'R-18',
      if (n.isOriginal) l10n.original,
      if (n.isAi) l10n.aiGenerated,
    ];

    return Padding(
      padding: EdgeInsets.only(top: topPadding + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: coverW,
              height: coverH,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Sizes.cardRadius),
                child: cover,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            n.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: p.text(0),
            ),
          ),
          const SizedBox(height: 12),
          _AuthorLine(
            author: n.author,
            palette: p,
            signedIn: signedIn,
            onTap: onAuthor,
          ),
          const SizedBox(height: 10),
          AnimatedOpacity(
            opacity: showStats && stats.isNotEmpty ? 1 : 0,
            duration: Motion.imageFadeIn,
            child: Text(
              stats.isEmpty ? ' ' : stats,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: p.text(2),
                fontFeatures: tabular,
              ),
            ),
          ),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [for (final b in badges) _Badge(b, palette: p)],
            ),
          ],
          if (n.tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                for (final t in n.tags)
                  Pressable(
                    onTap: () => onTag(t.name),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '#${t.name}',
                            style: TextStyle(fontSize: 14.5, color: p.link),
                          ),
                          if (t.translatedName != null &&
                              t.translatedName!.isNotEmpty)
                            TextSpan(
                              text: ' ${t.translatedName}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.text(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (caption.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Caption(text: caption, palette: p),
          ],
          if (book case final b?) ...[
            const SizedBox(height: 14),
            Pressable(
              onTap: onBook,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 16, color: p.text(1)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.bookLabel(b.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.text(1)),
                      ),
                    ),
                    Text(
                      l10n.chapterOf(b.indexOf(n.id) + 1, b.chapters.length),
                      style: TextStyle(
                        fontSize: 12,
                        color: p.text(2),
                        fontFeatures: tabular,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: p.text(3),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (n.seriesTitle != null && n.seriesTitle!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Pressable(
              onTap: n.seriesId == null ? null : onSeries,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.collections_bookmark_outlined,
                      size: 16,
                      color: p.text(1),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.seriesLabel(n.seriesTitle ?? ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.text(1)),
                      ),
                    ),
                    if (n.seriesId != null && onSeries != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: p.text(3),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (resume != null) ...[
            const SizedBox(height: 16),
            Center(child: resume!),
          ],
          const SizedBox(height: 20),
          Container(height: 0.5, color: p.divider),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _AuthorLine extends StatelessWidget {
  const _AuthorLine({
    required this.author,
    required this.palette,
    required this.signedIn,
    required this.onTap,
  });

  final Author author;
  final ReaderPalette palette;
  final bool signedIn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Pressable(
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipOval(
                  child: SizedBox.square(
                    dimension: 26,
                    child: author.avatar.isEmpty
                        ? ColoredBox(
                            color: palette.skeleton,
                            child: Icon(
                              Icons.person_rounded,
                              size: 18,
                              color: palette.text(3),
                            ),
                          )
                        : NetImage(
                            thumbImage(author.avatar),
                            placeholder: palette.skeleton,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    author.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: palette.text(1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (signedIn && author.id > 0) ...[
          const SizedBox(width: 12),
          FollowButton(author: author, height: 26),
        ],
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.palette});
  final String text;
  final ReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: palette.text(3), width: 0.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: palette.text(2)),
      ),
    );
  }
}

/// Caption folded to 3 lines (§12) with 展开.
class _Caption extends StatefulWidget {
  const _Caption({required this.text, required this.palette});
  final String text;
  final ReaderPalette palette;

  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 14.5,
      height: 1.65,
      color: widget.palette.text(1),
    );
    if (_open) return Text(widget.text, style: style);
    return LayoutBuilder(
      builder: (context, c) {
        final tp = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 3,
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: c.maxWidth);
        final overflows = tp.didExceedMaxLines;
        tp.dispose();
        if (!overflows) return Text(widget.text, style: style);
        return Pressable(
          onTap: () => setState(() => _open = true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.text,
                style: style,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                l10n.expand,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: widget.palette.text(0),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 「继续阅读 37%」: jumps to the saved position when tapped (§12).
class ResumeChip extends StatelessWidget {
  const ResumeChip({
    super.key,
    required this.percent,
    required this.palette,
    required this.onTap,
  });

  final double percent;
  final ReaderPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (percent * 100).clamp(1, 99).round();
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Palette.accent.withValues(alpha: palette.dark ? 0.2 : 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bookmark_rounded, size: 16, color: Palette.accent),
            const SizedBox(width: 6),
            Text(
              l10n.continueReadingPercent('$pct'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Palette.accent,
                fontFeatures: tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ end

/// After the text: 本篇完, next / previous chapter, bookmark and the
/// one-line comments entry (§12 文末).
class NovelEnd extends StatelessWidget {
  const NovelEnd({
    super.key,
    required this.novel,
    required this.palette,
    required this.bookmark,
    required this.bookmarkInitial,
    required this.onBookmark,
    required this.onBookmarkLongPress,
    required this.onComments,
    this.nextTitle,
    this.onNext,
    this.onPrev,
    this.bottomPadding = 0,
  });

  final Novel novel;
  final ReaderPalette palette;
  final ValueNotifier<bool> bookmark;
  final bool bookmarkInitial;
  final VoidCallback onBookmark;
  final VoidCallback onBookmarkLongPress;
  final VoidCallback onComments;
  final String? nextTitle;
  final VoidCallback? onNext;
  final VoidCallback? onPrev;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final comments = novel.totalComments;
    return Padding(
      padding: EdgeInsets.only(top: 40, bottom: bottomPadding + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Container(height: 0.5, color: p.divider)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l10n.theEnd,
                  style: TextStyle(fontSize: 12.5, color: p.text(2)),
                ),
              ),
              Expanded(child: Container(height: 0.5, color: p.divider)),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: HeartAction(
              state: bookmark,
              initial: bookmarkInitial,
              count: novel.totalBookmarks,
              onTap: onBookmark,
              onLongPress: onBookmarkLongPress,
              size: 30,
              vertical: true,
            ),
          ),
          if (onNext != null) ...[
            const SizedBox(height: 24),
            Pressable(
              onTap: onNext,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.nextEpisode,
                            style: TextStyle(fontSize: 12, color: p.text(2)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (nextTitle == null || nextTitle!.isEmpty)
                                ? l10n.continueReading
                                : nextTitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: p.text(0),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: p.text(2),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                l10n.keepPullingForNext,
                style: TextStyle(fontSize: 12, color: p.text(3)),
              ),
            ),
          ],
          if (onPrev != null) ...[
            const SizedBox(height: 14),
            Center(
              child: Pressable(
                onTap: onPrev,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    l10n.prevEpisode,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: p.text(1),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Container(height: 0.5, color: p.divider),
          Pressable(
            onTap: onComments,
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  Text(
                    comments == null || comments == 0
                        ? l10n.comments
                        : l10n.commentsCount(compactCount(comments)),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: p.text(0),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded, size: 20, color: p.text(3)),
                ],
              ),
            ),
          ),
          Container(height: 0.5, color: p.divider),
        ],
      ),
    );
  }
}

/// Cover width for a text column [width]: about the card's own width on
/// phones, so the zoom mostly moves rather than grows.
double _coverWidth(double width) =>
    math.min(200.0, math.max(140.0, width * 0.46)).roundToDouble();
