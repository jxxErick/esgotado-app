import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/seat.dart';

/// Something about the seats that is told only once. The words are up to the
/// screen, and a new kind breaks the `switch` that has no words for it.
sealed class const SeatNotice();

/// Somebody was faster.
final class const SeatsLost(final List<NamedSeat> seats) extends SeatNotice;

/// The person touched a seat that nobody can choose now.
final class const SeatTaken(final Seat seat) extends SeatNotice;

/// The person touched a seat that is already theirs.
final class const SeatKept(final Seat seat, {required final DateTime until})
    extends SeatNotice;

/// An order takes no more seats than these.
final class const LimitReached(final int max) extends SeatNotice;

/// The seats of this event are only for who waited in the line.
final class const TurnComesFirst() extends SeatNotice;

/// The wait is over while the person was looking at the seats.
final class const TurnCame() extends SeatNotice;

/// There is one hold at a time: to choose others, let go of the ones kept.
final class const ReleaseComesFirst() extends SeatNotice;

/// The ones kept are an order already, and nobody lets go of an order.
final class const PaymentComesFirst() extends SeatNotice;

/// The show has started.
final class const SalesOver() extends SeatNotice;

/// The server already keeps other seats for the person, from before.
final class const HoldFound(final Hold hold) extends SeatNotice;

/// The hold is over, and it was not the person who ended it here.
final class const HoldEnded(
  final HoldStatus status, {

  /// How many it had. Once it is over, the server does not tell anymore.
  required final int seatCount,
}) extends SeatNotice;

/// The seats were not held.
final class const HoldRefused(final Failure failure) extends SeatNotice;

/// The person let go of the seats that were kept for them.
final class const SeatsReleased(final List<NamedSeat> seats) extends SeatNotice;

/// The seats were not let go.
final class const ReleaseRefused(final Failure failure) extends SeatNotice;
