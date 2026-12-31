import 'package:collection/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';

part 'pending_item.freezed.dart';

/// Something that goes on while the person is somewhere else, and that is lost
/// if they forget it.
@freezed
class const PendingItem({
  /// The one of the hold or, once there is an order, of the order. There is
  /// only one line in each event, so its id is the one of the event.
  required final String id,
  required final PendingKind kind,
  required final String eventId,
  required final String eventTitle,

  /// By the clock of the server. A place in a line does not end: this is the
  /// hour of the turn.
  required final DateTime expiresAt,

  /// None while they are still to be chosen.
  final int seatCount = 0,

  /// Until there is an order, there is nothing to pay.
  final Money? total,

  /// Only of who is in a line.
  final PlaceInLine? place,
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

  factory ofPlace(PlaceInLine place, {required String eventTitle}) =>
      PendingItem(
        id: place.eventId,
        kind: .line,
        eventId: place.eventId,
        eventTitle: eventTitle,
        expiresAt: place.turnAt,
        place: place,
      );

  factory ofPass(QueuePass pass, {required String eventTitle}) => PendingItem(
    id: pass.eventId,
    kind: .pass,
    eventId: pass.eventId,
    eventTitle: eventTitle,
    expiresAt: pass.expiresAt,
  );

  bool isPastDueAt(DateTime now) => kind != .line && !now.isBefore(expiresAt);
}

enum PendingKind() {
  /// Seats that are kept, and that nobody ordered yet.
  hold,

  /// An order that the person still has to pay.
  pix,

  /// An order that the bank is looking at.
  card,

  /// The turn has come, and the seats are still to be chosen.
  pass,

  /// A place in the line of an event.
  line,
}

extension PendingInOrder on Iterable<PendingItem> {
  /// What ends first comes first. A place in a line, that does not end, comes
  /// last. The turn of an event has nothing new to say while there are seats
  /// kept in it: what ends then is the time to pay for them.
  List<PendingItem> get inOrder {
    final withSeats = {
      for (final item in this)
        if (item.kind case .hold || .pix || .card) item.eventId,
    };
    return where(
      (item) => item.kind != .pass || !withSeats.contains(item.eventId),
    ).sorted((a, b) {
      final (isLineA, isLineB) = (a.kind == .line, b.kind == .line);
      if (isLineA != isLineB) return isLineA ? 1 : -1;
      return a.expiresAt.compareTo(b.expiresAt);
    });
  }
}
