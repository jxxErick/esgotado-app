import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// Items of the same list are [md] apart; different blocks, [xl].
abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// The corners of cut paper.
abstract final class AppRadii {
  static const sm = Radius.circular(2);
  static const md = Radius.circular(3);
  static const seat = Radius.circular(8);
}

/// The lines that split the planes: there are no shadows.
abstract final class AppLines {
  static const ink = BorderSide(color: AppColors.ink, width: 1.5);
  static const soft = BorderSide(color: AppColors.ruleSoft);
  static const field = BorderSide(color: AppColors.fieldLine, width: 1.5);

  /// Two pixels wide, two pixels away: seen on any color.
  static const focus = BorderSide(
    color: AppColors.ink,
    width: 2,
    strokeAlign: 3,
  );
}

abstract final class AppSizes {
  static const button = 52.0;
  static const field = 48.0;
  static const icon = 24.0;

  /// The least that a finger hits without trouble, by the rules of each system.
  static double fingerOn(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => 44,
    _ => 48,
  };

  /// The side stub of a ticket in a list.
  static const stub = 82.0;

  /// From here on the tabs move to the side, and the margins grow.
  static const wide = 600.0;

  /// A list or a form wider than this is hard to follow with the eyes.
  static const column = 640.0;

  /// A screen lying down has little height to give, and the action goes to the
  /// side. Standing, it is the width that is missing.
  static bool hasActionBeside(Size screen) =>
      screen.width >= wide && screen.width > screen.height;

  /// A list beside what was opened from it.
  static const sideList = 360.0;

  /// A phone lying down is wide enough for the two, but not tall enough.
  static bool hasListBeside(Size screen) =>
      screen.width >= 840 && screen.height >= 480;
}
