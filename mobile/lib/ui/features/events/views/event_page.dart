import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';
import 'package:soldout/ui/features/events/views/event_place.dart';
import 'package:soldout/ui/features/events/views/sector_list.dart';

/// Below the poster: where it is, what it is, and what is left.
class const EventPage({
  required final EventDetails event,
  required final LiveSeats seats,
  required final bool isOver,
  required final VoidCallback onSeeOnMap,
  required final ValueChanged<String> onChooseSector,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      DecoratedBox(
        decoration: const BoxDecoration(border: Border(bottom: AppLines.ink)),
        child: Padding(
          padding: const .symmetric(vertical: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: AppSpacing.md,
            children: [
              EventPlace(event: event, onSeeOnMap: onSeeOnMap),
              if (event.description case final description?)
                Semantics(container: true, child: Text(description)),
            ],
          ),
        ),
      ),
      SectorList(
        sectors: event.sectors,
        seats: seats,
        onChoose: isOver ? null : onChooseSector,
      ),
      const SizedBox(height: AppSpacing.xl),
    ],
  );
}

/// The same page, while it does not come.
class const BlankEventPage({super.key}) extends StatelessWidget {
  static const _widths = [0.6, 0.4, 1.0, 1.0, 1.0];

  @override
  Widget build(BuildContext context) => WaitBuilder(
    isWaiting: true,
    builder: (_, wait) => wait == .none
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: .start,
            spacing: AppSpacing.md,
            children: [
              const SizedBox(height: AppSpacing.xs),
              if (wait == .long) const LongWaitNote(),
              Semantics(
                label: 'Carregando o evento',
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: .start,
                  spacing: AppSpacing.md,
                  children: [
                    for (final width in _widths)
                      FractionallySizedBox(
                        widthFactor: width,
                        child: const ColoredBox(
                          color: AppColors.sand,
                          child: SizedBox(height: AppSpacing.xl),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
  );
}
