import 'package:flutter/animation.dart';

/// Timings, curves and springs (interaction spec §2).
///
/// Every animated thing in the app takes its numbers from here, so the spec
/// and the code stay in step. Section marks point back to the spec.
abstract final class Motion {
  // §2.1 动效
  static const openDetail = Duration(milliseconds: 190);
  static const openDetailCurve = Cubic(0.45, 0.2, 0.55, 1.0);

  /// After a back gesture commits.
  static const closeDetail = Duration(milliseconds: 280);

  /// Back button / Esc: closing faster than opening.
  static const closeDetailButton = Duration(milliseconds: 200);
  static const closeDetailCurve = Cubic(0.35, 0.15, 0.55, 1.0);

  static const openDetailWide = Duration(milliseconds: 400);
  static const dimDetail = 0.5;
  static const backCancel = Duration(milliseconds: 70);

  static const imageFadeIn = Duration(milliseconds: 200);

  static const sheetOpenSpring =
      SpringDescription(mass: 1, stiffness: 5800, damping: 152);
  static const sheetSnapBackSpring =
      SpringDescription(mass: 1, stiffness: 8000, damping: 180);
  static const sheetCloseSpring =
      SpringDescription(mass: 1, stiffness: 2700, damping: 104);
  static const sheetOpen = Duration(milliseconds: 105);
  static const sheetClose = Duration(milliseconds: 140);

  static const menuIn = Duration(milliseconds: 200);
  static const menuOut = Duration(milliseconds: 100);
  static const actionSheet = Duration(milliseconds: 120);

  static const pageChipIn = Duration(milliseconds: 100);
  static const pageChipOut = Duration(milliseconds: 180);
  static const pageChipHold = Duration(seconds: 2);

  /// An image pager turned by its arrow buttons, the keyboard or the mouse
  /// wheel (a drag settles on `carouselSpring` instead).
  static const pageTurn = Duration(milliseconds: 300);
  static const pageTurnCurve = Curves.easeInOut;

  static const channelTap = Duration(milliseconds: 300);

  static const pushPage = Duration(milliseconds: 220);
  static const popPageButton = Duration(milliseconds: 160);
  static const pushParallax = 0.3;

  static const fadeRoute = Duration(milliseconds: 200);
  static const viewerOpen = Duration(milliseconds: 220);
  static const viewerFlyBack = Duration(milliseconds: 250);
  static const viewerSnapBack = Duration(milliseconds: 240);

  static const scrollToTop = Duration(milliseconds: 300);
  static const statusBarScroll = Duration(milliseconds: 600);
  static const hover = Duration(milliseconds: 170);

  // §2.2 弹簧
  static const pullBack =
      SpringDescription(mass: 1, stiffness: 289, damping: 42.5);
  static const pagerSpring =
      SpringDescription(mass: 1, stiffness: 300, damping: 31);
  static const carouselSpring =
      SpringDescription(mass: 1, stiffness: 400, damping: 40);

  // §2.3 阈值
  static const refreshTrigger = 60.0;

  /// Wide-window detail (a floating panel): drag it right to close.
  static const backCommitFraction = 0.15;
  static const backCommitVelocity = 500.0;

  /// Back swipe on full-screen pages (detail on phones, pushed pages):
  /// iOS's interactive pop, which Xiaohongshu uses on the phone
  /// (screenshots from an iPhone Air, 2026-12-06): leave past half the
  /// width, or on a fling right. The thresholds are iOS's own; screenshots
  /// can't show them.
  static const swipeBackCommit = 0.5;
  static const swipeBackFling = 400.0;

  /// Shadow left of a page sliding over another.
  static const edgeShadowWidth = 10.0;
  static const sheetCloseFraction = 0.4;
  static const sheetCloseVelocity = 800.0;
  static const pageFlipVelocity = 300.0;
  static const longPress = Duration(milliseconds: 400);
  static const viewerCloseDistance = 120.0;
  static const viewerCloseVelocity = 800.0;

  /// Mouse wheel notches closer together than this are one flick, and a
  /// flick turns an image pager by one page.
  static const wheelFlickGap = Duration(milliseconds: 200);

  /// How far a mouse moves sideways with the button down before it drags a
  /// carousel's pages: a click that wobbles a little (a touchpad pressed
  /// down) is still a tap.
  static const mousePageSlop = 6.0;

  /// Load the next page when less than this many viewports remain below.
  static const loadMoreViewports = 1.5;
}
