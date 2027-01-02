import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// What moves the screen forward, in a column at the right of the page. What
/// helps to decide rolls above it, and the action stays at the foot, close to
/// the thumb.
class const SideArea({
  /// Null while there is nothing to do.
  required final Widget? action,
  required final Widget? aside,

  /// The color that goes up to the top of the screen in the bar beside it. The
  /// hour and the battery are over both.
  required final Color? barPaper,
  super.key,
}) extends StatelessWidget {
  static const _share = 0.36;
  static const _least = 264.0;
  static const _most = 360.0;

  /// How much of the column the action may take from what is above it.
  static const _mostOfAction = 0.7;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData(:size, :padding) = MediaQuery.of(context);
    final width = (size.width * _share).clamp(_least, _most);
    return DecoratedBox(
      position: .foreground,
      decoration: const BoxDecoration(border: Border(left: AppLines.ink)),
      child: Material(
        color: AppColors.card,
        child: SizedBox(
          width: width + padding.right,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              ColoredBox(
                color: barPaper ?? AppColors.card,
                child: SizedBox(height: padding.top),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, room) => _column(
                    padding,
                    mostOfAction: aside == null
                        ? room.maxHeight
                        : room.maxHeight * _mostOfAction,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _column(EdgeInsets edges, {required double mostOfAction}) {
    final sides = EdgeInsets.only(
      left: AppSpacing.lg,
      right: AppSpacing.lg + edges.right,
      top: AppSpacing.md,
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Expanded(
          child: switch (aside) {
            final aside? => SingleChildScrollView(
              primary: false,
              padding: sides,
              child: aside,
            ),
            null => const SizedBox.shrink(),
          },
        ),
        if (action case final action?)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: mostOfAction),
            child: DecoratedBox(
              // What rolls above it is cut by something.
              decoration: BoxDecoration(
                border: aside == null ? null : const Border(top: AppLines.soft),
              ),
              child: SingleChildScrollView(
                primary: false,
                padding: sides.copyWith(bottom: AppSpacing.md + edges.bottom),
                child: action,
              ),
            ),
          ),
      ],
    );
  }
}
