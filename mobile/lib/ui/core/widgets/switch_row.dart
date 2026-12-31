import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// A line of a list that turns something on and off, with the switch of each
/// system. The whole line answers to the touch, and is only one thing to
/// whoever listens to it.
class const SwitchRow({
  required final String label,
  required final String support,

  /// Null until it is known, and then there is no switch to touch.
  required final bool? isOn,
  required final ValueChanged<bool> onChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isOn = this.isOn;
    return MergeSemantics(
      child: InkWell(
        onTap: isOn == null ? null : () => onChanged(!isOn),
        child: Padding(
          padding: const .symmetric(vertical: AppSpacing.md),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(label),
                    Text(support, style: AppText.supportOf(context)),
                  ],
                ),
              ),
              if (isOn != null)
                // The line has the focus already.
                ExcludeFocus(
                  child: Switch.adaptive(
                    value: isOn,
                    onChanged: onChanged,
                    activeTrackColor: AppColors.vermilion,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
