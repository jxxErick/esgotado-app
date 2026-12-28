import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/result.dart';

/// Turns the seats that are kept into an order. From then on, what the person
/// cannot forget is to pay.
class const PlaceOrderUseCase({
  required final OrderRepository _orders,
  required final PendingRepository _pending,
}) {
  Future<Result<Order>> call(OrderDraft draft) async {
    final answer = await _orders.place(draft);
    if (answer case Ok(value: final order)) await _pending.follow(order);
    return answer;
  }
}
