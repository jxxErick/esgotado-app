import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';

/// A line of a list: what it is, a detail below, a value at the end. The detail
/// makes a heading of what is above it, and the value stands out as much.
class const ListRow({
  required final String label,

  /// Without it the row only tells something.
  required final VoidCallback? onTap,
  final String? support,

  /// The state of it, below the words.
  final StatusBadge? badge,
  final String? value,

  /// At the end, saying what a touch does.
  final AppIcon? icon,

  /// Whether the place of the [icon] stays when it does not come, for the
  /// values of a list to be one below the other.
  final bool keepsIconPlace = false,

  /// One of many, and this is the one. Null when it is not a choice.
  final bool? isSelected,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: onTap != null,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const .symmetric(vertical: AppSpacing.lg),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(child: _words(context)),
              if (icon case final icon?)
                AdaptiveIcon(icon, color: AppColors.inkSoft)
              else if (keepsIconPlace)
                SizedBox.square(dimension: IconTheme.of(context).size),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context) {
    final body = AppText.bodyOf(context);
    final hasDetail = support != null;
    final isLarge = AppText.isLargeOf(context);
    final atTheEnd = switch (value) {
      final value? => Text(
        value,
        style: hasDetail
            ? body.strong
            : body.copyWith(color: AppColors.inkSoft),
      ),
      null => null,
    };
    return Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Text(label, style: hasDetail ? body.strong : body),
              if (support case final support?)
                Text(support, style: AppText.supportOf(context)),
              if (isLarge) ?atTheEnd,
              if (badge case final badge?)
                Padding(
                  padding: const .only(top: AppSpacing.sm),
                  child: badge,
                ),
            ],
          ),
        ),
        if (!isLarge) ?atTheEnd,
      ],
    );
  }
}
