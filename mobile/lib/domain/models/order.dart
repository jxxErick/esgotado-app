import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/ticket_type.dart';

part 'order.freezed.dart';

/// Seats that somebody bought, or was about to.
@freezed
class const Order({
  required final String id,

  /// The hold that it came from. It has no other.
  required final String holdId,
  required final String eventId,
  required final String eventTitle,
  required final DateTime startsAt,
  required final OrderStatus status,
  required final PaymentMethod method,
  required final Money total,
  required final DateTime createdAt,

  /// The last moment to pay, by the clock of the server.
  required final DateTime expiresAt,
  required final List<OrderedSeat> seats,

  /// Where the tickets go too.
  final String? ticketEmail,
}) with _$Order;

@freezed
class const OrderedSeat({
  required final NamedSeat seat,
  required final TicketType type,
}) with _$OrderedSeat;

enum OrderStatus() {
  awaitingPayment,
  confirmed,

  /// The bank said no, and the seats went back on sale.
  refused,

  /// Nobody paid in time, and the seats went back on sale.
  expired,

  /// The money came after the time was up, and is on its way back.
  refunding,
  refunded,

  /// The server learned it after this app.
  unknown;

  /// It changes by itself: whoever looks at it wants to see it happen.
  bool get isMoving => switch (this) {
    awaitingPayment || refunding => true,
    confirmed || refused || expired || refunded || unknown => false,
  };
}
