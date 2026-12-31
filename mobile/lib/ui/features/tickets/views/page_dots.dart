import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';

/// Shows that there is more to the sides. Whoever does not see it has the same
/// in words, on the bar.
class const PageDots({
  required final int current,
  required final int count,
  super.key,
}) extends StatelessWidget {
  static const _size = 7.0;
  static const _long = 20.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    child: Wrap(
      alignment: .center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppMotion.change,
            width: i == current ? _long : _size,
            height: _size,
            decoration: BoxDecoration(
              color: i == current ? AppColors.card : AppColors.vermilionDashes,
              borderRadius: const .all(Radius.circular(_size / 2)),
            ),
          ),
      ],
    ),
  );
}
