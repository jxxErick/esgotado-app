import 'package:flutter/widgets.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/ui/core/seat_words.dart';
import 'package:soldout/ui/core/widgets/adaptive_confirm.dart';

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
