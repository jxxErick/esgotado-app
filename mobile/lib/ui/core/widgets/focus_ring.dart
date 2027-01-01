import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// The outline of the piece that the keyboard is on.
class const FocusRing({
  required final bool isOn,
  required final Widget child,

  /// It is black on every paper but the black one.
  final bool isOnInk = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: .foreground,
    decoration: ShapeDecoration(
      shape: RoundedRectangleBorder(
        borderRadius: const .all(AppRadii.md),
        side: switch (isOn) {
          false => BorderSide.none,
          true when isOnInk => AppLines.focus.copyWith(color: AppColors.card),
          true => AppLines.focus,
        },
      ),
    ),
    child: child,
  );

  /// The same outline, for the pieces that Material draws.
  static Widget around(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => FocusRing(
    isOn: states.contains(WidgetState.focused),
    child: child ?? const SizedBox.shrink(),
  );

  static Widget aroundOnInk(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => FocusRing(
    isOn: states.contains(WidgetState.focused),
    isOnInk: true,
    child: child ?? const SizedBox.shrink(),
  );
}
