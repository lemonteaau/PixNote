import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import '../app/routes.dart';
import '../author/author_page.dart';
import '../me/blocked_page.dart';
import '../novel/book_page.dart';
import '../novel/books.dart';
import '../novel/offline_page.dart';
import '../save/save.dart';
import '../save/save_sheet.dart';
import '../state/bookmarks.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import '../l10n/l10n.dart';

String workUrl(Work w) => switch (w) {
      IllustWork(:final illust) => 'https://www.pixiv.net/artworks/${illust.id}',
      NovelWork(:final novel) =>
        'https://www.pixiv.net/novel/show.php?id=${novel.id}',
    };

Future<void> copyWorkLink(Work w) async {
  await Clipboard.setData(ClipboardData(text: workUrl(w)));
  showToast(l10n.linkCopied);
}

Future<void> openInBrowser(String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok) showToast(l10n.cantOpenBrowser);
}

/// Long-press / right-click menu for a card (§4).
/// [onPlay], for an illustration in a feed, starts the player from it.
/// [page]: the page on screen, on the detail page.
Future<void> showWorkMenu(BuildContext context, Work work,
    {VoidCallback? onPlay, int? page}) async {
  HapticFeedback.mediumImpact();
  final (title, author, bookmarked, toggle) = switch (work) {
    IllustWork(:final illust) => (
        illust.title,
        illust.author,
        Toggles.instance.illust(illust.id, illust.isBookmarked).value,
        () => Toggles.instance.toggleIllust(illust.id, illust.isBookmarked),
      ),
    NovelWork(:final novel) => (
        novel.title,
        novel.author,
        Toggles.instance.novel(novel.id, novel.isBookmarked).value,
        () => Toggles.instance.toggleNovel(novel.id, novel.isBookmarked),
      ),
  };
  await showActionMenu(context, title: title, items: [
    ActionItem(bookmarked ? l10n.unbookmark : l10n.bookmark, () => toggle(),
        icon: bookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded),
    if (onPlay != null && work is IllustWork)
      ActionItem(l10n.playFromHere, onPlay,
          icon: Icons.play_circle_outline_rounded),
    ActionItem(l10n.viewAuthor(author.name),
        () => pushPage(context, (_) => AuthorPage(author: author)),
        icon: Icons.person_outline_rounded),
    if (work case IllustWork(:final illust))
      ...saveItems(context, illust, page: page),
    if (work case NovelWork(:final novel)) offlineItem(novel),
    if (work case NovelWork(:final novel) when novel.seriesId == null)
      if (BookStore.instance.bookOf(novel.id) case final book?)
        ActionItem(l10n.viewBook(book.title),
            () => openBook(context, book.id),
            icon: Icons.menu_book_rounded)
      else
        ActionItem(l10n.mergeIntoBook, () => startBook(context, novel),
            icon: Icons.library_add_outlined),
    ActionItem(l10n.share, () => shareWork(context, work),
        icon: Icons.ios_share_rounded),
    ActionItem(l10n.copyLink, () => copyWorkLink(work), icon: Icons.link_rounded),
    ActionItem(l10n.openInBrowser, () => openInBrowser(workUrl(work)),
        icon: Icons.open_in_new_rounded),
    ActionItem(l10n.blockMenu, () => showBlockMenu(context, work),
        icon: Icons.block_rounded),
  ]);
}

/// Long press on a bookmark button: public or private (Pixiv's own
/// distinction, §16).
Future<void> showBookmarkChoice(BuildContext context,
    {required bool novel, required int id, required bool initial}) {
  final t = Toggles.instance;
  final on = novel ? t.novel(id, initial).value : t.illust(id, initial).value;
  Future<void> set(bool public) async {
    if (on) {
      // Re-bookmark with the new visibility: remove then add.
      if (novel) {
        await t.toggleNovel(id, initial);
        await t.toggleNovel(id, initial, public: public);
      } else {
        await t.toggleIllust(id, initial);
        await t.toggleIllust(id, initial, public: public);
      }
    } else {
      novel
          ? await t.toggleNovel(id, initial, public: public)
          : await t.toggleIllust(id, initial, public: public);
    }
    showToast(public ? l10n.bookmarkedPublic : l10n.bookmarkedPrivate);
  }

  return showActionMenu(context, title: l10n.bookmarkVisibility, items: [
    ActionItem(l10n.bookmarkPublic, () => set(true), icon: Icons.public_rounded),
    ActionItem(l10n.bookmarkPrivate, () => set(false), icon: Icons.lock_outline_rounded),
    if (on)
      ActionItem(l10n.unbookmark,
          () => novel ? t.toggleNovel(id, initial) : t.toggleIllust(id, initial),
          destructive: true),
  ]);
}
