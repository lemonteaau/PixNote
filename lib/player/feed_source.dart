import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/models.dart';
import '../feed/feed.dart';
import 'player_controller.dart';

/// The illustrations of a feed, in order. Novels are skipped; whatever the
/// feed hides (AI works, filters) is already left out of [Feed.items].
List<Illust> illustsOf(Feed<Work> feed) => [
  for (final w in feed.items)
    if (w case IllustWork(:final illust)) illust,
];

/// Whether [feed] has illustrations to play, or may have once loaded.
bool canPlay(Feed<Work> feed) =>
    illustsOf(feed).isNotEmpty || (!feed.loaded && feed.error == null);

/// Pages the player through [feed]: each call loads the feed's next page
/// (the list behind the player grows too, so going back shows what was
/// played) and hands over all its illustrations.
Future<PlayerBatch> Function() feedPager(Feed<Work> feed) => () async {
  try {
    await _idle(feed);
    if (!feed.loaded) {
      await feed.refresh();
    } else if (feed.error != null) {
      await feed.retry();
    } else if (feed.hasMore && !feed.gaveUp) {
      await feed.loadMore();
    }
    await _idle(feed);
  } on FlutterError {
    // The page that owned the feed closed and disposed of it.
    return const PlayerBatch([], hasMore: false);
  }
  final error = feed.error;
  if (error != null) throw error;
  return PlayerBatch(illustsOf(feed), hasMore: feed.hasMore && !feed.gaveUp);
};

/// Waits for a load already running (the list's own scroll may have started
/// one).
Future<void> _idle(Feed<Work> feed) {
  if (!feed.loading) return Future.value();
  final done = Completer<void>();
  void check() {
    if (!feed.loading && !done.isCompleted) done.complete();
  }

  feed.addListener(check);
  return done.future
      .timeout(const Duration(seconds: 30))
      .whenComplete(() {
        try {
          feed.removeListener(check);
        } catch (_) {}
      });
}

/// Where playback of a feed stopped, so the play button carries on from
/// there. Kept in memory only, per feed; a feed refreshed since then still
/// resumes if the work is in it.
@immutable
class PlayerResume {
  const PlayerResume(this.illustId, this.page);
  final int illustId;
  final int page;
}

final _resume = Expando<PlayerResume>('player resume');

PlayerResume? resumeOf(Feed<Work> feed) => _resume[feed];

void saveResume(Feed<Work> feed, PlayerResume? at) => _resume[feed] = at;
