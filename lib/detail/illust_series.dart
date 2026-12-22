import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/source.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../author/author_page.dart';
import '../image/pixiv_image.dart';
import '../l10n/l10n.dart';
import '../me/ui.dart';
import '../state/session.dart';
import '../widgets/format.dart';
import 'open.dart';

/// The series on a manga's detail page: its name (opens the list of
/// episodes) and the episodes before and after this one.
class SeriesCard extends StatelessWidget {
  const SeriesCard({
    super.key,
    required this.illust,
    this.neighbours,
    required this.onOpen,
  });

  final Illust illust;

  /// Null while it loads, or when it could not be loaded.
  final SeriesNeighbours? neighbours;

  /// Goes to the episode before or after.
  final ValueChanged<Illust> onOpen;

  @override
  Widget build(BuildContext context) {
    final n = neighbours;
    final order = n?.order;
    final id = illust.seriesId;
    final title = Row(
      children: [
        Icon(
          Icons.collections_bookmark_outlined,
          size: 16,
          color: Palette.text(context, 1),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            l10n.seriesLabel(illust.seriesTitle ?? ''),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: Palette.text(context, 1)),
          ),
        ),
        if (order != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              l10n.episodeN(order),
              style: TextStyle(
                fontSize: 12,
                color: Palette.text(context, 2),
                fontFeatures: tabular,
              ),
            ),
          ),
        if (id != null)
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: Palette.text(context, 3),
          ),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: Palette.feed(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PressableRow(
              onTap: id == null
                  ? null
                  : () => pushPage<void>(
                      context,
                      (_) => IllustSeriesView(
                        seriesId: id,
                        title: illust.seriesTitle ?? '',
                        currentId: illust.id,
                      ),
                    ),
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              child: title,
            ),
            if (n != null && (n.prev != null || n.next != null)) ...[
              Container(height: 0.5, color: Palette.divider(context)),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _Step(work: n.prev, next: false, onOpen: onOpen),
                    ),
                    Container(width: 0.5, color: Palette.divider(context)),
                    Expanded(
                      child: _Step(work: n.next, next: true, onOpen: onOpen),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 上一话 / 下一话, greyed out at either end of the series.
class _Step extends StatelessWidget {
  const _Step({required this.work, required this.next, required this.onOpen});
  final Illust? work;
  final bool next;
  final ValueChanged<Illust> onOpen;

  @override
  Widget build(BuildContext context) {
    final w = work;
    final color = Palette.text(context, w == null ? 3 : 0);
    final text = Column(
      crossAxisAlignment: next
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          next ? l10n.nextEpisode : l10n.prevEpisode,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          w == null
              ? (next ? l10n.isLatestEpisode : l10n.isFirstEpisode)
              : (w.title.isEmpty ? l10n.untitled : w.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: Palette.text(context, 2)),
        ),
      ],
    );
    final arrow = Icon(
      next ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
      size: 20,
      color: color,
    );
    return PressableRow(
      onTap: w == null ? null : () => onOpen(w),
      padding: EdgeInsets.fromLTRB(next ? 12 : 6, 9, next ? 6 : 12, 9),
      child: Row(
        children: [
          if (!next) arrow,
          if (!next) const SizedBox(width: 2),
          Expanded(child: text),
          if (next) const SizedBox(width: 2),
          if (next) arrow,
        ],
      ),
    );
  }
}

/// A manga series: what it is about, a way in at episode 1, and every
/// episode, newest first as on Pixiv. More load as the list scrolls.
class IllustSeriesView extends StatefulWidget {
  const IllustSeriesView({
    super.key,
    required this.seriesId,
    required this.title,
    this.currentId,
    this.src,
  });

  final int seriesId;
  final String title;

  /// The episode the page was opened from; marked in the list.
  final int? currentId;

  /// For tests.
  final PixivSource? src;

  @override
  State<IllustSeriesView> createState() => _IllustSeriesViewState();
}

class _IllustSeriesViewState extends State<IllustSeriesView> {
  final _scroll = ScrollController();
  IllustSeries? _series;
  Illust? _first;
  final _items = <(int, Illust)>[];
  String? _next;
  bool _loading = false;
  bool _failed = false;

  PixivSource get _src => widget.src ?? Session.instance.source;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _failed) return;
    final p = _scroll.position;
    if (p.extentAfter < p.viewportDimension * 1.5) _load();
  }

  Future<void> _load() async {
    final started = _series != null;
    if (_loading || (started && _next == null)) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await _src.illustSeries(widget.seriesId, next: _next);
      if (!mounted) return;
      setState(() {
        _series ??= page.series;
        _first ??= page.first;
        final orders = page.orders;
        final seen = {for (final (_, w) in _items) w.id};
        for (final (i, w) in page.items.indexed) {
          final order = orders != null
              ? orders[i]
              : _series!.total - _items.length;
          if (seen.add(w.id)) _items.add((order, w));
        }
        _next = page.next;
        // Everything is here: the last one is where the series starts.
        if (_next == null && _items.isNotEmpty) _first ??= _items.last.$2;
        _loading = false;
      });
      // A short page may not fill the screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _open(Illust w) {
    if (w.id == widget.currentId) {
      Navigator.of(context).maybePop();
      return;
    }
    openIllust(context, w, heroTag: 'series-${widget.seriesId}-${w.id}');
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

  Widget _retry() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        l10n.loadFailed,
        style: TextStyle(fontSize: 14, color: Palette.text(context, 2)),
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
  );

  Widget _body(BuildContext context) {
    final series = _series;
    if (series == null) {
      return Center(
        child: _failed ? _retry() : const CupertinoActivityIndicator(),
      );
    }
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      controller: _scroll,
      physics: pixAlwaysScroll,
      slivers: [
        SliverToBoxAdapter(child: _column(_header(series))),
        SliverList.builder(
          itemCount: _items.length,
          itemBuilder: (context, i) => _column(_row(i)),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(0, 20, 0, bottom + 24),
            child: Center(
              child: _failed
                  ? _retry()
                  : _loading
                  ? const CupertinoActivityIndicator()
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _column(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Sizes.pageMargin),
        child: child,
      ),
    ),
  );

  Widget _header(IllustSeries s) {
    final author = s.author ?? (_items.isEmpty ? null : _items.first.$2.author);
    final caption = plainText(s.caption).trim();
    final first = _first;
    final title = s.title.isEmpty ? widget.title : s.title;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 22,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: Palette.text(context, 0),
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: author == null
                ? null
                : () => pushPage<void>(
                    context,
                    (_) => AuthorPage(author: author),
                  ),
            child: Text(
              [
                if (author != null && author.name.isNotEmpty) author.name,
                l10n.episodesCount(s.total),
              ].join(' · '),
              style: TextStyle(
                fontSize: 13,
                color: Palette.text(context, 2),
                fontFeatures: tabular,
              ),
            ),
          ),
          if (caption.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              caption,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: Palette.text(context, 1),
              ),
            ),
          ],
          if (first != null) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: PillButton(
                label: l10n.readFromFirst,
                height: 36,
                fontSize: 14,
                horizontalPadding: 18,
                onPressed: () => _open(first),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(int i) {
    final (order, w) = _items[i];
    final current = w.id == widget.currentId;
    const r = Radius.circular(Sizes.radius);
    final label = l10n.episodeN(order);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: i == 0 ? r : Radius.zero,
        bottom: i == _items.length - 1 ? r : Radius.zero,
      ),
      child: ColoredBox(
        color: Palette.card(context),
        child: PressableRow(
          onTap: () => _open(w),
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox.square(
                  dimension: 64,
                  child: w.thumb.isEmpty
                      ? ColoredBox(color: Palette.skeletonOf(context))
                      : NetImage(thumbImage(w.thumb), fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current ? '$label · ${l10n.readingNow}' : label,
                      style: TextStyle(
                        fontSize: 12,
                        color: current
                            ? Palette.accent
                            : Palette.text(context, 2),
                        fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                        fontFeatures: tabular,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      w.title.isEmpty ? l10n.untitled : w.title,
                      maxLines: 1,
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
                        shortDate(w.createDate),
                        if (w.pageCount > 1) l10n.pagesCount(w.pageCount),
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 12,
                        color: Palette.text(context, 2),
                        fontFeatures: tabular,
                      ),
                    ),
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
      ),
    );
  }
}
