import 'package:soldout/data/models/order_api_model.dart';
import 'package:soldout/data/models/order_status_api_model.dart';
import 'package:soldout/data/models/payment_method_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/payment_api_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';

/// Always asks the server: only it knows if the money came.
class RemoteOrderRepository({
  required final BookingApiService _booking,
  required final PaymentApiService _payments,
}) implements OrderRepository {
  final _seen = <String, Order>{};
  final _drafts = <String, OrderDraft>{};

  @override
  Future<Result<Order>> place(OrderDraft draft) async => _orderIn(
    await _booking.placeOrder(
      draft.holdId,
      tickets: {
        for (final MapEntry(key: seatId, value: type) in draft.types.entries)
          seatId: TicketTypeApiModel.of(type),
      },
      method: switch (draft.method) {
        .pix => .pix,
        .card => .card,
        .unknown => .unknown,
      },
      coupon: draft.coupon,
    ),
  );

  @override
  Future<Result<List<Order>>> mine() async => switch (await _booking.orders()) {
    Ok(:final value) => Ok([for (final order in value) _keep(order)]),
    Failed(:final failure) => Failed(failure),
  };

  @override
  Future<Result<Order>> find(String orderId) async =>
      _orderIn(await _booking.findOrder(orderId));

  @override
  Future<Result<Order?>> ofHold(String holdId) async => switch (await mine()) {
    Ok(:final value) => Ok(
      value.where((order) => order.holdId == holdId).firstOrNull,
    ),
    Failed(:final failure) => Failed(failure),
  };

  @override
  OrderDraft? draftOf(String holdId) => _drafts[holdId];

  @override
  void keepDraft(OrderDraft draft) => _drafts[draft.holdId] = draft;

  @override
  Order? seen(String orderId) => _seen[orderId];

  @override
  Future<Result<PixCharge?>> pixOf(String orderId) async =>
      switch (await _payments.paymentOf(orderId)) {
        Ok(:final value) => Ok(switch ((value.chargeId, value.pixCopyPaste)) {
          (final id?, final code?) => PixCharge(id: id, code: code),
          _ => null,
        }),
        // The order has just been placed, and the payment did not hear of it.
        Failed(failure: ServerFailure(status: 404)) => const Ok(null),
        Failed(:final failure) => Failed(failure),
      };

  @override
  void forget() {
    _seen.clear();
    _drafts.clear();
  }

  Result<Order> _orderIn(Result<OrderApiModel> answer) => switch (answer) {
    Ok(:final value) => Ok(_keep(value)),
    Failed(:final failure) => Failed(failure),
  };

  Order _keep(OrderApiModel order) => _seen[order.orderId] = _orderOf(order);

  static Order _orderOf(OrderApiModel order) => Order(
    id: order.orderId,
    holdId: order.holdId,
    eventId: order.eventId,
    eventTitle: order.eventTitle,
    startsAt: order.startsAt.toUtc(),
    status: _statusOf(order.status),
    method: _methodOf(order.paymentMethod),
    total: Money.fromReais(order.totalAmount),
    createdAt: order.createdAt.toUtc(),
    expiresAt: order.expiresAt.toUtc(),
    seats: [
      for (final item in order.items)
        OrderedSeat(
          seat: NamedSeat(
            id: item.seatId,
            sector: item.sectorName,
            row: item.row,
            number: item.number,
            price: Money.fromReais(item.total),
          ),
          type: item.ticketType.type,
        ),
    ],
    ticketEmail: order.ticketEmail,
  );

  static OrderStatus _statusOf(OrderStatusApiModel status) => switch (status) {
    .pendingPayment => .awaitingPayment,
    .confirmed => .confirmed,
    .cancelled => .refused,
    .expired => .expired,
    .refundPending => .refunding,
    .refunded => .refunded,
    .unknown => .unknown,
  };

  static PaymentMethod _methodOf(PaymentMethodApiModel method) =>
      switch (method) {
        .pix => .pix,
        .card => .card,
        .unknown => .unknown,
      };
}
