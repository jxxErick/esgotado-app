import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// Tells how far from the sides a page is written: a little, or what is left
/// over from the column when the screen is wide.
class const PageMargins({
  required final Widget Function(BuildContext context, EdgeInsets margins)
  builder,

  /// The widest that the page is written. What has columns of its own takes the
  /// whole screen.
  final double column = AppSizes.column,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wide;
    final least = isWide ? AppSpacing.xl : AppSpacing.lg;
    // On a phone lying down, one of the sides is the camera's.
    final EdgeInsets(:left, :right) = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, room) {
        final spare = room.maxWidth - left - right - column;
        final margin = max(least, spare / 2);
        return builder(
          context,
          .only(left: left + margin, right: right + margin),
        );
      },
    );
  }
}
