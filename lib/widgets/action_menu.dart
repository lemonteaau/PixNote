import 'package:flutter/material.dart';

import '../app/motion.dart';
import '../app/theme.dart';
import '../l10n/l10n.dart';

class ActionItem {
  const ActionItem(this.label, this.onTap,
      {this.icon, this.destructive = false, this.fontFallback});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool destructive;

  /// Overrides the app's CJK fallback, for a label in another language.
  final List<String>? fontFallback;
}

/// Bottom action menu (long press / right click / "more", §4, §13): barrier
/// in 200 ms and out 100 ms, the panel rises with it. On wide windows it
/// sits centred instead of edge to edge.
Future<void> showActionMenu(BuildContext context,
    {String? title, required List<ActionItem> items}) {
  return Navigator.of(context).push(_MenuRoute(title: title, items: items));
}

class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({required this.title, required this.items});
  final String? title;
  final List<ActionItem> items;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.2);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => l10n.close;

  @override
  Duration get transitionDuration => Motion.menuIn;

  @override
  Duration get reverseTransitionDuration => Motion.menuOut;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.12), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? Palette.cardBgDark : Colors.white;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    Widget row(ActionItem it) => _Row(
          item: it,
          onTap: () {
            Navigator.of(context).pop();
            it.onTap();
          },
        );
    final panel = Material(
      color: bg,
      borderRadius: wide
          ? BorderRadius.circular(Sizes.radius)
          : const BorderRadius.vertical(top: Radius.circular(Sizes.radius)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                title!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Palette.text(context, 2)),
              ),
            ),
          // Long menus (a work's tags) scroll; 取消 stays in reach.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [for (final it in items) row(it)],
              ),
            ),
          ),
          Container(height: 8, color: Palette.feed(context)),
          _Row(
            item: ActionItem(l10n.cancel, () {}),
            onTap: () => Navigator.of(context).pop(),
          ),
          SizedBox(height: wide ? 0 : bottom),
        ],
      ),
    );
    return Align(
      alignment: wide ? Alignment.center : Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: wide ? 360 : double.infinity,
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: panel,
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.item, required this.onTap});
  final ActionItem item;
  final VoidCallback onTap;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final color = it.destructive ? const Color(0xFFE5484D) : Palette.text(context, 0);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: Container(
          height: 54,
          color: _down ? Palette.text(context, 3).withValues(alpha: 0.12) : null,
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (it.icon != null) ...[
                Icon(it.icon, size: 20, color: color),
                const SizedBox(width: 8),
              ],
              Text(
                it.label,
                style: TextStyle(
                  fontSize: 16,
                  color: color,
                  fontFamilyFallback: it.fontFallback,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
