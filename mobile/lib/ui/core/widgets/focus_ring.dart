import 'package:flutter/widgets.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';

/// The outline of the piece that the keyboard is on.
class const FocusRing({
  required final bool isOn,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: .foreground,
    decoration: ShapeDecoration(
      shape: RoundedRectangleBorder(
        borderRadius: const .all(AppRadii.md),
        side: isOn ? AppLines.focus : BorderSide.none,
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
}
