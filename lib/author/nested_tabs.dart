import 'package:flutter/widgets.dart';

/// The scroll controller of one tab inside a [NestedScrollView] whose body
/// pages between several lists (author page).
///
/// NestedScrollView moves every list attached to its inner controller
/// together, so a kept-alive tab off screen would scroll along with the one
/// in view. This controller creates its positions through the inner
/// controller but attaches them to it only while [active]; an inactive tab
/// keeps its own offset until it comes back. It also gives the list a
/// controller with exactly one position, which [Waterfall] needs.
class NestedTabScrollController extends ScrollController {
  NestedTabScrollController(this.inner, {this._active = false});

  /// `PrimaryScrollController.of(context)` inside the NestedScrollView body.
  final ScrollController inner;
  bool _active;

  bool get active => _active;

  set active(bool value) {
    if (value == _active) return;
    _active = value;
    for (final p in positions) {
      if (value) {
        inner.attach(p);
      } else {
        inner.detach(p);
      }
    }
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => inner.createScrollPosition(physics, context, oldPosition);

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    if (_active) inner.attach(position);
  }

  @override
  void detach(ScrollPosition position) {
    if (_active) inner.detach(position);
    super.detach(position);
  }
}
