import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/ui/features/orders/views/order_words.dart';

import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_seats.dart';

void main() {
  const box = NamedSeat(id: 'box-A1', sector: 'Camarote', row: 'A', number: 1);

  test('each seat says who is going to sit there', () {
    expect([bought(aSeat('C7'))].words, 'C7 inteira');
    expect(someOrder().seats.words, 'C7 inteira e C8 meia');
    expect(
      [
        bought(aSeat('C7')),
        bought(aSeat('C8'), isHalf: true),
        bought(aSeat('C9')),
      ].words,
      'C7 inteira, C8 meia e C9 inteira',
    );
  });

  test('the sector has a name when there is another one', () {
    expect(
      [
        bought(box),
        bought(aSeat('C7')),
        bought(aSeat('C8'), isHalf: true),
      ].words,
      'Camarote A1 inteira, Cadeira Inferior C7 inteira e C8 meia',
    );
  });

  test('the stub has a line for each row, with its seats', () {
    expect(someOrder().seats.byRow, {
      'Cadeira Inferior, fileira C': 'C7 inteira, C8 meia',
    });
    expect(
      [
        bought(box),
        bought(aSeat('C7')),
        bought(aSeat('D7'), isHalf: true),
        bought(aSeat('C8')),
      ].byRow,
      {
        'Camarote, fileira A': 'A1 inteira',
        'Cadeira Inferior, fileira C': 'C7 inteira, C8 inteira',
        'Cadeira Inferior, fileira D': 'D7 meia',
      },
    );
  });

  test('a kind of ticket that this app does not know has no name', () {
    expect([OrderedSeat(seat: aSeat('C7'), type: .unknown)].words, 'C7');
  });

  test('a lost answer asks nothing of the person', () {
    expect(const OfflineFailure().waitingWords, contains('Sem internet'));
    expect(const NoAnswerFailure().waitingWords, contains('não respondeu'));
  });
}
