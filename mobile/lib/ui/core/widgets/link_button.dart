import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

/// Words that lead somewhere, with no paper around them.
class const LinkButton({
  required final String label,
  required final VoidCallback onPressed,
  final AppIcon? icon,

  /// This is not the time for it.
  final bool isOff = false,

  /// "Soltando…". While there is one, the button takes no other touch.
  final String? working,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: working == null && !isOff ? onPressed : null,
    clipBehavior: Clip.none,
    style: ButtonStyle(
      // The words are at the edge of the column, like everything else in it.
      padding: const WidgetStatePropertyAll(.zero),
      minimumSize: const WidgetStatePropertyAll(.square(AppSpacing.xxl)),
      textStyle: WidgetStatePropertyAll(AppText.bodyOf(context).strong),
      overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
      foregroundColor: const WidgetStateProperty.fromMap({
        WidgetState.pressed: AppColors.ink,
        WidgetState.disabled: AppColors.inkSoft,
        WidgetState.any: AppColors.vermilionDeep,
      }),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: .all(AppRadii.md)),
      ),
      backgroundBuilder: FocusRing.around,
    ),
    child: switch ((icon, working)) {
      (_, final working?) => Semantics(liveRegion: true, child: Text(working)),
      (final icon?, _) => Row(
        mainAxisSize: .min,
        spacing: AppSpacing.xs,
        children: [
          AdaptiveIcon(
            icon,
            color: isOff ? AppColors.inkSoft : AppColors.vermilionDeep,
          ),
          Flexible(child: Text(label)),
        ],
      ),
      _ => Text(label),
    },
  );
}
