import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/ui/core/seat_words.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_confirm.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';

/// Whether to let go of the seats. Nobody can promise that they come back. The
/// open [sector] does not need a name.
Future<bool> askToRelease(
  BuildContext context,
  Hold hold, {
  required String? sector,
}) {
  final seats = hold.seats.wordsIn(sector);
  final isOne = hold.seats.length == 1;
  return confirmFirst(
    context,
    title: isOne ? 'Soltar o assento?' : 'Soltar os assentos?',
    detail:
        '$seats ${isOne ? 'volta' : 'voltam'} à venda, e outra pessoa pode '
        'pegar.',
    yes: 'Soltar',
    no: isOne ? 'Ficar com ele' : 'Ficar com eles',
  );
}

/// The person asked for the [chosen] seats, and already has others from before:
/// there is one hold at a time. True is to change them, false is to go on with
/// what there is, and null is to think about it.
Future<bool?> askWhichToKeep(
  BuildContext context,
  Hold hold, {
  required List<NamedSeat> chosen,
  required String? sector,
}) => showPaperSheet<bool>(
  context,
  sheet: (_) => _OpenHoldSheet(hold: hold, chosen: chosen, sector: sector),
);

class const _OpenHoldSheet({
  required final Hold hold,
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
        'É uma reserva por vez em cada evento. Para ficar com '
        '${chosen.wordsIn(sector)}, solte a que está aberta.',
      ),
      const SizedBox(height: AppSpacing.lg),
      ActionButton(
        label: 'Continuar a reserva',
        onPressed: () => Navigator.pop(context, false),
      ),
      const SizedBox(height: AppSpacing.sm),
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
