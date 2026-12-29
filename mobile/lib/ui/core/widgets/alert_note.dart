import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/side_by_side.dart';

enum AlertKind(final Color line, final Color paper, final AppIcon icon) {
  /// Good to know. It was there from the start.
  info(AppColors.blue, AppColors.blueTint, .info),
  offline(AppColors.amber, AppColors.amberTint, .offline),
  problem(AppColors.red, AppColors.redTint, .problem),
}

/// What happened, and what to do about it.
class const AlertNote({
  required final AlertKind kind,
  required final String title,
  required final String detail,

  /// The buttons, the one that helps the most first.
  final List<Widget> actions = const [],

  /// Said by itself when it comes. The ones to know about were there from the
  /// start, unless told otherwise.
  final bool? isNews,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: kind.paper,
      border: .fromBorderSide(AppLines.ink.copyWith(color: kind.line)),
      borderRadius: const .all(AppRadii.md),
    ),
    child: Padding(
      padding: const .all(AppSpacing.md),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: AppSpacing.md,
        children: [
          Semantics(
            container: true,
            liveRegion: isNews ?? kind != .info,
            child: _words(context),
          ),
          if (actions.isNotEmpty) SideBySide(children: actions),
        ],
      ),
    ),
  );

  Widget _words(BuildContext context) => Row(
    crossAxisAlignment: .start,
    spacing: AppSpacing.md,
    children: [
      AdaptiveIcon(kind.icon, color: kind.line),
      Expanded(
        child: Column(
          crossAxisAlignment: .start,
          spacing: AppSpacing.xs,
          children: [
            Text(title, style: AppText.bodyOf(context).strong),
            Text(detail),
          ],
        ),
      ),
    ],
  );
}
