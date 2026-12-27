import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/seat_words.dart';

import '../../fakes/some_seats.dart';

void main() {
  const stalls = 'Cadeira Inferior';
  final c6 = aSeat('C6');
  final c7 = aSeat('C7');
  final c8 = aSeat('C8');
  final a1 = aSeat('A1', sector: 'box');

  test('the open sector does not need a name', () {
    expect([c7].wordsIn(stalls), 'C7');
    expect([c7, c8].wordsIn(stalls), 'C7 e C8');
    expect([c6, c7, c8].wordsIn(stalls), 'C6, C7 e C8');
  });

  test('any other one does', () {
    expect([c7, c8].wordsIn('Camarote'), 'Cadeira Inferior C7 e C8');
    expect([c7, c8].wordsIn(null), 'Cadeira Inferior C7 e C8');
  });

  test('from more than one, all of them do', () {
    expect(
      [a1, c7, c8].wordsIn(stalls),
      'Camarote A1, Cadeira Inferior C7 e C8',
    );
  });

  test('says until when the seats are kept', () {
    final expiresAt = DateTime(2027, 1, 10, 10, 34);

    expect(
      someHold(expiresAt: expiresAt).deadlineWords,
      'Guardados para você até as 10:34',
    );
    expect(
      someHold(expiresAt: expiresAt, seats: [c7]).deadlineWords,
      'Guardado para você até as 10:34',
    );
  });
}
