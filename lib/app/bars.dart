import 'package:flutter/widgets.dart';

import '../state/settings.dart';

/// Settings → 外观 → 滚动时收起顶栏和底栏: scrolling a list down tucks
/// away the home header and the bottom tab bar; a short scroll back up, or
/// reaching the top, brings them back.
///
/// The shell feeds every vertical scroll of the tab on screen through
/// [onScroll]; the home header and the bottom bar animate on [hidden].
class Bars {
  Bars._();

  /// Whether the bars are tucked away. Always false while the setting is
  /// off.
  static final hidden = ValueNotifier<bool>(false);

  /// How far a list must keep moving one way before the bars follow, so a
  /// finger resting on the screen doesn't make them flicker.
  static const threshold = 24.0;

  /// Near the top the bars stay: hiding them there would only uncover the
  /// list's own top padding.
  static const minOffset = 120.0;

  static const duration = Duration(milliseconds: 220);

  static double _run = 0;
  static bool _listening = false;

  /// For a NotificationListener<ScrollNotification>; never stops the
  /// notification.
  static bool onScroll(ScrollNotification n) {
    if (!_listening) {
      _listening = true;
      Settings.instance.hideBarsOnScroll.addListener(() {
        if (!Settings.instance.hideBarsOnScroll.value) show();
      });
    }
    if (!Settings.instance.hideBarsOnScroll.value) return false;
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is! ScrollUpdateNotification) return false;
    final m = n.metrics;
    if (m.pixels <= m.minScrollExtent + minOffset) {
      show();
      return false;
    }
    // The bounce past the end moves back up on its own; that is not the
    // user asking for the bars.
    if (m.pixels >= m.maxScrollExtent) return false;
    final d = n.scrollDelta ?? 0;
    if (d == 0) return false;
    if ((d > 0) != (_run > 0)) _run = 0;
    _run += d;
    if (_run > threshold) {
      hidden.value = true;
    } else if (_run < -threshold) {
      hidden.value = false;
    }
    return false;
  }

  /// Brings the bars back, e.g. on switching tabs.
  static void show() {
    _run = 0;
    hidden.value = false;
  }
}

/// Animates 0 (shown) → 1 (hidden) with [Bars.hidden].
mixin BarsAnimation<T extends StatefulWidget>
    on State<T>, TickerProviderStateMixin<T> {
  late final AnimationController barsController = AnimationController(
    vsync: this,
    duration: Bars.duration,
    value: Bars.hidden.value ? 1 : 0,
  );
  late final Animation<double> bars = CurvedAnimation(
    parent: barsController,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic.flipped,
  );

  @override
  void initState() {
    super.initState();
    Bars.hidden.addListener(_barsChanged);
  }

  @override
  void dispose() {
    Bars.hidden.removeListener(_barsChanged);
    barsController.dispose();
    super.dispose();
  }

  void _barsChanged() {
    if (Bars.hidden.value) {
      barsController.forward();
    } else {
      barsController.reverse();
    }
  }
}
