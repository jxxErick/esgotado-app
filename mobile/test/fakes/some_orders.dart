import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/payment_method.dart';

import 'some_seats.dart';

/// The order of the drawings: C7 whole and C8 half, with the coupon, which
/// comes from `someHold`.
Order someOrder({
  String id = 'order-1',
  String holdId = 'hold-1',
  String eventId = 'event-1',
  String eventTitle = 'Noite do Rock',
  OrderStatus status = .awaitingPayment,
  PaymentMethod method = .pix,
  Money total = const Money(26730),
  DateTime? startsAt,
  DateTime? createdAt,
  DateTime? expiresAt,
  List<OrderedSeat>? seats,
  String? ticketEmail = 'ana@example.com',
}) => Order(
  id: id,
  holdId: holdId,
  eventId: eventId,
  eventTitle: eventTitle,
  startsAt: startsAt ?? DateTime.utc(2027, 1, 17),
  status: status,
  method: method,
  total: total,
  createdAt: createdAt ?? DateTime.utc(2027, 1, 10, 13, 25, 30),
  expiresAt: expiresAt ?? DateTime.utc(2027, 1, 10, 13, 34),
  seats: seats ?? [bought(aSeat('C7')), bought(aSeat('C8'), isHalf: true)],
  ticketEmail: ticketEmail,
);

OrderedSeat bought(NamedSeat seat, {bool isHalf = false}) =>
    OrderedSeat(seat: seat, type: isHalf ? .half : .full);
