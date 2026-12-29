import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/ui/core/seat_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';

import 'package:soldout/ui/core/widgets/paper_sheet.dart';

/// The person asked for the [chosen] seats, and already has others from before:
/// there is one hold at a time. True is to change them, false is to go on with
/// what there is, and null is to think about it. An order is not to be changed.
Future<bool?> askWhichToKeep(
  BuildContext context,
  Hold hold, {
  required bool isOrdered,
  required List<NamedSeat> chosen,
  required String? sector,
}) => showPaperSheet<bool>(
  context,
  sheet: (_) => _OpenHoldSheet(
    hold: hold,
    isOrdered: isOrdered,
    chosen: chosen,
    sector: sector,
  ),
);

class const _OpenHoldSheet({
  required final Hold hold,
  required final bool isOrdered,
  required final List<NamedSeat> chosen,
  required final String? sector,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PaperSheet(
    title: 'Você já tem uma reserva aberta',
    children: [
      Text(hold.seats.wordsIn(sector), style: AppText.bodyOf(context).strong),
      Text(hold.deadlineWords, style: AppText.supportOf(context)),
      const SizedBox(height: AppSpacing.lg),
      Text(
        isOrdered
            ? 'É uma reserva por vez em cada evento, e a sua já virou um '
                  'pedido. Para ficar com ${chosen.wordsIn(sector)}, pague '
                  'antes o que está aberto.'
            : 'É uma reserva por vez em cada evento. Para ficar com '
                  '${chosen.wordsIn(sector)}, solte a que está aberta.',
      ),
      const SizedBox(height: AppSpacing.lg),
      ActionButton(
        label: 'Continuar a reserva',
        onPressed: () => Navigator.pop(context, false),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (!isOrdered)
        ActionButton(
          label: chosen.length == 1
              ? 'Soltar e reservar este'
              : 'Soltar e reservar estes',
          kind: .secondary,
          onPressed: () => Navigator.pop(context, true),
        ),
      const SizedBox(height: AppSpacing.sm),
    ],
  );
}
