import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/sector.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';

/// The parts of the venue, and how many seats each one still has.
class const SectorList({
  required final List<Sector> sectors,
  required final LiveSeats seats,

  /// Without it there is nothing left to choose.
  required final ValueChanged<String>? onChoose,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      if (onChoose != null) _NotLive(seats: seats),
      RuledList(children: [for (final sector in sectors) _row(sector)]),
    ],
  );

  Widget _row(Sector sector) {
    final choose = onChoose;
    return ListRow(
      label: sector.name,
      support: _free(seats.map?.of(sector.id)),
      value: sector.price?.words,
      icon: choose == null ? null : .next,
      onTap: choose == null ? null : () => choose(sector.id),
    );
  }

  /// While nobody knows, the line is there but says nothing: the row does not
  /// grow when the number comes.
  static String _free(SectorSeats? seats) => switch (seats?.available) {
    null => ' ',
    0 => 'Esgotado',
    1 => '1 livre',
    final count => '$count livres',
  };
}

/// The numbers are not from now. When that takes less than a blink, nothing is
/// said.
class const _NotLive({required final LiveSeats seats}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => WaitBuilder(
    isWaiting: !seats.isLive,
    builder: (context, wait) => AnimatedSize(
      duration: AppMotion.change,
      alignment: .topCenter,
      child: wait == .none ? const SizedBox(width: .infinity) : _words(context),
    ),
  );

  Widget _words(BuildContext context) {
    final hasFallen = seats.map != null;
    return Padding(
      padding: const .only(top: AppSpacing.md),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: DefaultTextStyle.merge(
          style: AppText.supportOf(context)
              .copyWith(color: hasFallen ? AppColors.amber : null),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              const AdaptiveSpinner(),
              Expanded(
                child: Text(
                  hasFallen ? 'Reconectando…' : 'Buscando os lugares livres…',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
