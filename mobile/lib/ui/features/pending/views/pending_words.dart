import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';

extension PendingItemWords on PendingItem {
  /// What there is to do. When the time to pay is over the server still looks
  /// for the money, and there is nothing to do.
  String wordsWith(Duration left) => switch (kind) {
    .hold when seatCount == 1 => '1 assento guardado',
    .hold => '$seatCount assentos guardados',
    .pix || .card when left <= Duration.zero => 'O prazo para pagar acabou',
    .pix => 'Pague o Pix',
    .card => 'Esperando o banco',
    .pass => 'Chegou a sua vez',
    .line => '$eventTitle, na fila',
  };

  /// The name of the event goes at the end, where there is no room for all of
  /// it.
  String detailWith(Duration left) => switch (total) {
    null when kind == .line => 'Sua vez por volta das ${expiresAt.hourWords}',
    null => eventTitle,
    _? when left <= Duration.zero => 'Conferindo o pagamento…',
    final total? => '${total.words} · $eventTitle',
  };
}

extension PendingEndWords on PendingEnd {
  String get words => switch (outcome) {
    .paid => 'Pagamento aprovado',
    .refused => 'O banco recusou o pagamento',
    .timeOver when item.kind == .hold => 'O tempo da reserva acabou',
    .timeOver => 'O prazo para pagar acabou',
    .released when item.seatCount == 1 => 'O assento foi solto',
    .released => 'Os assentos foram soltos',
    .paidTooLate => 'O pagamento chegou depois do prazo',
    .refunded => 'Dinheiro devolvido',
    .turnLost => 'Seu passe da fila venceu',
    .lineClosed => 'A fila fechou',
  };
}
