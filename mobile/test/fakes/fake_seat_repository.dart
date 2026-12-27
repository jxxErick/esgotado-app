import 'dart:async';

import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';

/// The seats say what the test says, to whoever is looking at the time.
class FakeSeatRepository implements SeatRepository {
  final _watching = <String, StreamController<LiveSeats>>{};

  final choices = <String, List<NamedSeat>>{};

  /// The events that somebody is looking at.
  Iterable<String> get watched => _watching.keys;

  void say(LiveSeats seats) {
    for (final watch in _watching.values) {
      watch.add(seats);
    }
  }

  @override
  Stream<LiveSeats> watch(String eventId) {
    final watch = StreamController<LiveSeats>();
    return (watch
          ..onListen = (() => _watching[eventId] = watch)
          ..onCancel = (() => _watching.remove(eventId)))
        .stream;
  }

  @override
  List<NamedSeat> choiceIn(String eventId) => choices[eventId] ?? const [];

  @override
  void keepChoice(String eventId, List<NamedSeat> seats) =>
      choices[eventId] = seats;

  @override
  void forgetChoices() => choices.clear();
}
