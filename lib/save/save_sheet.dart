import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../app/theme.dart';
import '../image/pixiv_image.dart';
import '../l10n/l10n.dart';
import '../me/ui.dart';
import '../widgets/action_menu.dart';
import '../widgets/sheet.dart';
import 'save.dart';

/// The save and share rows of an illustration's menus. [page] is the one on
/// screen, where there is one; [onPick] replaces opening the page picker.
List<ActionItem> saveItems(
  BuildContext context,
  Illust illust, {
  int? page,
  VoidCallback? onPick,
}) {
  if (illust.isUgoira) {
    return [
      ActionItem(
        l10n.saveGif,
        () => saveUgoira(illust),
        icon: Icons.gif_box_outlined,
      ),
    ];
  }
  if (illust.pageCount <= 1) {
    return [
      ActionItem(
        l10n.saveOriginal,
        () => savePages(illust),
        icon: Icons.download_rounded,
      ),
    ];
  }
  return [
    if (page != null)
      ActionItem(
        l10n.saveThisPage,
        () => savePages(illust, pages: [page]),
        icon: Icons.download_rounded,
      ),
    ActionItem(
      l10n.savePagesOf(illust.pageCount),
      onPick ?? () => showSaveSheet(context, illust),
      icon: page == null
          ? Icons.download_rounded
          : Icons.photo_library_outlined,
    ),
  ];
}

/// Long press or ⋯ in the full-screen viewer.
Future<void> showPictureMenu(
  BuildContext context,
  Illust illust, {
  required int page,
}) {
  HapticFeedback.mediumImpact();
  return showActionMenu(
    context,
    items: [
      ...saveItems(context, illust, page: page),
      ActionItem(
        illust.isUgoira ? l10n.shareGif : l10n.sharePicture,
        () => sharePicture(context, illust, page: page),
        icon: Icons.ios_share_rounded,
      ),
    ],
  );
}

/// Which pages of a work to save. All of them are picked to begin with.
Future<void> showSaveSheet(BuildContext context, Illust illust) =>
    showPixSheet<void>(
      context,
      builder: (context, scroll) =>
          SavePicker(illust: illust, scroll: scroll),
    );

class SavePicker extends StatefulWidget {
  const SavePicker({super.key, required this.illust, this.scroll});
  final Illust illust;
  final ScrollController? scroll;

  @override
  State<SavePicker> createState() => _SavePickerState();
}

class _SavePickerState extends State<SavePicker> {
  late Illust _illust = widget.illust;
  late final _picked = {for (var i = 0; i < _count; i++) i};
  bool _failed = false;

  int get _count => widget.illust.pageCount;
  bool get _ready => _illust.pages.length >= _count;

  @override
  void initState() {
    super.initState();
    if (!_ready) _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final full = await completeIllust(widget.illust);
      if (mounted) setState(() => _illust = full);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _toggle(int i) {
    HapticFeedback.selectionClick();
    setState(() => _picked.contains(i) ? _picked.remove(i) : _picked.add(i));
  }

  void _save() {
    Navigator.of(context).pop();
    savePages(_illust, pages: _picked.toList()..sort());
  }

  @override
  Widget build(BuildContext context) {
    final all = _picked.length == _count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  l10n.saveOriginal,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Palette.text(context, 0),
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() {
                  all
                      ? _picked.clear()
                      : _picked.addAll([for (var i = 0; i < _count; i++) i]);
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    all ? l10n.selectNone : l10n.selectAll,
                    style: TextStyle(
                      fontSize: 14,
                      color: Palette.text(context, 1),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            controller: widget.scroll,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: _count,
            itemBuilder: _page,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            8 + MediaQuery.paddingOf(context).bottom,
          ),
          child: _failed
              ? PillButton(
                  label: l10n.retry,
                  filled: false,
                  onPressed: _load,
                )
              : PillButton(
                  label: all
                      ? l10n.saveAllPages(_count)
                      : l10n.saveSomePages(_picked.length),
                  busy: !_ready,
                  onPressed: _picked.isEmpty ? null : _save,
                ),
        ),
      ],
    );
  }

  Widget _page(BuildContext context, int i) {
    final on = _picked.contains(i);
    final pages = _illust.pages;
    return Semantics(
      button: true,
      selected: on,
      label: '${i + 1}',
      child: GestureDetector(
        onTap: () => _toggle(i),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Palette.skeletonOf(context)),
              if (i < pages.length && pages[i].thumb.isNotEmpty)
                NetImage(thumbImage(pages[i].thumb), fit: BoxFit.cover),
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                color: Colors.black.withValues(alpha: on ? 0 : 0.35),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on
                        ? Palette.accent
                        : Colors.black.withValues(alpha: 0.25),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: on
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Colors.white,
                        )
                      : null,
                ),
              ),
              Positioned(
                left: 6,
                bottom: 5,
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black87)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
