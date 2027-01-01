import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/ui/features/gate/views/check_in_words.dart';

import '../../../../fakes/some_check_ins.dart';

void main() {
  // In the hour of the phone, wherever this test runs.
  final now = DateTime(2027, 1, 17, 0, 10, 5);

  AlreadyUsedCheckIn usedAt(DateTime at) =>
      AlreadyUsedCheckIn(ticket: seatC8, enteredAt: at, gate: 'Portão A');

  test('who came in today is told by the hour alone', () {
    expect(usedAt(DateTime(2027, 1, 17, 0, 4)).headlines(now: now), [
      'Entrou às 00:04',
      'pelo Portão A',
    ]);
  });

  test('and with the day when it was before midnight', () {
    expect(usedAt(DateTime(2027, 1, 16, 23, 50)).headlines(now: now), [
      'Entrou ontem às 23:50',
      'pelo Portão A',
    ]);
  });

  test('what has too many letters to be a ticket needs a reason too', () {
    expect(const InvalidCheckIn().headlines(now: now), [
      'Este QR não é um ingresso do Esgotado.',
    ]);
  });

  test('only who may go in has to show a document', () {
    final half = seatC8.copyWith(type: .half);
    expect(ValidCheckIn(ticket: half).needsDocument, isTrue);
    expect(DoubtfulCheckIn(ticket: half, readAt: now).needsDocument, isTrue);
    expect(const ValidCheckIn(ticket: seatC8).needsDocument, isFalse);
    expect(
      AlreadyUsedCheckIn(
        ticket: half,
        enteredAt: now,
        gate: 'Portão A',
      ).needsDocument,
      isFalse,
    );
  });

  test('the next one only comes after an answer', () {
    expect(
      const ValidCheckIn(ticket: seatC8).footWords(at: now),
      'Lido às 00:10:05. Aponte para o próximo.',
    );
    expect(const UnansweredCheckIn().footWords(at: now), 'Lido às 00:10:05.');
  });
}
