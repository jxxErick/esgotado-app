import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';

/// Nobody should think that a ticket of the demo opens a door.
class const DemoNote({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.blueTint,
      border: .all(color: AppColors.blue, width: AppLines.ink.width),
      borderRadius: const .all(AppRadii.md),
    ),
    child: Padding(
      padding: const .all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: .start,
        spacing: AppSpacing.md,
        children: [
          const AdaptiveIcon(AppIcon.info, color: AppColors.blue),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              spacing: AppSpacing.xs,
              children: [
                Text(
                  'Isto é uma demonstração',
                  style: AppText.bodyOf(context).strong,
                ),
                const Text(
                  'Os eventos, a fila e o Pix são de mentira, e nada do que '
                  'você fizer aqui sai do aparelho.',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
