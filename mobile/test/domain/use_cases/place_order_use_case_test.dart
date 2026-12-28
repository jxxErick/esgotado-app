import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/use_cases/place_order_use_case.dart';

import '../../fakes/fake_order_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';

void main() {
  const draft = OrderDraft(
    holdId: 'hold-1',
    types: {'stalls-C7': .full, 'stalls-C8': .half},
    method: .pix,
  );
  late FakeOrderRepository orders;
  late FakePendingRepository pending;

  setUp(() {
    orders = FakeOrderRepository();
    pending = FakePendingRepository(
      items: [somePending(id: 'hold-1', kind: .hold)],
    );
  });

  Future<Result<Order>> place() =>
      PlaceOrderUseCase(orders: orders, pending: pending)(draft);

  test('what is left to do is no longer to choose, but to pay', () async {
    expect(await place(), isA<Ok<Order>>());

    expect(orders.placed, [draft]);
    expect(pending.items, [somePending()]);
  });

  test('with no answer, the seats are still what is known', () async {
    orders.placeFailures.add(const NoAnswerFailure());

    expect(await place(), isA<Failed<Order>>());
    expect(pending.items.single.id, 'hold-1');

    expect(await place(), isA<Ok<Order>>());
    expect(pending.items.single.id, 'order-1');
  });

  test('an order from before may be paid already', () async {
    orders.orders = [someOrder(status: .confirmed)];

    expect(await place(), isA<Ok<Order>>());
    expect(pending.items, isEmpty);
  });
}
