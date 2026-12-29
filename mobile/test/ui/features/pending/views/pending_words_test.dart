import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/ui/features/pending/views/pending_words.dart';

import '../../../../fakes/some_pending.dart';

void main() {
  const left = Duration(minutes: 6);
  final hold = somePending(kind: .hold);

  test('what there is to do, and where', () {
    expect(hold.wordsWith(left), '2 assentos guardados');
    expect(hold.detailWith(left), 'Noite do Rock');
    expect(
      somePending(kind: .hold, seatCount: 1).wordsWith(left),
      '1 assento guardado',
    );
    expect(somePending().wordsWith(left), 'Pague o Pix');
    expect(somePending().detailWith(left), 'R\$\u{a0}267,30 · Noite do Rock');
    expect(somePending(kind: .card).wordsWith(left), 'Esperando o banco');
  });

  test('nobody is asked to pay after the time', () {
    expect(somePending().wordsWith(.zero), 'O prazo para pagar acabou');
    expect(somePending().detailWith(.zero), 'Conferindo o pagamento…');
  });

  test('how it ended', () {
    String wordsOf(PendingItem item, PendingOutcome outcome) =>
        PendingEnd(item: item, outcome: outcome).words;

    expect(wordsOf(hold, .timeOver), 'O tempo da reserva acabou');
    expect(wordsOf(hold, .released), 'Os assentos foram soltos');
    expect(
      wordsOf(somePending(kind: .hold, seatCount: 1), .released),
      'O assento foi solto',
    );
    expect(
      [
        for (final outcome in PendingOutcome.values)
          wordsOf(somePending(), outcome),
      ],
      [
        'Pagamento aprovado',
        'O banco recusou o pagamento',
        'O prazo para pagar acabou',
        'Os assentos foram soltos',
        'O pagamento chegou depois do prazo',
        'Dinheiro devolvido',
      ],
    );
  });
}
