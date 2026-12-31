import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/domain/models/sector.dart';

part 'seats_state.freezed.dart';

/// The seats of an event, and what the person is doing about them.
@freezed
class const SeatsState({
  final EventDetails? event,

  /// Why there is no event.
  final Failure? failure,
  final LiveSeats seats = const LiveSeats(isLive: false),

  /// The one that is open. Null until somebody, or the map, says which.
  final String? sectorId,

  /// In the order of the map. With a hold they wait, out of sight.
  final List<NamedSeat> chosen = const [],

  /// What the server keeps for the person in this event.
  final Hold? hold,

  /// Where the person is in the line of the event, when there is one. Null for
  /// who is not in it.
  final LineSpot? spot,

  /// It is an order already, waiting for the payment. With none it ends by
  /// itself: there is no other way of letting go of it.
  final bool isOrdered = false,

  /// The login is open on top of the screen.
  final bool isSigningIn = false,

  /// Map or list, as the person left it. Null until it is known.
  final SeatView? usualView,

  /// What the person asked for since the screen opened.
  final SeatView? pickedView,

  /// To be told once: whoever tells it gives it back with `noticeShown()`.
  final SeatNotice? notice,
}) with _$SeatsState {
  bool get isWaiting => event == null && failure == null;

  Sector? get sector =>
      event?.sectors.where((sector) => sector.id == sectorId).firstOrNull ??
      event?.sectors.firstOrNull;

  /// The seats of the open sector, when they are known.
  SectorSeats? get sectorSeats => switch (sector) {
    final sector? => seats.map?.of(sector.id),
    null => null,
  };

  /// The seats that the server keeps for the person or, before it does, the
  /// ones that the person chose.
  List<NamedSeat> get mine => hold?.seats ?? chosen;

  /// What the chosen seats cost, before the fee. Null when a price is missing.
  Money? get total => Money.sumOf([for (final seat in chosen) seat.price]);

  EventSituation? situationAt(DateTime now) => event?.situationAt(
    now,
    seats: seats.map,
    hasPass: spot is QueuePass && !hasLostTurnAt(now),
  );

  bool hasLostTurnAt(DateTime now) => spot?.isLostAt(now) ?? false;

  /// The list is the way for who listens to the screen, until they ask for the
  /// map.
  SeatView? viewFor({required bool isListening}) =>
      pickedView ?? (isListening ? .list : usualView);

  SeatSituation situationOf(Seat seat) {
    if (mine.any((it) => it.id == seat.id)) {
      return hold == null ? .chosen : .kept;
    }
    return switch (seat.status) {
      .available => .free,
      .held => .held,
      // Nobody can count on it either.
      .sold || .unknown => .sold,
    };
  }

  /// Why the person cannot take the seat, when there is a reason.
  SeatNotice? reasonAgainst(Seat seat, {required DateTime now}) {
    final max = event?.maxSeatsPerOrder ?? 0;
    return switch (situationOf(seat)) {
      .chosen => null,
      .kept => switch (hold) {
        final hold? => SeatKept(seat, until: hold.expiresAt),
        null => SeatTaken(seat),
      },
      .held || .sold => SeatTaken(seat),
      .free when situationAt(now) == .over => const SalesOver(),
      .free when situationAt(now) == .hasLine => const TurnComesFirst(),
      .free when hold != null && isOrdered => const PaymentComesFirst(),
      .free when hold != null => const ReleaseComesFirst(),
      .free when chosen.length >= max => LimitReached(max),
      .free => null,
    };
  }

  /// The chosen seats that somebody else has now. The [awaited] ones are on
  /// their way to be held: it may be this person who has them.
  List<NamedSeat> lostSeats({required Set<String> awaited}) {
    final statuses = seats.map?.statusesOf({
      for (final seat in chosen) seat.id,
    });
    return [
      if (statuses != null)
        for (final seat in chosen)
          if (statuses[seat.id] != .available && !awaited.contains(seat.id))
            seat,
    ];
  }

  /// Where to start: at the seats of the person or, without any, at the first
  /// sector with room.
  String? get bestSectorId {
    final map = seats.map;
    bool hasRoom(Sector sector) => (map?.of(sector.id)?.available ?? 0) > 0;
    return mine.map((seat) => map?.sectorOf(seat.id)).nonNulls.firstOrNull ??
        event?.sectors.where(hasRoom).firstOrNull?.id ??
        event?.sectors.firstOrNull?.id;
  }
}
