import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/pending_item.dart';

import '../../fakes/some_events.dart';
import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';

void main() {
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

  test('its time is up at the very second', () {
    final item = somePending();
    const second = Duration(seconds: 1);

    expect(item.isPastDueAt(item.expiresAt.subtract(second)), isFalse);
    expect(item.isPastDueAt(item.expiresAt), isTrue);
    expect(item.isPastDueAt(item.expiresAt.add(second)), isTrue);
  });
}
