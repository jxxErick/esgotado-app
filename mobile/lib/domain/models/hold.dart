import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/named_seat.dart';

part 'hold.freezed.dart';

/// Seats that the server keeps for the person, until they are paid or the time
/// is up.
@freezed
class const Hold({
  required final String id,
  required final String eventId,
  required final HoldStatus status,

  /// By the clock of the server.
  required final DateTime expiresAt,

  /// None after it ends.
  required final List<NamedSeat> seats,
}) with _$Hold {
  bool get isOpen => status == .open;

  /// The same hold at this time. The server takes a moment to end the ones that
  /// are past it, and a phone without internet may not hear of it at all.
  Hold at(DateTime now) => isOpen && !now.isBefore(expiresAt)
      ? copyWith(status: .expired, seats: const [])
      : this;
}

/// Whether the seats are still kept and, if not, why.
enum HoldStatus() {
  open,

  /// The seats are of the person for good.
  paid,
  released,
  expired,

  /// The server learned it after this app: all it says is that it is over.
  unknown,
}
