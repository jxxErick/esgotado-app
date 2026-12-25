import 'package:soldout/domain/models/seat_map.dart';

/// The seats, and whether what they say is still true.
class const LiveSeats({
  /// False while the connection is down: the [map] is from before it fell.
  required final bool isLive,

  /// Nothing until the server gives the first one.
  final SeatMap? map,
});
