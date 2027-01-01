import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

/// At night, a ticket on paper needs the light of the phone. On, the button is
/// all lit.
class const TorchButton({
  required final bool isLit,
  required final VoidCallback onSwitch,
  super.key,
}) extends StatelessWidget {
  static const _size = 44.0;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      toggled: isLit,
      child: Padding(
        padding: const .symmetric(horizontal: AppSpacing.sm),
        child: IconButton(
          onPressed: onSwitch,
          tooltip: 'Lanterna',
          style: ButtonStyle(
            fixedSize: const WidgetStatePropertyAll(.square(_size)),
            minimumSize: const WidgetStatePropertyAll(.square(_size)),
            padding: const WidgetStatePropertyAll(.zero),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                side: AppLines.ink.copyWith(color: AppColors.card),
                borderRadius: const .all(AppRadii.md),
              ),
            ),
            backgroundColor: WidgetStatePropertyAll(
              isLit ? AppColors.card : null,
            ),
            backgroundBuilder: FocusRing.aroundOnInk,
          ),
          icon: AdaptiveIcon(
            .light,
            color: isLit ? AppColors.ink : AppColors.card,
          ),
        ),
      ),
    ),
  );
}
