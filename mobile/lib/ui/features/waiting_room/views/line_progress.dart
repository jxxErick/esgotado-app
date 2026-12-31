import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';

/// How much of the line is behind the person. The words around it say it too.
class const LineProgress(
  /// From 0 to 1.
  final double progress, {
  super.key,
}) extends StatelessWidget {
  static const _height = 12.0;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: .foreground,
    decoration: const BoxDecoration(
      border: .fromBorderSide(AppLines.ink),
      borderRadius: .all(AppRadii.sm),
    ),
    child: SizedBox(
      height: _height,
      child: AnimatedFractionallySizedBox(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.change,
        alignment: .centerLeft,
        widthFactor: progress,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.vermilion,
            borderRadius: .all(AppRadii.sm),
          ),
        ),
      ),
    ),
  );
}
