import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';
import 'package:soldout/ui/features/tickets/views/ticket_words.dart';

/// Where to sit, to be read from afar: by who is at the gate, and in the dark
/// by who is looking for the row.
class const TicketSeat({
  required final Ticket ticket,

  /// The event is, and nobody is at the gate anymore.
  required final bool isOver,

  /// Gives its room to the code.
  final bool isSmall = false,
  super.key,
}) extends StatelessWidget {
  static const _large = 104.0;
  static const _small = 56.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: ticket.spoken(isOver: isOver),
    excludeSemantics: true,
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: isSmall ? AppSpacing.sm : AppSpacing.md,
      children: [
        PosterTitle(ticket.sector),
        // With large letters, the badges go below.
        Wrap(
          alignment: .spaceBetween,
          crossAxisAlignment: .end,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: [
            // "AB 124" would not fit in a small phone.
            FittedBox(
              fit: .scaleDown,
              child: Row(
                spacing: AppSpacing.xl,
                children: [
                  _lettering('Fileira', ticket.row),
                  _lettering('Assento', '${ticket.number}'),
                ],
              ),
            ),
            _badges(),
          ],
        ),
      ],
    ),
  );

  Widget _lettering(String label, String value) =>
      _Lettering(label: label, value: value, size: isSmall ? _small : _large);

  Widget _badges() => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .end,
    spacing: AppSpacing.sm,
    children: [
      if (ticket.typeWords case final words?) StatusBadge(words),
      if (ticket.statusWords(isOver: isOver) case final words?)
        StatusBadge(
          words,
          color: ticket.status == .valid && !isOver
              ? AppColors.green
              : AppColors.inkSoft,
        ),
    ],
  );
}

class const _Lettering({
  required final String label,
  required final String value,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .start,
    children: [
      Text(label, style: AppText.supportOf(context)),
      Text(
        value.toUpperCase(),
        // It is large enough for whoever asked for larger letters.
        textScaler: .noScaling,
        style: AppText.poster.copyWith(fontSize: size),
      ),
    ],
  );
}
