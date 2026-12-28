import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';

import 'some_orders.dart';

/// Sells whatever it is asked to, unless the test says otherwise.
class FakeOrderRepository({
  /// As the server has them, the newest first.
  var List<Order> orders = const [],
}) implements OrderRepository {
  static const pix = PixCharge(
    id: 'charge-1',
    code: '00020101021226770014br.gov.bcb.pix2555pix.esgotado.dev/qr/v2/7a1c',
  );

  /// What was asked for, each time.
  final placed = <OrderDraft>[];
  int looks = 0;

  /// What the next requests of each kind get, one each. After them, all goes
  /// well.
  final placeFailures = <Failure>[];
  final lookFailures = <Failure>[];
  final pixFailures = <Failure>[];

  /// An answer that gets lost says nothing of the order, which is there.
  bool isPlacedAnyway = true;

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  /// Null while the bank is at it.
  PixCharge? charge = pix;

  final _seen = <String, Order>{};
  final drafts = <String, OrderDraft>{};

  /// The server has news of an order.
  void change(String id, OrderStatus status) => orders = [
    for (final order in orders)
      if (order.id == id) order.copyWith(status: status) else order,
  ];

  @override
  Future<Result<Order>> place(OrderDraft draft) async {
    placed.add(draft);
    await delay;
    final failure = placeFailures.isEmpty ? null : placeFailures.removeAt(0);
    if (failure != null && !(failure is NoAnswerFailure && isPlacedAnyway)) {
      return Failed(failure);
    }
    final order =
        _where((order) => order.holdId == draft.holdId) ??
        _madeFrom(draft, id: 'order-${orders.length + 1}');
    if (failure != null) return Failed(failure);
    return Ok(_see(order));
  }

  @override
  Future<Result<List<Order>>> mine() =>
      _answer(lookFailures, () => Ok([...orders.map(_see)]));

  @override
  Future<Result<Order>> find(String orderId) {
    looks++;
    return _answer(
      lookFailures,
      () => switch (_where((order) => order.id == orderId)) {
        final order? => Ok(_see(order)),
        null => const Failed(
          ServerFailure(
            status: 404,
            type: 'urn:soldout:problem:not-found',
            title: 'Não encontrado',
            detail: 'Pedido não encontrado.',
          ),
        ),
      },
    );
  }

  @override
  Future<Result<Order?>> ofHold(String holdId) => _answer(
    lookFailures,
    () => Ok(_where((order) => order.holdId == holdId)),
  );

  @override
  OrderDraft? draftOf(String holdId) => drafts[holdId];

  @override
  void keepDraft(OrderDraft draft) => drafts[draft.holdId] = draft;

  @override
  Order? seen(String orderId) => _seen[orderId];

  @override
  Future<Result<PixCharge?>> pixOf(String orderId) =>
      _answer(pixFailures, () => Ok(charge));

  @override
  void forget() {
    _seen.clear();
    drafts.clear();
  }

  Order _madeFrom(OrderDraft draft, {required String id}) {
    final order = someOrder(id: id, holdId: draft.holdId, method: draft.method);
    orders = [order, ...orders];
    return order;
  }

  Order _see(Order order) => _seen[order.id] = order;

  Order? _where(bool Function(Order order) isIt) =>
      orders.where(isIt).firstOrNull;

  Future<Result<T>> _answer<T>(
    List<Failure> failures,
    Result<T> Function() otherwise,
  ) async {
    await delay;
    return failures.isEmpty ? otherwise() : Failed(failures.removeAt(0));
  }
}
