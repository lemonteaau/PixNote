import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import '../feed/feed.dart';
import '../l10n/l10n.dart';
import '../state/settings.dart';
import '../widgets/format.dart';
import '../widgets/sheet.dart';
import 'search_results.dart';

/// 筛选 on the right of the 插画 / 小说 tabs. It belongs to the novel tab,
/// so it fades in as the pager moves there ([page] 0 → 1). Orange while a
/// limit is set.
class NovelFilterButton extends StatelessWidget {
  const NovelFilterButton({super.key, required this.pager});

  final PageController pager;

  double _page() {
    if (pager.hasClients && pager.position.haveDimensions) {
      return pager.page ?? pager.initialPage.toDouble();
    }
    return pager.initialPage.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([pager, ResultFeeds.novelFilterChanged]),
      builder: (context, _) {
        final t = _page().clamp(0.0, 1.0);
        final on = novelSearchFiltered;
        final color = on ? Palette.accent : Palette.text(context, 1);
        return IgnorePointer(
          ignoring: t < 0.5,
          child: Opacity(
            opacity: t,
            child: Semantics(
              button: true,
              label: l10n.novelFilterTitle,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showNovelFilter(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.tune_rounded, size: 17, color: color),
                        const SizedBox(width: 3),
                        Text(
                          l10n.filter,
                          style: TextStyle(
                            fontSize: 13,
                            color: color,
                            fontWeight: on ? FontWeight.w600 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Minimum length and bookmarks for novel search results. Choices apply as
/// they are tapped: the list filters again in place behind the sheet.
Future<void> showNovelFilter(BuildContext context) {
  final s = Settings.instance;
  return showPixSheet<void>(
    context,
    heightFactor: 0.5,
    header: const _Header(),
    builder: (context, scroll) => ListView(
      controller: scroll,
      padding: EdgeInsets.fromLTRB(
        Sizes.pageMargin,
        4,
        Sizes.pageMargin,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Choices(
          title: l10n.filterMinChars,
          value: s.novelMinChars,
          choices: Settings.novelMinCharsChoices,
          label: (n) => n == 0 ? l10n.filterAny : wordCount(n),
        ),
        const SizedBox(height: 20),
        _Choices(
          title: l10n.filterMinBookmarks,
          value: s.novelMinBookmarks,
          choices: Settings.novelMinBookmarksChoices,
          label: (n) => n == 0 ? l10n.filterAny : compactCount(n),
          icon: Icons.favorite_rounded,
        ),
        const SizedBox(height: 24),
        Text(
          l10n.filterNote,
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: Palette.text(context, 2),
          ),
        ),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header();

  void _reset() {
    HapticFeedback.selectionClick();
    Settings.instance.novelMinChars.value = 0;
    Settings.instance.novelMinBookmarks.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    // The sheet centres its header: without a width the Stack would be as
    // narrow as the title, with 重置 drawn over it.
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            l10n.novelFilterTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Palette.text(context, 0),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: ListenableBuilder(
              listenable: ResultFeeds.novelFilterChanged,
              builder: (context, _) {
                final on = novelSearchFiltered;
                return IgnorePointer(
                  ignoring: !on,
                  child: AnimatedOpacity(
                    opacity: on ? 1 : 0,
                    duration: Motion.hover,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _reset,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Sizes.pageMargin,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            l10n.filterReset,
                            style: TextStyle(
                              fontSize: 14,
                              color: Palette.text(context, 1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.title,
    required this.value,
    required this.choices,
    required this.label,
    this.icon,
  });

  final String title;
  final ValueNotifier<int> value;
  final List<int> choices;
  final String Function(int) label;

  /// Shown before every choice but 不限.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Palette.text(context, 1),
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<int>(
          valueListenable: value,
          builder: (context, v, _) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in choices)
                _Chip(
                  label: label(c),
                  icon: c == 0 ? null : icon,
                  selected: c == v,
                  onTap: () {
                    if (c == v) return;
                    HapticFeedback.selectionClick();
                    value.value = c;
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Palette.accent;
    final fg = selected ? accent : Palette.text(context, 1);
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: Motion.hover,
            height: 32,
            constraints: const BoxConstraints(minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: 0.12)
                  : Palette.skeletonOf(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? accent : Colors.transparent,
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 12, color: fg),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: fg,
                    fontWeight: selected ? FontWeight.w600 : null,
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
