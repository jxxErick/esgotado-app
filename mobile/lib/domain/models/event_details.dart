import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/sector.dart';

part 'event_details.freezed.dart';

/// Everything about an event but its seats, which change all the time.
@freezed
class const EventDetails({
  required final String id,
  required final String title,
  required final DateTime startsAt,
  required final String venueName,
  required final String address,
  required final String city,
  required final int maxSeatsPerOrder,

  /// Its seats are only sold to who waited in the line.
  required final bool hasWaitingRoom,
  required final List<Sector> sectors,
  final String? description,
}) with _$EventDetails {
  /// While nobody knows how the [seats] are, there may be one left. The line is
  /// behind whoever [hasPass].
  EventSituation situationAt(
    DateTime now, {
    SeatMap? seats,
    bool hasPass = false,
  }) {
    if (!now.isBefore(startsAt)) return .over;
    if (seats?.isSoldOut ?? false) return .soldOut;
    return hasWaitingRoom && !hasPass ? .hasLine : .open;
  }
}
