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
import '../widgets/format.dart';
import 'book_page.dart' show ChapterMeta;
import 'book_text.dart';
import '../l10n/l10n.dart';
import 'offline.dart';
import 'offline_page.dart';

/// From the series bar on a reading page: the series' chapters, to pick
/// one. Tapping the chapter being read goes back to it.
Future<void> openSeries(BuildContext context, Novel from) {
  final id = from.seriesId;
  if (id == null) return Future.value();
  return pushPage<void>(
    context,
    (_) => SeriesPage(
      seriesId: id,
      title: from.seriesTitle ?? '',
      currentId: from.id,
    ),
  );
}

/// A Pixiv series as a chapter list, in reading order.
class SeriesPage extends StatefulWidget {
  const SeriesPage({
    super.key,
    required this.seriesId,
    required this.title,
    this.currentId,
    this.source,
    this.signedIn,
    this.shelf,
  });

  final int seriesId;
  final String title;

  /// Lists this saved shelf instead of a series: a book that has since come
  /// apart.
  final OfflineShelf? shelf;

  /// The novel the page was opened from; marked in the list.
  final int? currentId;

  /// For tests.
  final PixivSource? source;

  /// For tests; defaults to the session's. Signed out, Pixiv leaves out
  /// the chapters a guest may not read, so positions are not chapter
  /// numbers.
  final bool? signedIn;

  @override
  State<SeriesPage> createState() => _SeriesPageState();
}

class _SeriesPageState extends State<SeriesPage> {
  List<Novel>? _chapters;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final shelf = widget.shelf;
    if (shelf != null) {
      _chapters = shelf.novels;
      return;
    }
    setState(() => _failed = false);
    try {
      final all = await allSeriesNovels(
        widget.source ?? Session.instance.source,
        widget.seriesId,
      );
      if (mounted) setState(() => _chapters = all);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _read(Novel n) {
    if (n.id == widget.currentId) {
      Navigator.of(context).maybePop();
      return;
    }
    openNovel(context, n, heroTag: 'series-${widget.seriesId}-${n.id}');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageBar(title: l10n.series),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final list = _chapters;
    if (list == null) {
      return Center(
        child: _failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.loadFailed,
                    style: TextStyle(
                      fontSize: 14,
                      color: Palette.text(context, 2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  PillButton(
                    label: l10n.retry,
                    filled: false,
                    height: 34,
                    fontSize: 14,
                    onPressed: _load,
                  ),
                ],
              )
            : const CupertinoActivityIndicator(),
      );
    }
    final bottom = MediaQuery.paddingOf(context).bottom;
    final words = list.fold<int>(0, (s, n) => s + n.textLength);
    final author = list.isEmpty ? '' : list.first.author.name;
    final numbered = widget.signedIn ?? Session.instance.signedIn;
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
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Palette.text(context, 0),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    if (author.isNotEmpty) author,
                    l10n.chaptersCount(list.length),
                    if (words > 0) wordCount(words),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 13,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
                if (widget.shelf == null) ...[
                  const SizedBox(height: 12),
                  OfflineButton(
                    shelfKey: OfflineShelf.seriesKey(widget.seriesId),
                    onSave: () => saveSeriesOffline(
                      widget.seriesId,
                      widget.title,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            Sizes.pageMargin,
            0,
            Sizes.pageMargin,
            numbered ? bottom + 24 : 10,
          ),
          sliver: SliverList.builder(
            itemCount: list.length,
            itemBuilder: (context, i) => _SeriesRow(
              index: i,
              count: list.length,
              numbered: numbered,
              novel: list[i],
              current: list[i].id == widget.currentId,
              onTap: () => _read(list[i]),
            ),
          ),
        ),
        if (!numbered)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Sizes.pageMargin + 4,
                4,
                Sizes.pageMargin + 4,
                bottom + 24,
              ),
              child: Text(
                l10n.seriesGuestNote,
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

class _SeriesRow extends StatelessWidget {
  const _SeriesRow({
    required this.index,
    required this.count,
    required this.numbered,
    required this.novel,
    required this.current,
    required this.onTap,
  });

  final int index;
  final int count;
  final bool numbered;
  final Novel novel;
  final bool current;
  final VoidCallback onTap;

  /// 第 N 章, and whether it is the one being read.
  String? get _label {
    final n = numbered ? l10n.chapterN(index + 1) : null;
    if (!current) return n;
    return n == null ? l10n.readingNow : '$n · ${l10n.readingNow}';
  }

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
            PressableRow(
              onTap: onTap,
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_label case final label?) ...[
                          Text(
                            label,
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
                        ],
                        Text(
                          novel.title.isEmpty ? l10n.untitled : novel.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Palette.text(context, 0),
                          ),
                        ),
                        const SizedBox(height: 3),
                        ChapterMeta(novel: novel),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: Palette.text(context, 3),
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
