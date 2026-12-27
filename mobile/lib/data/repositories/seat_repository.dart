import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';

/// The seats of the events, and the ones that the person has an eye on.
abstract interface class SeatRepository {
  /// Tells how the seats are for as long as someone listens, starting with what
  /// is already known. When nobody does, it asks the server nothing.
  Stream<LiveSeats> watch(String eventId);

  /// What the person chose in the event and has not held yet. It lasts as long
  /// as the app is open.
  List<NamedSeat> choiceIn(String eventId);

  void keepChoice(String eventId, List<NamedSeat> seats);

  /// Nothing of the person stays on this phone.
  void forgetChoices();
}
