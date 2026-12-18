import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/theme.dart';
import '../feed/work_menu.dart' show showBookmarkChoice;
import '../image/pixiv_image.dart';
import '../l10n/l10n.dart';
import '../state/bookmarks.dart';
import '../state/session.dart';
import '../widgets/format.dart';
import '../widgets/heart.dart';
import 'player_controller.dart';
import 'player_page.dart';
import 'progress.dart';
import 'watch.dart';

/// Everything drawn over the artwork. Each part listens to just what it
/// shows, so the countdown or a load finishing elsewhere rebuilds nothing
/// here; text sits on translucent scrims, never on blurred shadows.
class PlayerOverlay extends StatelessWidget {
  const PlayerOverlay({
    super.key,
    required this.state,
    required this.controller,
    required this.controls,
    required this.pageHint,
    required this.countdown,
  });

  final PlayerPageState state;
  final PlayerController<ImageProvider> controller;
  final ValueNotifier<bool> controls;
  final ValueNotifier<bool> pageHint;
  final Animation<double> countdown;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final c = controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Top: back and ⋯ over a scrim.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _Fade(
            visible: controls,
            child: _TopBar(state: state, top: padding.top),
          ),
        ),
        // Bottom: who made it, what it is, and the actions.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _Fade(
            visible: controls,
            child: _BottomPanel(
              state: state,
              controller: c,
              bottom: padding.bottom,
            ),
          ),
        ),
        // The middle: pause / play.
        Center(
          child: Watch<(bool, bool)>(
            listenable: Listenable.merge([c, controls]),
            select: () => (c.playing, controls.value),
            builder: (context, v) => _CenterButton(
              playing: v.$1,
              visible: v.$2,
              onTap: state.togglePlaying,
            ),
          ),
        ),
        // Ended, or something failed: what happened and what to do.
        Positioned(
          left: 24,
          right: 24,
          bottom: padding.bottom + 170,
          child: Watch<(bool, PlayerError?, int)>(
            listenable: c,
            select: () => (c.ended, c.error, c.slideCount),
            builder: (context, v) => v.$3 == 0
                ? const SizedBox.shrink()
                : _Status(
                    ended: v.$1,
                    error: v.$2,
                    onEnded: state.replayFromStart,
                    onError: state.retry,
                  ),
          ),
        ),
        // Nothing to play yet: a spinner, or why not.
        Watch<(int, bool, bool, PlayerError?)>(
          listenable: c,
          select: () => (c.slideCount, c.busy || c.hasMore, c.ended, c.error),
          builder: (context, v) =>
              v.$1 > 0 ? const SizedBox.shrink() : _Empty(state: state, v: v),
        ),
        // The time on this image, or the work's images.
        Positioned(
          left: 12,
          right: 12,
          bottom: padding.bottom + 6,
          height: 3,
          child: Watch<bool>(
            listenable: Listenable.merge([c, controls, pageHint]),
            select: () => c.playing || controls.value || pageHint.value,
            builder: (context, visible) => IgnorePointer(
              child: AnimatedOpacity(
                opacity: visible ? 1 : 0,
                duration: PlayerMotion.controlsFade,
                child: _Progress(controller: c, countdown: countdown),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fades the controls in and out; hidden, they take no taps.
class _Fade extends StatelessWidget {
  const _Fade({required this.visible, required this.child});

  final ValueListenable<bool> visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: visible,
      builder: (context, on, child) => IgnorePointer(
        ignoring: !on,
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: PlayerMotion.controlsFade,
          curve: Curves.easeOut,
          alwaysIncludeSemantics: true,
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A gradient behind text, from top to bottom. Taps go through it to the
/// artwork; only the controls on it take them.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.colors, required this.child});

  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: colors,
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

const _shade = Color(0x99000000);
const _soft = Color(0xB3FFFFFF);

class _TopBar extends StatelessWidget {
  const _TopBar({required this.state, required this.top});

  final PlayerPageState state;
  final double top;

  @override
  Widget build(BuildContext context) {
    return _Scrim(
      colors: const [Color(0x66000000), Color(0x00000000)],
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, top + 4, 4, 24),
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('player-back'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
              color: Colors.white,
            ),
            const Spacer(),
            IconButton(
              key: const ValueKey('player-more'),
              tooltip: l10n.more,
              onPressed: state.openMore,
              icon: const Icon(Icons.more_horiz_rounded, size: 26),
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.state,
    required this.controller,
    required this.bottom,
  });

  final PlayerPageState state;
  final PlayerController<ImageProvider> controller;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Watch<Illust?>(
      listenable: c,
      select: () => state.shown?.illust,
      builder: (context, illust) {
        if (illust == null) return const SizedBox.shrink();
        return _Scrim(
          colors: const [Color(0x00000000), Color(0x80000000)],
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 48, 8, bottom + 22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _Info(state: state, illust: illust),
                ),
                const SizedBox(width: 12),
                // Shrinks to fit on short (landscape) screens.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: (MediaQuery.sizeOf(context).height * 0.5)
                        .clamp(120.0, 360.0),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomCenter,
                    child: _Actions(state: state, illust: illust),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.state, required this.illust});

  final PlayerPageState state;
  final Illust illust;

  @override
  Widget build(BuildContext context) {
    final tags = illust.tags.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => state.openAuthor(illust.author),
          child: Text(
            '@${illust.author.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => state.openDetails(illust),
          child: Text(
            illust.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, color: Colors.white),
          ),
        ),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            tags.map((t) => '#${t.translatedName ?? t.name}').join('  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: _soft),
          ),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.illust});

  final PlayerPageState state;
  final Illust illust;

  @override
  Widget build(BuildContext context) {
    final liked = Toggles.instance.illust(illust.id, illust.isBookmarked);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _AuthorButton(state: state, author: illust.author),
        const SizedBox(height: 18),
        ValueListenableBuilder<bool>(
          valueListenable: liked,
          builder: (context, on, _) {
            final base = illust.totalBookmarks ?? 0;
            final count = base + (on == illust.isBookmarked ? 0 : (on ? 1 : -1));
            return _Action(
              key: const ValueKey('player-like'),
              icon: HeartIcon(on: on, size: 32, offColor: Colors.white),
              label: count > 0 ? compactCount(count) : l10n.bookmark,
              onTap: () => Toggles.instance.toggleIllust(
                illust.id,
                illust.isBookmarked,
              ),
              onLongPress: () {
                HapticFeedback.mediumImpact();
                showBookmarkChoice(
                  context,
                  novel: false,
                  id: illust.id,
                  initial: illust.isBookmarked,
                );
              },
            );
          },
        ),
        const SizedBox(height: 14),
        _Action(
          key: const ValueKey('player-comments'),
          icon: const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 30,
            color: Colors.white,
          ),
          label: (illust.totalComments ?? 0) > 0
              ? compactCount(illust.totalComments)
              : l10n.comments,
          onTap: () => state.openComments(illust),
        ),
        const SizedBox(height: 14),
        _Action(
          key: const ValueKey('player-details'),
          icon: const Icon(
            Icons.info_outline_rounded,
            size: 30,
            color: Colors.white,
          ),
          label: l10n.workDetails,
          onTap: () => state.openDetails(illust),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white,
                fontFeatures: tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The author's picture; the small + under it follows them.
class _AuthorButton extends StatelessWidget {
  const _AuthorButton({required this.state, required this.author});

  final PlayerPageState state;
  final Author author;

  @override
  Widget build(BuildContext context) {
    final me = Session.instance.account?.userId == author.id;
    final follow = Toggles.instance.follow(author.id, author.isFollowed);
    return SizedBox(
      width: 56,
      height: 60,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            key: const ValueKey('player-author'),
            onTap: () => state.openAuthor(author),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                color: const Color(0xFF333333),
              ),
              clipBehavior: Clip.antiAlias,
              child: author.avatar.isEmpty
                  ? const Icon(Icons.person_rounded, color: _soft)
                  : NetImage(thumbImage(author.avatar)),
            ),
          ),
          if (!me)
            Positioned(
              bottom: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: follow,
                builder: (context, on, _) => AnimatedOpacity(
                  opacity: on ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: IgnorePointer(
                    ignoring: on,
                    child: GestureDetector(
                      key: const ValueKey('player-follow'),
                      onTap: () => Toggles.instance.toggleFollow(
                        author.id,
                        author.isFollowed,
                      ),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Palette.accent,
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: Palette.onAccent,
                          semanticLabel: l10n.follow,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CenterButton extends StatelessWidget {
  const _CenterButton({
    required this.playing,
    required this.visible,
    required this.onTap,
  });

  final bool playing;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Taps reach the page's pause zone underneath; this only shows state.
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: !visible ? 0 : (playing ? 0.7 : 1),
        duration: PlayerMotion.controlsFade,
        child: Container(
          key: ValueKey(playing ? 'player-playing' : 'player-paused'),
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0x4D000000),
          ),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 44,
            color: Colors.white,
            semanticLabel: playing ? l10n.pause : l10n.play,
          ),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({
    required this.ended,
    required this.error,
    required this.onEnded,
    required this.onError,
  });

  final bool ended;
  final PlayerError? error;
  final VoidCallback onEnded;
  final VoidCallback onError;

  @override
  Widget build(BuildContext context) {
    final String? text;
    final VoidCallback? onTap;
    if (error != null) {
      text =
          '${error == PlayerError.loadMore ? l10n.playerLoadMoreFailed : l10n.playerNothingPlayable} · ${l10n.retry}';
      onTap = onError;
    } else if (ended) {
      text = '${l10n.playerEnded} · ${l10n.playFromStart}';
      onTap = onEnded;
    } else {
      text = null;
      onTap = null;
    }
    return Center(
      child: AnimatedSwitcher(
        duration: PlayerMotion.controlsFade,
        child: text == null
            ? const SizedBox.shrink()
            : GestureDetector(
                key: ValueKey(text),
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _shade,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: Colors.white),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.state, required this.v});

  final PlayerPageState state;
  final (int, bool, bool, PlayerError?) v;

  @override
  Widget build(BuildContext context) {
    final (_, loading, _, error) = v;
    if (error == null && loading) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: _soft),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error == PlayerError.loadMore
                  ? l10n.playerLoadMoreFailed
                  : error == PlayerError.nothingPlayable
                  ? l10n.playerNothingPlayable
                  : l10n.emptyHere,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: _soft),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: state.retry,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: Text(l10n.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.controller, required this.countdown});

  final PlayerController<ImageProvider> controller;
  final Animation<double> countdown;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Watch<(int, int, bool, bool)>(
      listenable: c,
      select: () {
        final target = c.targetIndex;
        if (target < 0 || target >= c.slideCount) return (0, 0, false, c.busy);
        final pages = c.pagesOf(c.workOf(target));
        return (pages.length, pages.indexOf(target), c.playing, c.busy);
      },
      builder: (context, v) {
        final (count, current, playing, busy) = v;
        if (count > 1) {
          return SegmentedProgress(
            count: count,
            current: current,
            countdown: countdown,
            paused: !playing,
            loading: busy,
          );
        }
        if (busy) return const LoadingLine();
        return AnimatedBuilder(
          animation: countdown,
          builder: (context, _) => CustomPaint(
            key: const ValueKey('player-progress'),
            painter: ProgressPainter(countdown.value, paused: !playing),
          ),
        );
      },
    );
  }
}
