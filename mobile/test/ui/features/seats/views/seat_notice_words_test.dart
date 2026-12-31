import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/ui/features/seats/views/seat_notice_words.dart';

import '../../../../fakes/some_seats.dart';

void main() {
  final until = DateTime(2027, 1, 10, 10, 34);
  Seat c7(SeatStatus status) =>
      Seat(id: 'stalls-C7', row: 'C', number: 7, status: status);
  const refusal = ServerFailure(
    status: 422,
    type: 'urn:soldout:problem:seat-limit',
    title: 'Não foi possível concluir',
    detail: 'Neste evento dá para segurar até 4 assentos por vez.',
  );

  for (final (notice, words) in <(SeatNotice, String?)>[
    (SeatsLost([aSeat('C7')]), 'C7 acabou de ser reservado por outra pessoa.'),
    (
      SeatsLost([aSeat('A1', sector: 'box')]),
      'Camarote A1 acabou de ser reservado por outra pessoa.',
    ),
    (
      SeatsLost([aSeat('C7'), aSeat('C8')]),
      'C7 e C8 acabaram de ser reservados por outra pessoa.',
    ),
    (SeatTaken(c7(.sold)), 'C7 já foi vendido.'),
    (
      SeatTaken(c7(.held)),
      'C7 está reservado. Se a pessoa desistir, ele fica livre.',
    ),
    (SeatTaken(c7(.unknown)), 'C7 não está livre agora.'),
    (
      SeatKept(c7(.held), until: until),
      'C7 está guardado para você até as 10:34.',
    ),
    (
      const LimitReached(4),
      'São até 4 assentos por pedido. Tire um para escolher outro.',
    ),
    (
      const LimitReached(1),
      'É um assento por pedido. Tire o escolhido para trocar.',
    ),
    (const TurnComesFirst(), 'Você escolhe os assentos na sua vez.'),
    (const TurnCame(), 'Chegou a sua vez. Escolha seus assentos.'),
    (
      const ReleaseComesFirst(),
      'Para escolher outros, solte os assentos guardados.',
    ),
    (
      const PaymentComesFirst(),
      'Para escolher outros, pague antes o pedido aberto.',
    ),
    (const SalesOver(), 'As vendas acabaram: este evento já começou.'),
    // This one takes a choice, so it has a sheet.
    (HoldFound(someHold()), null),
    (
      const HoldEnded(.expired, seatCount: 1),
      'O tempo da reserva acabou e o assento voltou à venda.',
    ),
    (
      const HoldEnded(.expired, seatCount: 2),
      'O tempo da reserva acabou e os assentos voltaram à venda.',
    ),
    (
      const HoldEnded(.paid, seatCount: 1),
      'Pagamento aprovado. O assento é seu.',
    ),
    (
      const HoldEnded(.paid, seatCount: 2),
      'Pagamento aprovado. Os assentos são seus.',
    ),
    (
      const HoldEnded(.released, seatCount: 1),
      'O assento foi solto e voltou à venda.',
    ),
    (
      const HoldEnded(.released, seatCount: 2),
      'Os assentos foram soltos e voltaram à venda.',
    ),
    (
      const HoldEnded(.unknown, seatCount: 2),
      'A reserva não está mais aberta.',
    ),
    (SeatsReleased([aSeat('C7')]), 'C7 voltou à venda.'),
    (SeatsReleased([aSeat('C7'), aSeat('C8')]), 'C7 e C8 voltaram à venda.'),
    (
      const HoldRefused(NoAnswerFailure()),
      'O servidor não respondeu. Toque em Reservar de novo: se já deu certo, '
          'os assentos aparecem guardados.',
    ),
    (
      const ReleaseRefused(NoAnswerFailure()),
      'O servidor não respondeu. Toque em Soltar de novo.',
    ),
    (
      const HoldRefused(refusal),
      'Neste evento dá para segurar até 4 assentos por vez.',
    ),
    (
      const ReleaseRefused(OfflineFailure()),
      'Sem internet. Confira a conexão e tente de novo.',
    ),
  ]) {
    test('$notice', () => expect(notice.wordsIn('Cadeira Inferior'), words));
  }
}
