import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/pending_item.dart';

import '../../fakes/some_events.dart';
import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';
import '../../fakes/some_spots.dart';

void main() {
  DateTime at(int minute) => DateTime.utc(2027, 1, 10, 13, minute);

  final line = somePendingPlace(somePlace(eventId: 'event-3', turnAt: at(20)));
  final pass = somePendingPass(somePass(expiresAt: at(35)));
  final pix = somePending(eventId: 'event-2', expiresAt: at(40));

  test('seats that are kept have nothing to pay yet', () {
    expect(
      PendingItem.ofHold(someHold(), event: someDetails()),
      somePending(id: 'hold-1', kind: .hold),
    );
  });

  test('an order says what is being waited for', () {
    expect(PendingItem.ofOrder(someOrder()), somePending());
    expect(
      PendingItem.ofOrder(someOrder(method: .card)),
      somePending(kind: .card),
    );
    expect(somePending().total, const Money(26730));
  });

  test('what ends first comes first, and a line comes after it all', () {
    expect([line, pix, pass].inOrder, [pass, pix, line]);
  });

  test('of two lines, the one whose turn comes first', () {
    final other = somePendingPlace(
      somePlace(eventId: 'event-4', turnAt: at(10)),
    );

    expect([line, other].inOrder, [other, line]);
  });

  test('with seats kept, the pass that led to them is not told', () {
    for (final kind in const <PendingKind>[.hold, .pix, .card]) {
      final seats = somePending(kind: kind, expiresAt: at(45));

      expect([pass, seats, pix].inOrder, [pix, seats]);
    }
  });

  test('its time is up at the very second', () {
    const second = Duration(seconds: 1);

    for (final item in [pass, pix]) {
      expect(item.isPastDueAt(item.expiresAt.subtract(second)), isFalse);
      expect(item.isPastDueAt(item.expiresAt), isTrue);
      expect(item.isPastDueAt(item.expiresAt.add(second)), isTrue);
    }
  });

  test('only a place in a line does not run out of time', () {
    expect(line.isPastDueAt(at(50)), isFalse);
  });
}
