import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../api/models.dart';
import '../app/theme.dart';
import '../feed/feed.dart';
import '../l10n/l10n.dart';
import 'feed_source.dart';
import 'player_page.dart';

/// ▶ for a list's header: plays [feed] in the player, from where its last
/// playback stopped. It fades out while the list has nothing it can play
/// (novels only, an error, every work hidden), and is gone for no [feed].
class PlayFeedButton extends StatefulWidget {
  const PlayFeedButton({
    super.key,
    required this.feed,
    this.color,
    this.size = 24,
    this.padding,
    this.builder,
  });

  final Feed<Work>? feed;
  final Color? color;
  final double size;
  final EdgeInsetsGeometry? padding;

  /// The button itself, for bars with their own kind of button.
  final Widget Function(VoidCallback onPressed)? builder;

  static const buttonKey = ValueKey('play-feed');

  @override
  State<PlayFeedButton> createState() => _PlayFeedButtonState();
}

class _PlayFeedButtonState extends State<PlayFeedButton> {
  bool _on = true;

  @override
  void initState() {
    super.initState();
    _listen(widget.feed);
  }

  @override
  void didUpdateWidget(PlayFeedButton old) {
    super.didUpdateWidget(old);
    if (old.feed == widget.feed) return;
    old.feed?.removeListener(_changed);
    _listen(widget.feed);
  }

  @override
  void dispose() {
    widget.feed?.removeListener(_changed);
    super.dispose();
  }

  void _listen(Feed<Work>? feed) {
    feed?.addListener(_changed);
    _on = feed == null || canPlay(feed);
  }

  /// Lists start loading while they are built, and this button sits beside
  /// them, not above: a change then waits for the frame to finish.
  void _changed() {
    final feed = widget.feed;
    if (!mounted || feed == null || canPlay(feed) == _on) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _changed());
      return;
    }
    setState(() => _on = !_on);
  }

  void _open() => openPlayer(context, widget.feed!);

  @override
  Widget build(BuildContext context) {
    if (widget.feed == null) return const SizedBox.shrink();
    final padding = widget.padding;
    return IgnorePointer(
      ignoring: !_on,
      child: AnimatedOpacity(
        opacity: _on ? 1 : 0,
        duration: const Duration(milliseconds: 150),
        child: KeyedSubtree(
          key: PlayFeedButton.buttonKey,
          child:
              widget.builder?.call(_open) ??
              IconButton(
                tooltip: l10n.play,
                padding: padding,
                constraints: padding == null
                    ? null
                    : const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: _open,
                icon: Icon(
                  Icons.play_circle_outline_rounded,
                  size: widget.size,
                  color: widget.color ?? Palette.text(context, 1),
                ),
              ),
        ),
      ),
    );
  }
}
