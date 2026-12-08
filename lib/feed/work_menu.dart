import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import '../app/routes.dart';
import '../author/author_page.dart';
import '../novel/book_page.dart';
import '../novel/books.dart';
import '../state/bookmarks.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';

String workUrl(Work w) => switch (w) {
      IllustWork(:final illust) => 'https://www.pixiv.net/artworks/${illust.id}',
      NovelWork(:final novel) =>
        'https://www.pixiv.net/novel/show.php?id=${novel.id}',
    };

Future<void> copyWorkLink(Work w) async {
  await Clipboard.setData(ClipboardData(text: workUrl(w)));
  showToast('链接已复制');
}

Future<void> openInBrowser(String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok) showToast('打不开浏览器');
}

/// Long-press / right-click menu for a card (§4).
/// Blocking authors / tags and saving originals come later.
Future<void> showWorkMenu(BuildContext context, Work work) async {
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
    ActionItem(bookmarked ? '取消收藏' : '收藏', () => toggle(),
        icon: bookmarked ? Icons.favorite_rounded : Icons.favorite_border_rounded),
    ActionItem('看看作者 ${author.name}',
        () => pushPage(context, (_) => AuthorPage(author: author)),
        icon: Icons.person_outline_rounded),
    if (work case NovelWork(:final novel) when novel.seriesId == null)
      if (BookStore.instance.bookOf(novel.id) case final book?)
        ActionItem('看看所在的书「${book.title}」',
            () => openBook(context, book.id),
            icon: Icons.menu_book_rounded)
      else
        ActionItem('和同作者的其他篇合并成书', () => startBook(context, novel),
            icon: Icons.library_add_outlined),
    ActionItem('复制链接', () => copyWorkLink(work), icon: Icons.link_rounded),
    ActionItem('在浏览器中打开', () => openInBrowser(workUrl(work)),
        icon: Icons.open_in_new_rounded),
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
    showToast(public ? '已公开收藏' : '已悄悄收藏');
  }

  return showActionMenu(context, title: '收藏方式', items: [
    ActionItem('公开收藏', () => set(true), icon: Icons.public_rounded),
    ActionItem('不公开收藏', () => set(false), icon: Icons.lock_outline_rounded),
    if (on)
      ActionItem('取消收藏',
          () => novel ? t.toggleNovel(id, initial) : t.toggleIllust(id, initial),
          destructive: true),
  ]);
}
