import 'package:soldout/domain/models/live_seats.dart';

/// The seats of the events.
abstract interface class SeatRepository {
  /// Tells how the seats are for as long as someone listens. When nobody does,
  /// it asks the server nothing.
  Stream<LiveSeats> watch(String eventId);
}
