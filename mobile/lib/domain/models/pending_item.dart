import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';

part 'pending_item.freezed.dart';

/// Something that goes on while the person is somewhere else, and that is lost
/// if they forget it.
@freezed
class const PendingItem({
  /// The one of the hold or, once there is an order, of the order.
  required final String id,
  required final PendingKind kind,
  required final String eventId,
  required final String eventTitle,
  required final int seatCount,

  /// By the clock of the server.
  required final DateTime expiresAt,

  /// Until there is an order, there is nothing to pay.
  final Money? total,
}) with _$PendingItem {
  factory ofHold(Hold hold, {required EventDetails event}) => PendingItem(
    id: hold.id,
    kind: .hold,
    eventId: event.id,
    eventTitle: event.title,
    seatCount: hold.seats.length,
    expiresAt: hold.expiresAt,
  );

  factory ofOrder(Order order) => PendingItem(
    id: order.id,
    kind: order.method == .pix ? .pix : .card,
    eventId: order.eventId,
    eventTitle: order.eventTitle,
    seatCount: order.seats.length,
    expiresAt: order.expiresAt,
    total: order.total,
  );

  bool isPastDueAt(DateTime now) => !now.isBefore(expiresAt);
}

enum PendingKind() {
  /// Seats that are kept, and that nobody ordered yet.
  hold,

  /// An order that the person still has to pay.
  pix,

  /// An order that the bank is looking at.
  card,
}
