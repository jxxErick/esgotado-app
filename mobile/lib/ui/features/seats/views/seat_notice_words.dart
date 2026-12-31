import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/failure_words.dart';
import 'package:soldout/ui/core/seat_words.dart';

extension SeatNoticeWords on SeatNotice {
  /// What happened and, when there is something to do about it, what. Null when
  /// it takes more than words. A seat of another sector than the open one comes
  /// with the name of it.
  String? wordsIn(String? sector) => switch (this) {
    SeatsLost(seats: [final seat]) =>
      '${[seat].wordsIn(sector)} acabou de ser reservado por outra pessoa.',
    SeatsLost(:final seats) =>
      '${seats.wordsIn(sector)} acabaram de ser reservados por outra pessoa.',
    SeatTaken(:final seat) => switch (seat.status) {
      .sold => '${seat.name} já foi vendido.',
      .held =>
        '${seat.name} está reservado. Se a pessoa desistir, ele fica livre.',
      .available || .unknown => '${seat.name} não está livre agora.',
    },
    SeatKept(:final seat, :final until) =>
      '${seat.name} está guardado para você até as ${until.hourWords}.',
    LimitReached(max: 1) =>
      'É um assento por pedido. Tire o escolhido para trocar.',
    LimitReached(:final max) =>
      'São até $max assentos por pedido. Tire um para escolher outro.',
    TurnComesFirst() => 'Você escolhe os assentos na sua vez.',
    TurnCame() => 'Chegou a sua vez. Escolha seus assentos.',
    ReleaseComesFirst() => 'Para escolher outros, solte os assentos guardados.',
    PaymentComesFirst() => 'Para escolher outros, pague antes o pedido aberto.',
    SalesOver() => 'As vendas acabaram: este evento já começou.',
    HoldFound() => null,
    HoldEnded(:final status, seatCount: 1) => switch (status) {
      .expired => 'O tempo da reserva acabou e o assento voltou à venda.',
      .paid => 'Pagamento aprovado. O assento é seu.',
      .released => 'O assento foi solto e voltou à venda.',
      .open || .unknown => 'A reserva não está mais aberta.',
    },
    HoldEnded(:final status) => switch (status) {
      .expired => 'O tempo da reserva acabou e os assentos voltaram à venda.',
      .paid => 'Pagamento aprovado. Os assentos são seus.',
      .released => 'Os assentos foram soltos e voltaram à venda.',
      .open || .unknown => 'A reserva não está mais aberta.',
    },
    SeatsReleased(:final seats) => seats.backOnSaleWordsIn(sector),
    // The second touch never makes a second hold.
    HoldRefused(failure: NoAnswerFailure()) =>
      'O servidor não respondeu. Toque em Reservar de novo: se já deu certo, '
          'os assentos aparecem guardados.',
    ReleaseRefused(failure: NoAnswerFailure()) =>
      'O servidor não respondeu. Toque em Soltar de novo.',
    HoldRefused(:final failure) ||
    ReleaseRefused(:final failure) => failure.sentence,
  };
}

extension on Seat {
  String get name => '$row$number';
}
