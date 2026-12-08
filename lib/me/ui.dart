import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../l10n/l10n.dart';

// Small pieces shared by the 我的 tab, settings and login. Toasts and
// confirm menus use the app-wide lib/widgets/toast.dart and action_menu.dart.

/// A row that greys a little while pressed (on at once, off in 150 ms):
/// list rows give feedback without a ripple.
class PressableRow extends StatefulWidget {
  const PressableRow({
    super.key,
    required this.child,
    this.onTap,
    this.height,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double? height;
  final EdgeInsetsGeometry padding;

  @override
  State<PressableRow> createState() => _PressableRowState();
}

class _PressableRowState extends State<PressableRow> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: _down ? Duration.zero : const Duration(milliseconds: 150),
          height: widget.height,
          padding: widget.padding,
          color: _down
              ? (dark ? Colors.white : Colors.black).withValues(alpha: 0.05)
              : (dark ? Colors.white : Colors.black).withValues(alpha: 0),
          child: widget.child,
        ),
      ),
    );
  }
}

/// 44-high bar under the status bar with a back chevron and a title, for
/// pushed pages (settings, login).
class PageBar extends StatelessWidget {
  const PageBar({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: SizedBox(
        height: 44,
        child: Stack(
          children: [
            if (title != null)
              Center(
                child: Text(
                  title!,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Palette.text(context, 0),
                  ),
                ),
              ),
            Positioned(
              left: 4,
              top: 0,
              bottom: 0,
              child: BarIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                semanticLabel: l10n.back,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 44 × 44 icon target that dims while pressed.
class BarIconButton extends StatelessWidget {
  const BarIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.semanticLabel,
    this.size = 24,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      pressedOpacity: 0.4,
      onPressed: onTap,
      child: Icon(icon,
          size: size,
          color: Palette.text(context, 0),
          semanticLabel: semanticLabel),
    );
  }
}

/// Capsule button (§2.4: buttons are pills). Filled with the accent, or a
/// thin outline. [busy] shows a small spinner and blocks taps.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = true,
    this.busy = false,
    this.height = 44,
    this.fontSize = 16,
    this.horizontalPadding = 24,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final bool busy;
  final double height;
  final double fontSize;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = filled ? Palette.onAccent : Palette.text(context, 0);
    final shape = BorderRadius.circular(999);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(0, height),
      pressedOpacity: 0.6,
      onPressed: enabled ? onPressed : null,
      child: AnimatedOpacity(
        opacity: enabled || busy ? 1 : 0.45,
        duration: const Duration(milliseconds: 150),
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          decoration: BoxDecoration(
            color: filled ? Palette.accent : null,
            borderRadius: shape,
            border: filled
                ? null
                : Border.all(color: Palette.text(context, 3), width: 0.8),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy) ...[
                SizedBox.square(
                  dimension: fontSize - 2,
                  child: CircularProgressIndicator(strokeWidth: 1.6, color: fg),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    color: fg,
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

/// Status bar icons that read on the page background.
SystemUiOverlayStyle overlayStyleFor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
