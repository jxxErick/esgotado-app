import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

/// Whether what is on the screen is from now. It is in the bar, where letters
/// grow as little as those of the title.
class const LiveSign({required final bool isDown, super.key})
    extends StatelessWidget {
  static const _dot = 8.0;
  static const _largest = 1.34;

  @override
  Widget build(BuildContext context) {
    final color = isDown ? AppColors.amber : AppColors.green;
    return Padding(
      padding: const .only(right: AppSpacing.lg),
      child: SaidOnce(
        news: isDown,
        child: Row(
          mainAxisSize: .min,
          spacing: AppSpacing.xs,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: .circle),
              child: const SizedBox.square(dimension: _dot),
            ),
            Text(
              isDown ? 'Reconectando…' : 'Ao vivo',
              style: AppText.supportOf(context).strong.copyWith(color: color),
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: _largest),
            ),
          ],
        ),
      ),
    );
  }
}
