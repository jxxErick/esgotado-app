import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';

/// Lifts a [sheet] from the bottom of the screen. It is dragged down to close,
/// on both systems.
Future<T?> showPaperSheet<T>(
  BuildContext context, {
  required WidgetBuilder sheet,
}) => showModalBottomSheet<T>(
  context: context,
  // The sheet covers the tabs too.
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  barrierLabel: 'Fechar',
  builder: sheet,
);

/// A choice that does not deserve a screen.
class const PaperSheet({
  required final String title,
  required final List<Widget> children,

  /// What stays in sight while the [children] scroll.
  final Widget? head,

  /// As tall as the screen lets it be, for it to stay still while the
  /// [children] come and go.
  final bool isTall = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: .only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: isTall ? .max : .min,
      crossAxisAlignment: .stretch,
      children: [
        Padding(
          padding: const .only(left: AppSpacing.lg, right: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: AppText.bodyOf(context).strong),
                ),
              ),
              AdaptiveIconButton(
                .close,
                label: 'Fechar',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        if (head case final head?)
          Padding(
            padding: const .symmetric(horizontal: AppSpacing.lg),
            child: head,
          ),
        Flexible(
          child: SingleChildScrollView(
            padding: .fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(crossAxisAlignment: .stretch, children: children),
          ),
        ),
      ],
    ),
  );
}
