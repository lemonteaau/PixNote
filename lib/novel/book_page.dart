import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../detail/open.dart';
import '../me/ui.dart';
import '../state/session.dart';
import '../widgets/action_menu.dart';
import '../widgets/format.dart';
import '../widgets/toast.dart';
import 'books.dart';
import 'progress.dart';
import 'replace_page.dart';
import 'replace_store.dart';

// ------------------------------------------------------------------- glue

/// Puts [novels] together into a book and carries their word replacements
/// over: where two replace the same word, the earlier chapter wins.
NovelBook? mergeIntoBook(
  Iterable<Novel> novels, {
  BookStore? books,
  ReplaceStore? rules,
}) {
  final store = rules ?? ReplaceStore.instance;
  return (books ?? BookStore.instance).merge(
    novels,
    onMerged: (book, from) {
      final key = 'book:${book.id}';
      for (final k in from) {
        store.addAll(key, store.rules(k));
        // A book taken in is gone; its replacements went into this one.
        if (k.startsWith('book:')) store.removeBook(k);
      }
    },
  );
}

/// Splits [bookId] back into separate novels and deletes its replacements.
void splitBook(int bookId, {BookStore? books, ReplaceStore? rules}) {
  (books ?? BookStore.instance).split(bookId);
  (rules ?? ReplaceStore.instance).removeBook('book:$bookId');
}

/// Takes [novelId] out of its book. When that leaves one chapter the book
/// comes apart, and its replacements go with it.
void removeFromBook(int novelId, {BookStore? books, ReplaceStore? rules}) {
  final store = books ?? BookStore.instance;
  final book = store.bookOf(novelId);
  if (book == null) return;
  if (store.remove(novelId)) {
    (rules ?? ReplaceStore.instance).removeBook('book:${book.id}');
  }
}

Future<void> openBook(BuildContext context, int bookId) =>
    pushPage<void>(context, (_) => BookPage(bookId: bookId));

/// From a novel's menu: pick the other parts by the same author and put
/// them together, then show the book.
Future<void> startBook(BuildContext context, Novel novel) async {
  final id = await pushPage<int>(
    context,
    (_) => BookPickPage(author: novel.author, initial: novel),
  );
  if (id != null && context.mounted) await openBook(context, id);
}

// ------------------------------------------------------------- book page

/// A book: its chapters in reading order, to read, reorder by dragging,
/// take out, rename, add to or split apart.
class BookPage extends StatefulWidget {
  const BookPage({super.key, required this.bookId, this.books});

  final int bookId;

  /// For tests.
  final BookStore? books;

  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  late final BookStore _books = widget.books ?? BookStore.instance;

  @override
  void initState() {
    super.initState();
    _books.addListener(_changed);
  }

  @override
  void dispose() {
    _books.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  NovelBook? get _book => _books.byId(widget.bookId);

  void _read(Novel n) =>
      openNovel(context, n, heroTag: 'book-${widget.bookId}-${n.id}');

  void _menu(NovelBook b) {
    showActionMenu(
      context,
      title: b.title,
      items: [
        ActionItem('重命名', () => _rename(b), icon: Icons.edit_outlined),
        ActionItem('添加章节', () => _add(b), icon: Icons.add_rounded),
        ActionItem(
          '替换词',
          () => openReplacePage(context, b.chapters.first),
          icon: Icons.find_replace_rounded,
        ),
        ActionItem(
          '拆开这本书',
          () => _split(b),
          icon: Icons.call_split_rounded,
          destructive: true,
        ),
      ],
    );
  }

  Future<void> _rename(NovelBook b) async {
    final title = await showCupertinoDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _RenameDialog(initial: b.title),
    );
    if (title != null) _books.rename(b.id, title);
  }

  Future<void> _add(NovelBook b) async {
    await pushPage<int>(
      context,
      (_) => BookPickPage(author: b.chapters.first.author, bookId: b.id),
    );
  }

  void _split(NovelBook b) {
    final rules = ReplaceStore.instance.rules('book:${b.id}').length;
    showActionMenu(
      context,
      title: rules > 0
          ? '拆开后这 ${b.chapters.length} 篇会变回单独的小说，'
                '这本书的 $rules 条替换词也会删掉'
          : '拆开后这 ${b.chapters.length} 篇会变回单独的小说',
      items: [
        ActionItem('拆开', () {
          splitBook(b.id, books: _books);
          Navigator.of(context).maybePop();
          showToast('已拆开');
        }, destructive: true),
      ],
    );
  }

  void _chapterMenu(NovelBook b, Novel n) {
    HapticFeedback.mediumImpact();
    showActionMenu(
      context,
      title: n.title,
      items: [
        ActionItem(
          '移出这本书',
          () {
            final last = b.chapters.length <= 2;
            removeFromBook(n.id, books: _books);
            if (last) {
              Navigator.of(context).maybePop();
              showToast('只剩一篇，书已拆开');
            }
          },
          icon: Icons.remove_circle_outline_rounded,
          destructive: true,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _book;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                const PageBar(title: '书'),
                if (b != null)
                  Positioned(
                    right: 4,
                    bottom: 0,
                    height: 44,
                    child: BarIconButton(
                      icon: Icons.more_horiz_rounded,
                      semanticLabel: '更多',
                      onTap: () => _menu(b),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: b == null
                  ? Center(
                      child: Text(
                        '这本书已经拆开了',
                        style: TextStyle(
                          fontSize: 14,
                          color: Palette.text(context, 2),
                        ),
                      ),
                    )
                  : _body(context, b),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, NovelBook b) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final words = b.chapters.fold<int>(0, (s, n) => s + n.textLength);
    final last = b.lastRead == null ? -1 : b.indexOf(b.lastRead!);
    final resume = last >= 0 ? b.chapters[last] : b.chapters.first;
    return CustomScrollView(
      physics: pixAlwaysScroll,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Sizes.pageMargin + 4,
              8,
              Sizes.pageMargin + 4,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _rename(b),
                  child: Text(
                    b.title,
                    style: TextStyle(
                      fontSize: 22,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: Palette.text(context, 0),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    if (b.chapters.first.author.name.isNotEmpty)
                      b.chapters.first.author.name,
                    '${b.chapters.length} 章',
                    if (words > 0) wordCount(words),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 13,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
                const SizedBox(height: 16),
                PillButton(
                  label: last >= 0 ? '继续读第 ${last + 1} 章' : '从第 1 章开始读',
                  height: 40,
                  fontSize: 15,
                  onPressed: () => _read(resume),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Sizes.pageMargin),
          sliver: SliverReorderableList(
            itemCount: b.chapters.length,
            onReorderItem: (from, to) => _books.reorder(b.id, from, to),
            proxyDecorator: (child, _, _) => Material(
              color: Colors.transparent,
              elevation: 6,
              shadowColor: Colors.black26,
              borderRadius: BorderRadius.circular(Sizes.radius),
              child: child,
            ),
            itemBuilder: (context, i) {
              final n = b.chapters[i];
              return _ChapterRow(
                key: ValueKey(n.id),
                index: i,
                count: b.chapters.length,
                novel: n,
                current: n.id == b.lastRead,
                onTap: () => _read(n),
                onLongPress: () => _chapterMenu(b, n),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              Sizes.pageMargin + 4,
              10,
              Sizes.pageMargin + 4,
              bottom + 24,
            ),
            child: Text(
              '这几篇当成一本书来读：上一章、下一章按这里的顺序走，替换词对每一章都生效。'
              '拖右边的把手调整顺序，长按一章可以移出。书只存在这台设备上。',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: Palette.text(context, 2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    super.key,
    required this.index,
    required this.count,
    required this.novel,
    required this.current,
    required this.onTap,
    required this.onLongPress,
  });

  final int index;
  final int count;
  final Novel novel;
  final bool current;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(Sizes.radius);
    final radius = BorderRadius.vertical(
      top: index == 0 ? r : Radius.zero,
      bottom: index == count - 1 ? r : Radius.zero,
    );
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: Palette.card(context),
        child: Column(
          children: [
            if (index > 0)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Container(height: 0.5, color: Palette.divider(context)),
              ),
            GestureDetector(
              onLongPress: onLongPress,
              onSecondaryTap: onLongPress,
              child: PressableRow(
                onTap: onTap,
                padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '第 ${index + 1} 章',
                            style: TextStyle(
                              fontSize: 12,
                              color: current
                                  ? Palette.accent
                                  : Palette.text(context, 2),
                              fontWeight: current
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              fontFeatures: tabular,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            novel.title.isEmpty ? '（无标题）' : novel.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: Palette.text(context, 0),
                            ),
                          ),
                          const SizedBox(height: 3),
                          _ChapterMeta(novel: novel),
                        ],
                      ),
                    ),
                    ReorderableDragStartListener(
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          Icons.drag_handle_rounded,
                          size: 22,
                          color: Palette.text(context, 3),
                          semanticLabel: '拖动排序',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterMeta extends StatelessWidget {
  const _ChapterMeta({required this.novel});
  final Novel novel;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ReadingProgress?>(
      valueListenable: NovelProgressStore.instance.of(novel.id),
      builder: (context, p, _) {
        final read = p == null
            ? null
            : p.percent > 0.98
            ? '读完了'
            : '读到 ${(p.percent * 100).round()}%';
        return Text(
          [
            if (novel.textLength > 0) wordCount(novel.textLength),
            if (novel.createDate.millisecondsSinceEpoch > 0)
              shortDate(novel.createDate),
            ?read,
          ].join(' · '),
          style: TextStyle(
            fontSize: 12.5,
            color: Palette.text(context, 2),
            fontFeatures: tabular,
          ),
        );
      },
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _title = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    final t = _title.text.trim();
    if (t.isEmpty) return;
    Navigator.of(context).pop(t);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('书名'),
      content: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: CupertinoTextField(
          controller: _title,
          autofocus: true,
          clearButtonMode: OverlayVisibilityMode.editing,
          style: TextStyle(fontSize: 16, color: Palette.text(context, 0)),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: _save,
          child: const Text('保存'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- pick page

/// Picks novels by [author] to put together: into a new book starting
/// with [initial], or into book [bookId]. Novels of a pixiv series are
/// left out (a series already reads as one). Comes back with the book's
/// id.
class BookPickPage extends StatefulWidget {
  const BookPickPage({
    super.key,
    required this.author,
    this.initial,
    this.bookId,
    this.books,
    this.src,
  });

  final Author author;
  final Novel? initial;
  final int? bookId;

  /// For tests.
  final BookStore? books;
  final PixivSource? src;

  @override
  State<BookPickPage> createState() => _BookPickPageState();
}

class _BookPickPageState extends State<BookPickPage> {
  late final BookStore _books = widget.books ?? BookStore.instance;
  late final PixivSource _src = widget.src ?? source;
  final _scroll = ScrollController();

  final _novels = <Novel>[];
  final _picked = <int, Novel>{};
  String? _next;
  bool _loading = false;
  bool _done = false;
  Object? _error;

  NovelBook? get _target =>
      widget.bookId == null ? null : _books.byId(widget.bookId!);

  @override
  void initState() {
    super.initState();
    final first = widget.initial;
    if (first != null) _picked[first.id] = first;
    _scroll.addListener(_onScroll);
    _more();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.pixels > p.maxScrollExtent - 600) _more();
  }

  Future<void> _more() async {
    if (_loading || _done) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _src.userNovels(widget.author.id, next: _next);
      if (!mounted) return;
      final have = {for (final n in _novels) n.id};
      setState(() {
        _novels.addAll([
          for (final n in page.items)
            if (n.seriesId == null && have.add(n.id)) n,
        ]);
        _next = page.next;
        _done = page.next == null || page.next!.isEmpty;
        _loading = false;
      });
      // A short first page leaves nothing to scroll: keep going.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _onScroll();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _toggle(Novel n) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.remove(n.id) == null) _picked[n.id] = n;
    });
  }

  int get _total => (_target?.chapters.length ?? 0) + _picked.length;

  void _confirm() {
    final target = _target;
    final book = mergeIntoBook([
      ...?target?.chapters,
      ..._picked.values,
    ], books: _books);
    if (book == null) return;
    showToast(target == null ? '已合并成书' : '已加入这本书');
    Navigator.of(context).pop(book.id);
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final ready = _picked.isNotEmpty && _total >= 2;
    final rows = [
      for (final n in _novels)
        if (target == null || target.indexOf(n.id) < 0) n,
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageBar(title: target == null ? '合并成书' : '添加章节'),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                physics: pixAlwaysScroll,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: rows.length + 2,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return _PickNote(
                      target == null
                          ? '从 ${widget.author.name} 的小说里选出同一个故事的几篇，'
                                '合成一本书，按发布时间排好，之后可以拖动调整。'
                                'pixiv 系列本来就是一本，不在这里。'
                          : '选的几篇会按发布时间接在「${target.title}」后面。',
                    );
                  }
                  if (i == rows.length + 1) return _footer(context, rows);
                  final n = rows[i - 1];
                  final other = _books.bookOf(n.id);
                  return _PickRow(
                    novel: n,
                    picked: _picked.containsKey(n.id),
                    note: other == null || other.id == widget.bookId
                        ? null
                        : '在「${other.title}」里，会一起并进来',
                    onTap: () => _toggle(n),
                  );
                },
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                Sizes.pageMargin,
                10,
                Sizes.pageMargin,
                bottom + 10,
              ),
              decoration: BoxDecoration(
                color: Palette.card(context),
                border: Border(
                  top: BorderSide(color: Palette.divider(context), width: 0.5),
                ),
              ),
              child: PillButton(
                label: target == null
                    ? (_picked.length < 2 ? '至少选两篇' : '合并 ${_picked.length} 篇')
                    : (_picked.isEmpty ? '选要加入的篇' : '加入 ${_picked.length} 篇'),
                onPressed: ready ? _confirm : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer(BuildContext context, List<Novel> rows) {
    final style = TextStyle(fontSize: 13, color: Palette.text(context, 2));
    Widget line(String text, {VoidCallback? onTap}) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(child: Text(text, style: style)),
      ),
    );
    if (_error != null) {
      return line(
        _error is NeedLogin ? '登录后才能看到作者的全部小说' : '没加载出来，点这里重试',
        onTap: _error is NeedLogin ? null : _more,
      );
    }
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    // Only the novel the picker was opened from (or nothing) is listed:
    // say so, rather than leave a list that cannot make a book.
    final initial = widget.initial?.id;
    if (_done && rows.every((n) => n.id == initial)) {
      return line(
        _target == null
            ? '${widget.author.name} 没有别的单篇小说可以合并'
            : '${widget.author.name} 没有别的单篇小说可以加入',
      );
    }
    return const SizedBox(height: 8);
  }
}

class _PickNote extends StatelessWidget {
  const _PickNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin + 4,
        4,
        Sizes.pageMargin + 4,
        10,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.5,
          color: Palette.text(context, 2),
        ),
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.novel,
    required this.picked,
    required this.onTap,
    this.note,
  });

  final Novel novel;
  final bool picked;
  final VoidCallback onTap;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final n = novel;
    return PressableRow(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(
        Sizes.pageMargin + 4,
        10,
        Sizes.pageMargin + 4,
        10,
      ),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: picked ? Palette.accent : Colors.transparent,
              border: picked
                  ? null
                  : Border.all(color: Palette.text(context, 3), width: 1.2),
            ),
            child: picked
                ? Icon(Icons.check_rounded, size: 16, color: Palette.onAccent)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  n.title.isEmpty ? '（无标题）' : n.title,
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
                  [
                    shortDate(n.createDate),
                    if (n.textLength > 0) wordCount(n.textLength),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    note!,
                    style: TextStyle(fontSize: 12.5, color: Palette.accent),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
