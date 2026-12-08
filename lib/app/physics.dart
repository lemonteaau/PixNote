import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'motion.dart';

/// iOS scrolling on every platform (§2.2, §4 滚动): bouncing, 0.998/ms
/// deceleration, and the measured overscroll spring (`pullBack`, ζ 1.25, no
/// overshoot) instead of Flutter's default.
class PixScrollPhysics extends BouncingScrollPhysics {
  const PixScrollPhysics({super.parent});

  @override
  PixScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      PixScrollPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => Motion.pullBack;
}

/// Lists that must scroll even when short, so pull-to-refresh always works.
const pixAlwaysScroll =
    PixScrollPhysics(parent: AlwaysScrollableScrollPhysics());

/// Detail pages: no overscroll at the top (it would fight the image and back
/// gestures), the usual bounce at the bottom (§8 详情页滚动).
class TopClampedPhysics extends PixScrollPhysics {
  const TopClampedPhysics({super.parent});

  @override
  TopClampedPhysics applyTo(ScrollPhysics? ancestor) =>
      TopClampedPhysics(parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (value < position.pixels && position.pixels <= position.minScrollExtent) {
      return value - position.pixels;
    }
    if (value < position.minScrollExtent &&
        position.minScrollExtent < position.pixels) {
      return value - position.minScrollExtent;
    }
    return super.applyBoundaryConditions(position, value);
  }
}

/// Pages snap with a spring; a flick of any speed past [minFlingVelocity]
/// turns the page, otherwise it settles on the nearest page (50 %).
class SpringPagePhysics extends PageScrollPhysics {
  const SpringPagePhysics({
    super.parent,
    this.pageSpring = Motion.pagerSpring,
    this.flipVelocity = Motion.pageFlipVelocity,
  });

  final SpringDescription pageSpring;
  final double flipVelocity;

  @override
  SpringPagePhysics applyTo(ScrollPhysics? ancestor) => SpringPagePhysics(
        parent: buildParent(ancestor),
        pageSpring: pageSpring,
        flipVelocity: flipVelocity,
      );

  @override
  SpringDescription get spring => pageSpring;

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final pageSize = position.viewportDimension;
    if (pageSize <= 0) return null;
    final page = position.pixels / pageSize;
    double target;
    if (velocity.abs() > flipVelocity) {
      target = velocity > 0 ? page.floorToDouble() + 1 : page.ceilToDouble() - 1;
    } else {
      target = page.roundToDouble();
    }
    final targetPixels = (target * pageSize)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((targetPixels - position.pixels).abs() < 0.5) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      targetPixels,
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}

/// App-wide scroll behaviour: no glow, no stretch, iOS physics everywhere,
/// trackpads and touch drag lists (mouse uses the wheel).
class PixScrollBehavior extends MaterialScrollBehavior {
  const PixScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const PixScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.unknown,
      };
}
