import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

typedef Way<T> = ({T value, String label});

/// One of two, both in sight. From three on it would be a list.
class const TwoWayChoice<T>({
  required final Way<T> first,
  required final Way<T> second,
  required final T chosen,

  /// Without it, the choice is made and stays as it is.
  required final ValueChanged<T>? onChosen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    groupValue: chosen,
    onChanged: (value) {
      if (value != null) onChosen?.call(value);
    },
    child: DecoratedBox(
      position: .foreground,
      decoration: BoxDecoration(
        border: .fromBorderSide(
          onChosen == null
              ? AppLines.ink.copyWith(color: AppColors.inkSoft)
              : AppLines.ink,
        ),
        borderRadius: const .all(AppRadii.md),
      ),
      child: ClipRRect(
        borderRadius: const .all(AppRadii.md),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: .stretch,
            children: [
              for (final way in [first, second])
                Expanded(
                  child: _Half(way: way, isOn: onChosen != null),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class const _Half<T>({required final Way<T> way, required final bool isOn})
    extends StatefulWidget {
  @override
  State<_Half<T>> createState() => _HalfState<T>();
}

class _HalfState<T> extends State<_Half<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawRadio<T>(
    value: widget.way.value,
    groupRegistry: RadioGroup.maybeOf<T>(context),
    enabled: widget.isOn,
    toggleable: false,
    focusNode: _focus,
    autofocus: false,
    mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
    builder: (context, radio) => _paper(context, radio.states),
  );

  Widget _paper(BuildContext context, Set<WidgetState> states) {
    final isChosen = states.contains(WidgetState.selected);
    final (paper, words) = switch (isChosen) {
      true => (widget.isOn ? AppColors.ink : AppColors.inkSoft, AppColors.card),
      false when !widget.isOn => (AppColors.sand, AppColors.inkSoft),
      false => (
        states.contains(WidgetState.pressed) ? AppColors.sand : AppColors.card,
        AppColors.ink,
      ),
    };
    return AnimatedContainer(
      duration: AppMotion.touch,
      constraints: BoxConstraints(
        minHeight: AppSizes.fingerOn(Theme.of(context).platform),
      ),
      padding: const .all(AppSpacing.sm),
      alignment: .center,
      decoration: ShapeDecoration(
        color: paper,
        shape: RoundedRectangleBorder(
          borderRadius: const .all(AppRadii.md),
          // The other half is in the way of a line around this one.
          side: states.contains(WidgetState.focused)
              ? AppLines.focus.copyWith(
                  color: words,
                  strokeAlign: -AppLines.focus.strokeAlign,
                )
              : BorderSide.none,
        ),
      ),
      child: Text(
        widget.way.label,
        style: AppText.supportOf(context).strong.copyWith(color: words),
        textAlign: .center,
      ),
    );
  }
}
