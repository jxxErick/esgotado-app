import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';
import 'package:soldout/ui/core/widgets/radio_paper.dart';

/// The events that can be worked at now, and the one that this phone is at.
class const EventChoice({
  required final List<CheckInEvent> events,

  /// Empty while none was chosen.
  required final String chosenId,
  required final DateTime now,
  required final ValueChanged<String> onChosen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RadioGroup<String>(
    groupValue: chosenId,
    onChanged: (id) {
      if (id != null) onChosen(id);
    },
    child: Column(
      crossAxisAlignment: .stretch,
      spacing: AppSpacing.md,
      children: [
        for (final event in events)
          RadioPaper(
            key: ValueKey(event.id),
            value: event.id,
            builder: (context, states) => _card(context, event, states),
          ),
      ],
    ),
  );

  Widget _card(
    BuildContext context,
    CheckInEvent event,
    Set<WidgetState> states,
  ) {
    final isChosen = states.contains(WidgetState.selected);
    return FocusRing(
      isOn: states.contains(WidgetState.focused),
      child: AnimatedContainer(
        duration: AppMotion.touch,
        padding: const .all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: states.contains(WidgetState.pressed)
              ? AppColors.sand
              : AppColors.card,
          border: .fromBorderSide(
            // As wide as the other one, or the words would move with a touch.
            isChosen
                ? AppLines.ink
                : AppLines.ink.copyWith(color: AppLines.soft.color),
          ),
          borderRadius: const .all(AppRadii.md),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                spacing: AppSpacing.xs,
                children: [
                  Text(event.title, style: AppText.bodyOf(context).strong),
                  Text(
                    '${event.startsAt.nearWhenWords(now: now)}, '
                    '${event.venueName}',
                    style: AppText.supportOf(context),
                  ),
                ],
              ),
            ),
            if (isChosen)
              const AdaptiveIcon(.chosen, color: AppColors.vermilionDeep),
          ],
        ),
      ),
    );
  }
}
