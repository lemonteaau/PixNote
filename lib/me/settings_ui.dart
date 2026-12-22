import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'ui.dart';

/// Rounded white group with a small grey title above it.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.children, this.footer});
  final String title;
  final List<Widget> children;

  /// Small grey note under the group.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Sizes.pageMargin,
            12,
            Sizes.pageMargin,
            4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    color: Palette.text(context, 2),
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(Sizes.radius),
                child: ColoredBox(
                  color: Palette.card(context),
                  child: Column(
                    children: [
                      for (var i = 0; i < children.length; i++) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: Container(
                              height: 0.5,
                              color: Palette.divider(context),
                            ),
                          ),
                        children[i],
                      ],
                    ],
                  ),
                ),
              ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    footer!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Palette.text(context, 2),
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

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.labelColor,
    this.labelLevel = 0,
    this.chevron = true,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? labelColor;
  final int labelLevel;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return PressableRow(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color: labelColor ?? Palette.text(context, labelLevel),
                ),
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  value!,
                  style: TextStyle(
                    fontSize: 14,
                    color: Palette.text(context, 2),
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ?trailing,
            if (onTap != null && chevron)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: Palette.text(context, 3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
