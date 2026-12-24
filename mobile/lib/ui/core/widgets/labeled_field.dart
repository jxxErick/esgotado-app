import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// A field with its name above, where it can still be read while typing.
class const LabeledField({
  required final String label,
  final TextEditingController? controller,

  /// How to fix what was typed.
  final String? error,
  final ValueChanged<String>? onChanged,
  final ValueChanged<String>? onSubmitted,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final support = AppText.supportOf(context);
    final InputDecorationThemeData(
      :errorBorder,
      :focusedErrorBorder,
    ) = Theme.of(context)
        .inputDecorationTheme;
    final refusal = error;
    return MergeSemantics(
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: AppSpacing.sm,
        children: [
          Text(label, style: support.strong.copyWith(color: AppColors.ink)),
          TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            decoration: refusal == null
                ? const InputDecoration()
                : InputDecoration(
                    enabledBorder: errorBorder,
                    focusedBorder: focusedErrorBorder,
                  ),
          ),
          if (refusal != null)
            Semantics(
              liveRegion: true,
              child: Text(
                refusal,
                style: support.copyWith(color: AppColors.red),
              ),
            ),
        ],
      ),
    );
  }
}
