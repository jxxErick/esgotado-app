import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

/// A filter. It is drawn smaller than the finger that touches it: around it
/// there is always some room that is also it.
class const PaperChip({
  required final String label,
  required final VoidCallback onPressed,

  /// One of many, and this is the one. Null when it only opens something.
  final bool? isSelected,
  final AppIcon? before,
  final AppIcon? after,
  super.key,
}) extends StatelessWidget {
  static const _height = 36.0;
  static const _iconSize = 18.0;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      selected: isSelected,
      child: TextButton(
        onPressed: onPressed,
        clipBehavior: Clip.none,
        style: _style(context),
        child: Row(
          mainAxisSize: .min,
          spacing: AppSpacing.sm,
          children: [
            if (before case final icon?) _icon(icon),
            Flexible(child: Text(label)),
            if (after case final icon?) _icon(icon),
          ],
        ),
      ),
    ),
  );

  static Widget _icon(AppIcon icon) => IconTheme.merge(
    data: const IconThemeData(size: _iconSize),
    child: AdaptiveIcon(icon),
  );

  ButtonStyle _style(BuildContext context) {
    final isOn = isSelected ?? false;
    return ButtonStyle(
      animationDuration: AppMotion.touch,
      tapTargetSize: .padded,
      minimumSize: const WidgetStatePropertyAll(Size(0, _height)),
      padding: const WidgetStatePropertyAll(
        .symmetric(horizontal: 13, vertical: AppSpacing.xs),
      ),
      textStyle: WidgetStatePropertyAll(AppText.supportOf(context).strong),
      overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
      backgroundColor: WidgetStateProperty.fromMap({
        if (!isOn) WidgetState.pressed: AppColors.sand,
        WidgetState.any: isOn ? AppColors.ink : AppColors.card,
      }),
      foregroundColor: WidgetStatePropertyAll(
        isOn ? AppColors.card : AppColors.ink,
      ),
      iconColor: WidgetStatePropertyAll(isOn ? AppColors.card : AppColors.ink),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: .all(AppRadii.md)),
      ),
      side: const WidgetStatePropertyAll(AppLines.ink),
      backgroundBuilder: FocusRing.around,
    );
  }
}
