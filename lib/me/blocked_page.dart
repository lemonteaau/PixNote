import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/physics.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../author/author_page.dart';
import '../l10n/l10n.dart';
import '../state/blocked.dart';
import '../widgets/action_menu.dart';
import '../widgets/toast.dart';
import 'settings_ui.dart';
import 'ui.dart';

/// The 屏蔽 menu of a work: the work itself, its author, each of its tags.
/// What is blocked already can be let back in here too.
Future<void> showBlockMenu(BuildContext context, Work work) {
  final b = Blocked.instance;
  final (author, tags) = switch (work) {
    IllustWork(:final illust) => (illust.author, illust.tags),
    NovelWork(:final novel) => (novel.author, novel.tags),
  };
  ActionItem item(
    bool on,
    String what,
    IconData icon,
    VoidCallback block,
    VoidCallback unblock,
  ) => ActionItem(
    on ? l10n.unblockThing(what) : l10n.blockThing(what),
    () {
      on ? unblock() : block();
      showToast(on ? l10n.unblocked : l10n.blockedToast);
    },
    icon: on ? Icons.check_rounded : icon,
  );
  return showActionMenu(
    context,
    title: l10n.blockNote,
    items: [
      item(
        b.hasWork(work),
        l10n.thisWork,
        Icons.hide_image_outlined,
        () => b.blockWork(work),
        () => b.unblockWork(work),
      ),
      item(
        b.hasAuthor(author.id),
        l10n.authorNamed(author.name),
        Icons.person_off_outlined,
        () => b.blockAuthor(author),
        () => b.unblockAuthor(author.id),
      ),
      for (final t in tags)
        item(
          b.hasTag(t.name),
          l10n.tagNamed(t.name),
          Icons.tag_rounded,
          () => b.blockTag(t.name),
          () => b.unblockTag(t.name),
        ),
    ],
  );
}

/// Settings → 浏览 → 屏蔽管理.
class BlockedPage extends StatefulWidget {
  const BlockedPage({super.key, this.blocked});

  /// For tests.
  final Blocked? blocked;

  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage> {
  late final _b = widget.blocked ?? Blocked.instance;

  @override
  void initState() {
    super.initState();
    _b.addListener(_changed);
  }

  @override
  void dispose() {
    _b.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _addTag() async {
    final tag = await showCupertinoDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _TagDialog(),
    );
    if (tag != null) _b.blockTag(tag);
  }

  Widget _entry(String label, VoidCallback unblock, {VoidCallback? onTap}) =>
      SettingsRow(
        label: label,
        chevron: false,
        onTap: onTap,
        trailing: PillButton(
          label: l10n.unblock,
          filled: false,
          height: 30,
          fontSize: 13,
          horizontalPadding: 14,
          onPressed: unblock,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    String title(String t) => t.isEmpty ? l10n.untitled : t;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyleFor(context),
      child: Scaffold(
        backgroundColor: Palette.feed(context),
        body: Column(
          children: [
            PageBar(title: l10n.blockManage),
            Expanded(
              child: ListView(
                physics: pixAlwaysScroll,
                padding: EdgeInsets.fromLTRB(0, 8, 0, bottom + 24),
                children: [
                  SettingsGroup(
                    title: l10n.blockedTags,
                    footer: l10n.blockManageNote,
                    children: [
                      SettingsRow(label: l10n.blockAddTag, onTap: _addTag),
                      for (final t in _b.tags.reversed)
                        _entry('#$t', () => _b.unblockTag(t)),
                    ],
                  ),
                  if (_b.authors.isNotEmpty)
                    SettingsGroup(
                      title: l10n.blockedAuthors,
                      children: [
                        for (final a in _b.authors.entries.toList().reversed)
                          _entry(
                            a.value,
                            () => _b.unblockAuthor(a.key),
                            onTap: () => pushPage<void>(
                              context,
                              (_) => AuthorPage(
                                author: Author(id: a.key, name: a.value),
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (_b.illusts.isNotEmpty || _b.novels.isNotEmpty)
                    SettingsGroup(
                      title: l10n.blockedWorks,
                      children: [
                        for (final w in _b.illusts.entries.toList().reversed)
                          _entry(
                            title(w.value),
                            () => _b.unblockIllust(w.key),
                          ),
                        for (final w in _b.novels.entries.toList().reversed)
                          _entry(
                            title(w.value),
                            () => _b.unblockNovel(w.key),
                          ),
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
}

class _TagDialog extends StatefulWidget {
  const _TagDialog();

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    // `#tag` as it is shown elsewhere means the tag.
    final t = _text.text.trim().replaceFirst(RegExp('^[#＃]'), '').trim();
    Navigator.of(context).pop(t.isEmpty ? null : t);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(l10n.blockAddTag),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: _text,
          autofocus: true,
          placeholder: l10n.blockTagHint,
          onSubmitted: (_) => _done(),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: _done,
          child: Text(l10n.block),
        ),
      ],
    );
  }
}
