import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';

/// A line of the list that leads to another screen.
class const AccountRow({
  required final String label,
  required final VoidCallback onTap,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Ink(
        padding: const .symmetric(vertical: AppSpacing.lg),
        decoration: const BoxDecoration(
          border: Border.symmetric(horizontal: AppLines.soft),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            Expanded(child: Text(label)),
            const AdaptiveIcon(AppIcon.next, color: AppColors.inkSoft),
          ],
        ),
      ),
    ),
  );
}
