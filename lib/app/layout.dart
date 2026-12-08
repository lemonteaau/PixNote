import 'package:flutter/widgets.dart';

/// Window classes (interaction spec §1). Layout depends on the
/// window width only, never on the platform or device model.
enum WindowClass {
  compact,
  medium,
  expanded,
  large,
  xlarge;

  static WindowClass of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static WindowClass fromWidth(double w) {
    if (w < 600) return compact;
    if (w < 840) return medium;
    if (w < 1200) return expanded;
    if (w < 1600) return large;
    return xlarge;
  }

  bool get isCompact => this == compact;
  bool get hasRail => index >= expanded.index;
  bool get hasSidebar => index >= large.index;

  /// The split detail layout (artwork + info column) starts at expanded.
  bool get splitDetail => index >= expanded.index;

  int get minColumns => switch (this) {
        compact => 2,
        medium => 3,
        expanded => 3,
        large => 4,
        xlarge => 5,
      };

  int get maxColumns => switch (this) {
        compact => 2,
        medium => 3,
        expanded => 4,
        large => 5,
        xlarge => 6,
      };

  double get targetCardWidth => switch (this) {
        compact => 180,
        medium => 270,
        expanded => 270,
        large => 240,
        xlarge => 250,
      };

  double get gap => index >= expanded.index ? 8 : 5;
}

/// `cols = clamp(floor((contentW + gap) / (targetW + gap)), min, max)`.
int columnsFor(double contentWidth, WindowClass wc) {
  final gap = wc.gap;
  final n = ((contentWidth + gap) / (wc.targetCardWidth + gap)).floor();
  return n.clamp(wc.minColumns, wc.maxColumns);
}

/// Content is capped at about 1760 wide and centred on very large windows.
const maxContentWidth = 1760.0;
