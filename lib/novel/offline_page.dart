import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../detail/open.dart';
import '../l10n/l10n.dart';
import '../me/settings_page.dart' show formatBytes;
import '../me/settings_ui.dart';
import '../me/ui.dart';
import '../state/session.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import 'book_page.dart' show openBook;
import 'book_text.dart';
import 'books.dart';
import 'offline.dart';
import 'series_page.dart';

/// Starts saving a shelf and says how it went at the end.
Future<void> saveOffline({
  required String key,
  required String title,
  required Future<List<Novel>> Function() chapters,
}) async {
  final store = OfflineNovels.instance;
  if (store.job(key) != null) return;
  try {
    final failed = await store.save(key: key, title: title, chapters: chapters);
    if (failed == null) return;
    showToast(
      failed == 0 ? l10n.offlineDone(title) : l10n.offlineSomeFailed(failed),
    );
  } on NeedLogin catch (e) {
    showToast('$e');
  } catch (e) {
    debugPrint('offline: $e');
    showToast(l10n.offlineFailed);
  }
}

Future<void> saveSeriesOffline(int seriesId, String title) => saveOffline(
  key: OfflineShelf.seriesKey(seriesId),
  title: title,
  chapters: () => wholeSeries(source, seriesId),
);

Future<void> saveBookOffline(NovelBook book) => saveOffline(
  key: OfflineShelf.bookKey(book.id),
  title: book.title,
  chapters: () async => book.chapters,
);

Future<void> saveNovelOffline(Novel novel) => saveOffline(
  key: OfflineShelf.novelKey(novel.id),
  title: novel.title,
  chapters: () async => [novel],
);

/// The offline row of a novel's menu: a novel in a series saves all of it.
ActionItem offlineItem(Novel novel) {
  final store = OfflineNovels.instance;
  final series = novel.seriesId;
  final key = series != null
      ? OfflineShelf.seriesKey(series)
      : OfflineShelf.novelKey(novel.id);
  if (store.job(key) != null) {
    return ActionItem(
      l10n.offlineStop,
      () => store.cancel(key),
      icon: Icons.stop_circle_outlined,
    );
  }
  final shelf = store.shelf(key);
  if (shelf != null && store.savedIn(shelf) == shelf.novels.length) {
    return ActionItem(l10n.offlineRemove, () {
      store.remove(key);
      showToast(l10n.offlineRemoved);
    }, icon: Icons.download_done_rounded);
  }
  return ActionItem(
    series != null ? l10n.offlineSaveSeries : l10n.offlineSave,
    () {
      showToast(l10n.offlineStarted);
      series != null
          ? saveSeriesOffline(series, novel.seriesTitle ?? novel.title)
          : saveNovelOffline(novel);
    },
    icon: Icons.download_for_offline_outlined,
  );
}

/// 离线保存 on a series' or a book's page: starts, shows the progress, and
/// once saved offers to look for new chapters or to delete it.
class OfflineButton extends StatelessWidget {
  const OfflineButton({
    super.key,
    required this.shelfKey,
    required this.onSave,
  });
  final String shelfKey;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final store = OfflineNovels.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final job = store.job(shelfKey);
        final shelf = store.shelf(shelfKey);
        final (label, tap) = job != null
            ? (
                job.total == 0
                    ? l10n.offlineWaiting
                    : l10n.offlineProgress(job.done, job.total),
                () => store.cancel(shelfKey),
              )
            : shelf == null
            ? (l10n.offlineSave, onSave)
            : (
                store.savedIn(shelf) == shelf.novels.length
                    ? l10n.offlineSaved
                    : l10n.offlinePartly(
                        store.savedIn(shelf),
                        shelf.novels.length,
                      ),
                () => showOfflineMenu(context, shelf, onSave: onSave),
              );
        return PillButton(
          label: label,
          filled: false,
          busy: false,
          height: 34,
          fontSize: 13,
          horizontalPadding: 16,
          onPressed: tap,
        );
      },
    );
  }
}

/// What can be done with a saved shelf.
Future<void> showOfflineMenu(
  BuildContext context,
  OfflineShelf shelf, {
  required VoidCallback onSave,
}) {
  final store = OfflineNovels.instance;
  final complete = store.savedIn(shelf) == shelf.novels.length;
  return showActionMenu(
    context,
    title: shelf.title,
    items: [
      if (shelf.isSeries || shelf.isBook || !complete)
        ActionItem(
          complete ? l10n.offlineUpdate : l10n.offlineContinue,
          onSave,
          icon: Icons.refresh_rounded,
        ),
      ActionItem(
        l10n.offlineRemove,
        () => store.remove(shelf.key),
        icon: Icons.delete_outline_rounded,
        destructive: true,
      ),
    ],
  );
}

/// Settings → 存储 → 离线小说: everything saved, to read, update or delete.
class OfflinePage extends StatefulWidget {
  const OfflinePage({super.key});

  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  final _store = OfflineNovels.instance;
  int? _bytes;
  bool _measuring = false;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    _measure();
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    _measure();
  }

  Future<void> _measure() async {
    if (_measuring) return;
    _measuring = true;
    try {
      final b = await _store.size();
      if (mounted) setState(() => _bytes = b);
    } catch (_) {
      // The size is only a detail.
    } finally {
      _measuring = false;
    }
  }

  void _open(OfflineShelf s) {
    if (s.isBook && BookStore.instance.byId(s.id) != null) {
      openBook(context, s.id);
      return;
    }
    if (s.isSeries || s.novels.length > 1) {
      pushPage<void>(
        context,
        (_) => SeriesPage(
          seriesId: s.id,
          title: s.title,
          shelf: s.isSeries ? null : s,
        ),
      );
      return;
    }
    openNovel(context, s.novels.first, heroTag: 'offline-${s.key}');
  }

  void _save(OfflineShelf s) {
    if (s.isSeries) {
      saveSeriesOffline(s.id, s.title);
    } else if (BookStore.instance.byId(s.id) case final book? when s.isBook) {
      saveBookOffline(book);
    } else {
      saveOffline(key: s.key, title: s.title, chapters: () async => s.novels);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final shelves = _store.shelves.reversed.toList();
    final waiting = [
      for (final j in _store.jobs)
        if (_store.shelf(j.key) == null) j,
    ];
    final bytes = _bytes;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          children: [
            PageBar(title: l10n.offlineNovels),
            Expanded(
              child: shelves.isEmpty && waiting.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Text(
                          l10n.offlineEmpty,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.6,
                            color: Palette.text(context, 2),
                          ),
                        ),
                      ),
                    )
                  : ListView(
                      physics: pixAlwaysScroll,
                      padding: EdgeInsets.fromLTRB(0, 8, 0, bottom + 24),
                      children: [
                        SettingsGroup(
                          title: bytes == null
                              ? l10n.offlineSaved
                              : '${l10n.offlineSaved} · ${formatBytes(bytes)}',
                          footer: l10n.offlineNote,
                          children: [
                            for (final j in waiting)
                              SettingsRow(
                                label: j.title,
                                value: l10n.offlineWaiting,
                                chevron: false,
                              ),
                            for (final s in shelves) _row(s),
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

  Widget _row(OfflineShelf s) {
    final job = _store.job(s.key);
    final saved = _store.savedIn(s), total = s.novels.length;
    final author = s.novels.first.author.name;
    final state = job != null
        ? l10n.offlineProgress(job.done, job.total)
        : saved == total
        ? l10n.chaptersCount(total)
        : l10n.offlinePartly(saved, total);
    return PressableRow(
      onTap: () => _open(s),
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title.isEmpty ? l10n.untitled : s.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Palette.text(context, 0),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [if (author.isNotEmpty) author, state].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
          BarIconButton(
            icon: job != null ? Icons.close_rounded : Icons.more_horiz_rounded,
            size: 20,
            semanticLabel: job != null ? l10n.cancel : l10n.more,
            onTap: () => job != null
                ? _store.cancel(s.key)
                : showOfflineMenu(context, s, onSave: () => _save(s)),
          ),
        ],
      ),
    );
  }
}
