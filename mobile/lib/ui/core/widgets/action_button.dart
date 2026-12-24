import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';

enum ActionKind(
  final Color paper,
  final Color pressed,
  final Color words,
  final BorderSide outline,
) {
  /// What moves the screen forward. One per screen.
  primary(AppColors.vermilion, AppColors.vermilionDeep, AppColors.card, .none),

  /// Everything else.
  secondary(AppColors.card, AppColors.sand, AppColors.ink, AppLines.ink),
}

/// A strip of paper, as wide as its column, that says what is going to happen.
class const ActionButton({
  required final String label,

  /// Without it the button is off, and [missing] says why.
  required final VoidCallback? onPressed,
  final ActionKind kind = .primary,

  /// "Reservando…". While there is one, the button takes no other touch.
  final String? working,

  /// What the person still has to do to turn the button on.
  final String? missing,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      onPressed: working == null ? onPressed : null,
      clipBehavior: Clip.none,
      style: _style(context),
      child: _label(),
    );
    final hint = onPressed == null && working == null ? missing : null;
    if (hint == null) return button;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.sm,
      children: [
        button,
        Text(hint, style: AppText.supportOf(context), textAlign: .center),
      ],
    );
  }

  Widget _label() {
    final now = working;
    if (now == null) return Text(label, textAlign: .center);
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisAlignment: .center,
        spacing: AppSpacing.sm,
        children: [
          const AdaptiveSpinner(),
          Flexible(child: Text(now, textAlign: .center)),
        ],
      ),
    );
  }

  ButtonStyle _style(BuildContext context) {
    final isWorking = working != null;
    return ButtonStyle(
      animationDuration: AppMotion.touch,
      minimumSize: const WidgetStatePropertyAll(Size(64, AppSizes.button)),
      padding: const WidgetStatePropertyAll(
        .symmetric(horizontal: 18, vertical: AppSpacing.sm),
      ),
      textStyle: WidgetStatePropertyAll(AppText.bodyOf(context).strong),
      overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
      backgroundColor: WidgetStateProperty.fromMap({
        if (!isWorking) WidgetState.disabled: AppColors.sand,
        WidgetState.pressed: kind.pressed,
        WidgetState.any: kind.paper,
      }),
      foregroundColor: WidgetStateProperty.fromMap({
        if (!isWorking) WidgetState.disabled: AppColors.inkSoft,
        WidgetState.any: kind.words,
      }),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: .all(AppRadii.md)),
      ),
      side: WidgetStateProperty.fromMap({
        if (!isWorking) WidgetState.disabled: BorderSide.none,
        WidgetState.any: kind.outline,
      }),
      backgroundBuilder: _focusRing,
    );
  }

  static Widget _focusRing(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => DecoratedBox(
    position: .foreground,
    decoration: ShapeDecoration(
      shape: RoundedRectangleBorder(
        borderRadius: const .all(AppRadii.md),
        side: states.contains(WidgetState.focused)
            ? AppLines.focus
            : BorderSide.none,
      ),
    ),
    child: child,
  );
}
