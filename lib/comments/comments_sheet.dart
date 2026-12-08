import 'dart:async';

import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app/theme.dart';
import '../feed/waterfall.dart' show PullSpinner;
import '../image/pixiv_image.dart';
import '../state/session.dart';
import '../widgets/format.dart';
import '../widgets/sheet.dart';
import '../l10n/l10n.dart';

// Comments look like Xiaohongshu's (measured on an iPhone Air screenshot,
// 2026-12-06): avatar 36 at x 16, text column at x 64; nickname and text
// 14 pt, the nickname a light grey; the date 13 pt; replies indented under
// the text column with a 24 pt avatar, folded behind 展开回复. Pixiv has no
// comment likes, locations or reply counts, so those are left out. Read
// only.

/// Comments in a bottom sheet (§13): the sheet opens first, the list loads
/// inside it (a spinner only if it takes over 150 ms), no per-row entrance
/// animation.
Future<void> showComments(
  BuildContext context, {
  required int id,
  required bool novel,
  int? count,
  int? authorId,
}) {
  return showPixSheet<void>(
    context,
    header: _Header(count: count),
    builder: (context, scroll) =>
        _CommentList(id: id, novel: novel, authorId: authorId, scroll: scroll),
  );
}

Future<PageOf<Comment>> _roots(int id, bool novel, String? next) => novel
    ? source.novelComments(id, next: next)
    : source.illustComments(id, next: next);

String _countLabel(int? n) =>
    n == null || n == 0 ? l10n.comments : l10n.commentsTotal(n);

class _Header extends StatelessWidget {
  const _Header({this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Center(
        child: Text(
          _countLabel(count),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Palette.text(context, 0),
          ),
        ),
      ),
    );
  }
}

class _CommentList extends StatefulWidget {
  const _CommentList({
    required this.id,
    required this.novel,
    required this.scroll,
    this.authorId,
  });
  final int id;
  final bool novel;
  final int? authorId;
  final ScrollController scroll;

  @override
  State<_CommentList> createState() => _CommentListState();
}

class _CommentListState extends State<_CommentList> {
  final _items = <Comment>[];
  String? _next;
  bool _loading = false;
  bool _done = false;
  bool _showSpinner = false;
  Object? _error;
  Timer? _spinnerTimer;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _spinnerTimer?.cancel();
    widget.scroll.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final p = widget.scroll.position;
    if (p.extentAfter < p.viewportDimension) _load();
  }

  Future<void> _load() async {
    if (_loading || _done) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    if (_items.isEmpty) {
      _spinnerTimer = Timer(const Duration(milliseconds: 150), () {
        if (mounted && _loading) setState(() => _showSpinner = true);
      });
    }
    try {
      final page = await _roots(widget.id, widget.novel, _next);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _next = page.next;
        _done = page.next == null || page.items.isEmpty;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _spinnerTimer?.cancel();
      if (mounted) {
        setState(() {
          _loading = false;
          _showSpinner = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 13, color: Palette.text(context, 2));
    if (_items.isEmpty) {
      Widget child;
      if (_error != null) {
        child = GestureDetector(
          onTap: _load,
          child: Text(l10n.notLoadedTapRetry, style: muted),
        );
      } else if (_loading) {
        child = _showSpinner ? const PullSpinner() : const SizedBox.shrink();
      } else {
        child = Text(l10n.noComments, style: muted);
      }
      return ListView(
        controller: widget.scroll,
        children: [SizedBox(height: 160, child: Center(child: child))],
      );
    }
    return ListView.builder(
      controller: widget.scroll,
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 16,
        top: 12,
      ),
      itemCount: _items.length + 1,
      itemBuilder: (context, i) {
        if (i == _items.length) {
          return SizedBox(
            height: 48,
            child: Center(
              child: _error != null
                  ? GestureDetector(
                      onTap: _load,
                      child: Text(l10n.loadFailedTapRetry, style: muted),
                    )
                  : _loading
                  ? const PullSpinner(size: 14)
                  : Text(_done ? l10n.endOfList : '', style: muted),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: CommentTile(
            key: ValueKey(_items[i].id),
            comment: _items[i],
            novel: widget.novel,
            authorId: widget.authorId,
          ),
        );
      },
    );
  }
}

/// The first few comments under a work, as Xiaohongshu shows them under a
/// note; the rest are in the sheet. Nothing is fetched for a work Pixiv says
/// has no comments.
class CommentPreview extends StatefulWidget {
  const CommentPreview({
    super.key,
    required this.id,
    required this.novel,
    this.count,
    this.authorId,
    this.max = 3,
  });

  final int id;
  final bool novel;
  final int? count;
  final int? authorId;
  final int max;

  @override
  State<CommentPreview> createState() => _CommentPreviewState();
}

class _CommentPreviewState extends State<CommentPreview> {
  List<Comment>? _items;
  bool _more = false;
  Object? _error;

  bool get _none => widget.count == 0;

  @override
  void initState() {
    super.initState();
    if (!_none) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await _roots(widget.id, widget.novel, null);
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _more = page.items.length > widget.max || page.next != null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _openAll() => showComments(
    context,
    id: widget.id,
    novel: widget.novel,
    count: widget.count,
    authorId: widget.authorId,
  );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 13, color: Palette.text(context, 2));
    final items = _items;
    Widget body;
    if (_none || (items != null && items.isEmpty)) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Text(l10n.noComments, style: muted),
      );
    } else if (_error != null) {
      body = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _load,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Text(l10n.commentsNotLoaded, style: muted),
        ),
      );
    } else if (items == null) {
      body = const SizedBox(
        height: 64,
        child: Center(child: PullSpinner(size: 14)),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in items.take(widget.max))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: CommentTile(
                key: ValueKey(c.id),
                comment: c,
                novel: widget.novel,
                authorId: widget.authorId,
              ),
            ),
          if (_more)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _openAll,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(64, 0, 16, 20),
                child: Row(
                  children: [
                    Text(
                      widget.count == null || widget.count! <= widget.max
                          ? l10n.viewAllComments
                          : l10n.viewAllCommentsCount(widget.count!),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Palette.text(context, 1),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Palette.text(context, 2),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _none ? null : _openAll,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Text(
              _countLabel(widget.count),
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: Palette.text(context, 0),
              ),
            ),
          ),
        ),
        body,
      ],
    );
  }
}

/// One comment: avatar, nickname (with 作者 when the work's author wrote
/// it), text or stamp, date; a top-level one also unfolds its replies.
class CommentTile extends StatefulWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.novel,
    this.authorId,
    this.reply = false,
  });

  final Comment comment;
  final bool novel;
  final int? authorId;
  final bool reply;

  @override
  State<CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<CommentTile> {
  final _replies = <Comment>[];
  String? _next;
  bool _opened = false;
  bool _loading = false;
  Object? _error;

  Future<void> _loadReplies() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await source.commentReplies(
        widget.comment.id,
        novel: widget.novel,
        next: _next,
      );
      if (!mounted) return;
      setState(() {
        _opened = true;
        _replies.addAll(page.items);
        _next = page.items.isEmpty ? null : page.next;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.comment;
    final reply = widget.reply;
    final avatar = reply ? 24.0 : 36.0;
    final isAuthor = widget.authorId != null && c.author.id == widget.authorId;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Xiaohongshu's nicknames are lighter than the date (≈32% black).
    final nameColor = dark ? const Color(0x61FFFFFF) : const Color(0x52000000);
    final showMore = !reply && c.hasReplies && (!_opened || _next != null);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipOval(
          child: SizedBox.square(
            dimension: avatar,
            child: c.author.avatar.isEmpty
                ? ColoredBox(color: Palette.skeletonOf(context))
                : NetImage(thumbImage(c.author.avatar)),
          ),
        ),
        SizedBox(width: reply ? 8 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      c.author.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: nameColor,
                      ),
                    ),
                  ),
                  if (isAuthor) const _AuthorChip(),
                ],
              ),
              const SizedBox(height: 3),
              if (c.stampUrl != null)
                SizedBox.square(
                  dimension: 72,
                  child: NetImage(
                    thumbImage(c.stampUrl!),
                    fit: BoxFit.contain,
                    placeholder: Colors.transparent,
                  ),
                )
              else
                Text(
                  c.text,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Palette.text(context, 0),
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                shortDate(c.date),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Palette.text(context, 2),
                  fontFeatures: tabular,
                ),
              ),
              for (final r in _replies)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CommentTile(
                    key: ValueKey(r.id),
                    comment: r,
                    novel: widget.novel,
                    authorId: widget.authorId,
                    reply: true,
                  ),
                ),
              if (showMore || _error != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _loadReplies,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 2),
                    child: Row(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(left: 8, right: 8),
                          width: 24,
                          height: 0.5,
                          color: Palette.text(context, 3),
                        ),
                        Text(
                          _error != null
                              ? l10n.repliesNotLoaded
                              : _loading
                              ? l10n.loadingEllipsis
                              : _opened
                              ? l10n.moreReplies
                              : l10n.showReplies,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: Palette.text(context, 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 作者, after the nickname when the work's author replies.
class _AuthorChip extends StatelessWidget {
  const _AuthorChip();

  @override
  Widget build(BuildContext context) {
    final accent = Palette.accent;
    return Container(
      margin: const EdgeInsets.only(left: 6),
      height: 17,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.5),
      ),
      child: Text(
        l10n.author,
        style: TextStyle(
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w500,
          color: accent,
        ),
      ),
    );
  }
}
