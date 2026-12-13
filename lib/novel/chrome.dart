import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import '../widgets/format.dart';
import '../widgets/heart.dart';
import 'reader_settings.dart';
import '../l10n/l10n.dart';
import 'settings_sheet.dart' show Pressable;

/// Height of the top bar below the status bar.
const readerTopBarHeight = 48.0;

/// Height of the bottom bar above the home indicator.
const readerBottomBarHeight = 52.0;

/// Top bar: back, the title once the header has scrolled away, settings,
/// more. It
/// slides up under the status bar while reading ([shown] 1 → 0); the thin
/// progress line rides on its bottom edge, so it stays visible when the bar
/// is hidden.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    super.key,
    required this.palette,
    required this.shown,
    required this.title,
    required this.showTitle,
    required this.percent,
    required this.onBack,
    required this.onSettings,
    required this.onMore,
  });

  final ReaderPalette palette;
  final Animation<double> shown;
  final String title;
  final ValueListenable<bool> showTitle;

  /// 0–1, or negative to hide the line (header or end).
  final ValueListenable<double> percent;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final top = MediaQuery.paddingOf(context).top;
    final bar = SizedBox(
      height: readerTopBarHeight,
      child: Row(
        children: [
          Pressable(
            onTap: onBack,
            child: SizedBox(
              width: 48,
              height: readerTopBarHeight,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: p.text(0),
              ),
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<bool>(
              valueListenable: showTitle,
              builder: (context, on, _) => AnimatedOpacity(
                opacity: on ? 1 : 0,
                duration: Motion.imageFadeIn,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: p.text(0),
                  ),
                ),
              ),
            ),
          ),
          Pressable(
            onTap: onSettings,
            child: SizedBox(
              width: 44,
              height: readerTopBarHeight,
              child: Icon(
                Icons.text_fields_rounded,
                size: 22,
                color: p.text(0),
              ),
            ),
          ),
          Pressable(
            onTap: onMore,
            child: SizedBox(
              width: 48,
              height: readerTopBarHeight,
              child: Icon(Icons.more_horiz_rounded, size: 24, color: p.text(0)),
            ),
          ),
        ],
      ),
    );
    return SizedBox(
      height: top + readerTopBarHeight + 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: shown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(color: p.bg, child: bar),
                Container(height: 0.5, color: p.divider),
                ValueListenableBuilder<double>(
                  valueListenable: percent,
                  builder: (context, v, _) => SizedBox(
                    height: 1.5,
                    child: v < 0
                        ? null
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: v.clamp(0.0, 1.0),
                              child: ColoredBox(
                                color: Palette.accent.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
            builder: (context, child) {
              final t = shown.value;
              return Positioned(
                top: top - (readerTopBarHeight + 0.5) * (1 - t),
                left: 0,
                right: 0,
                child: IgnorePointer(ignoring: t < 0.5, child: child!),
              );
            },
          ),
          // The status bar strip stays opaque so text never runs under the
          // clock and icons.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: ColoredBox(color: p.bg),
          ),
        ],
      ),
    );
  }
}

/// Bottom bar: bookmark, comments, contents, auto-scroll. Slides down while
/// reading, like the top bar.
class ReaderBottomBar extends StatelessWidget {
  const ReaderBottomBar({
    super.key,
    required this.palette,
    required this.shown,
    required this.bookmark,
    required this.bookmarkInitial,
    required this.bookmarkCount,
    required this.comments,
    required this.onBookmark,
    required this.onBookmarkLongPress,
    required this.onComments,
    required this.onAuto,
    this.onToc,
  });

  final ReaderPalette palette;
  final Animation<double> shown;
  final ValueNotifier<bool> bookmark;
  final bool bookmarkInitial;
  final int? bookmarkCount;
  final int? comments;
  final VoidCallback onBookmark;
  final VoidCallback onBookmarkLongPress;
  final VoidCallback onComments;

  /// Starts auto-scroll. Bars hide while it runs, so there is no stop here.
  final VoidCallback onAuto;
  final VoidCallback? onToc;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: p.text(1),
      fontFeatures: tabular,
    );
    Widget item(
      IconData icon,
      String? text,
      VoidCallback onTap, {
      String? semanticLabel,
    }) => Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 23,
              color: p.text(0),
              semanticLabel: text == null ? semanticLabel : null,
            ),
            if (text != null) ...[
              const SizedBox(width: 4),
              Text(text, style: label),
            ],
          ],
        ),
      ),
    );
    final n = comments;
    final commentsLabel = n == null || n == 0 ? l10n.comments : compactCount(n);
    final height = readerBottomBarHeight + bottom;
    final content = Container(
      height: height,
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(top: BorderSide(color: p.divider, width: 0.5)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: LayoutBuilder(
            builder: (context, box) {
              // Longer labels (Comments · Contents · Auto-scroll) can't all
              // fit on a phone; then 目录 and the word 评论 go icon-only.
              final scaler = MediaQuery.textScalerOf(context);
              double width(String text) =>
                  (TextPainter(
                    text: TextSpan(text: text, style: label),
                    textDirection: TextDirection.ltr,
                    textScaler: scaler,
                  )..layout()).width +
                  23 +
                  4 +
                  16;
              final heart = width(compactCount(bookmarkCount ?? 0));
              final need =
                  heart +
                  width(commentsLabel) +
                  (onToc != null ? width(l10n.contents) : 0) +
                  width(l10n.autoScroll);
              final compact = need > box.maxWidth - 16;
              final wordOnly = n == null || n == 0;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  HeartAction(
                    state: bookmark,
                    initial: bookmarkInitial,
                    count: bookmarkCount,
                    onTap: onBookmark,
                    onLongPress: onBookmarkLongPress,
                  ),
                  item(
                    Icons.chat_bubble_outline_rounded,
                    compact && wordOnly ? null : commentsLabel,
                    onComments,
                    semanticLabel: l10n.comments,
                  ),
                  if (onToc != null)
                    item(
                      Icons.format_list_bulleted_rounded,
                      compact ? null : l10n.contents,
                      onToc!,
                      semanticLabel: l10n.contents,
                    ),
                  item(
                    Icons.play_circle_outline_rounded,
                    l10n.autoScroll,
                    onAuto,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: shown,
      child: content,
      builder: (context, child) {
        final t = shown.value;
        return FractionalTranslation(
          translation: Offset(0, 1 - t),
          child: IgnorePointer(ignoring: t < 0.5, child: child),
        );
      },
    );
  }
}

/// 上拉进入下一话 / 松手进入下一话, shown while pulling past the end.
class PullNextHint extends StatelessWidget {
  const PullNextHint({
    super.key,
    required this.pull,
    required this.palette,
    required this.title,
  });

  /// How far past the end the page is pulled, in pixels.
  final ValueListenable<double> pull;
  final ReaderPalette palette;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: pull,
      builder: (context, v, _) {
        if (v <= 0) return const SizedBox.shrink();
        final armed = v >= Motion.refreshTrigger;
        final t = (v / Motion.refreshTrigger).clamp(0.0, 1.0);
        return IgnorePointer(
          child: Opacity(
            opacity: t,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedRotation(
                  turns: armed ? 0.5 : 0,
                  duration: Motion.imageFadeIn,
                  child: Icon(
                    Icons.arrow_upward_rounded,
                    size: 18,
                    color: palette.text(1),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  armed ? l10n.releaseForNext : l10n.pullForNext,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: palette.text(1),
                  ),
                ),
                if (title != null && title!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: palette.text(2)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Floating controls while auto-scrolling: slower, speed, faster, stop.
class AutoScrollPill extends StatelessWidget {
  const AutoScrollPill({
    super.key,
    required this.palette,
    required this.speed,
    required this.onSlower,
    required this.onFaster,
    required this.onStop,
  });

  final ReaderPalette palette;
  final int speed;
  final VoidCallback? onSlower;
  final VoidCallback? onFaster;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    Widget icon(IconData i, VoidCallback? onTap) => Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(i, size: 20, color: onTap == null ? p.text(3) : p.text(0)),
      ),
    );
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: p.dark ? p.surface : Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon(Icons.remove_rounded, onSlower),
          Text(
            l10n.speedN(speed),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.text(0),
              fontFeatures: tabular,
            ),
          ),
          icon(Icons.add_rounded, onFaster),
          Container(width: 0.5, height: 18, color: p.divider),
          Pressable(
            onTap: onStop,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                l10n.stop,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.text(0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown in place of [AutoScrollPill] when auto-scroll reaches the end of a
/// chapter: counts down to the next one, which can be opened at once (立即)
/// or not at all (取消, which also ends auto-scroll).
class NextChapterPrompt extends StatelessWidget {
  const NextChapterPrompt({
    super.key,
    required this.palette,
    required this.seconds,
    required this.title,
    required this.onNow,
    required this.onCancel,
  });

  final ReaderPalette palette;

  /// Seconds left; the prompt keeps its last number once it turns null, so
  /// it doesn't flash empty while fading out.
  final ValueListenable<int?> seconds;
  final String? title;
  final VoidCallback onNow;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final name = title?.trim() ?? '';
    int last = seconds.value ?? 0;
    return Container(
      height: name.isEmpty ? 44 : 52,
      padding: const EdgeInsets.only(left: 18, right: 6),
      decoration: BoxDecoration(
        color: p.dark ? p.surface : Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueListenableBuilder<int?>(
                  valueListenable: seconds,
                  builder: (context, s, _) {
                    last = s ?? last;
                    return Text(
                      l10n.nextInSeconds(last),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.text(0),
                        fontFeatures: tabular,
                      ),
                    );
                  },
                ),
                if (name.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.text(2)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Pressable(
            onTap: onNow,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Palette.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l10n.now,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Palette.onAccent,
                ),
              ),
            ),
          ),
          Pressable(
            onTap: onCancel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                l10n.cancel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.text(0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Round button over the text, bottom right: back to the header. Shows
/// with the bars once the reader is more than a screen into the text.
class BackToTopButton extends StatelessWidget {
  const BackToTopButton({
    super.key,
    required this.palette,
    required this.bars,
    required this.far,
    required this.onTap,
  });

  final ReaderPalette palette;
  final Animation<double> bars;
  final ValueListenable<bool> far;
  final VoidCallback onTap;

  static const size = 44.0;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return ValueListenableBuilder<bool>(
      valueListenable: far,
      builder: (context, far, child) => AnimatedBuilder(
        animation: bars,
        builder: (context, child) {
          final t = far ? bars.value : 0.0;
          return IgnorePointer(
            ignoring: t < 0.5,
            child: Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
            ),
          );
        },
        child: child,
      ),
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: p.bg,
            shape: BoxShape.circle,
            border: Border.all(color: p.divider, width: 0.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: p.dark ? 0.4 : 0.12),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.vertical_align_top_rounded,
            size: 22,
            color: p.text(0),
            semanticLabel: l10n.backToTop,
          ),
        ),
      ),
    );
  }
}
