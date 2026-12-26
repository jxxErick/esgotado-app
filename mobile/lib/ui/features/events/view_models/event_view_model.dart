import 'dart:async';

import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/events/view_models/event_state.dart';

class EventViewModel({
  required final String _eventId,
  required final EventRepository _events,
  required final SeatRepository _seats,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<EventState> {
  this : super(const EventState());

  late final load = Command0<EventDetails>(_load);

  /// The line is for who is in, so the login may come first. False when the
  /// person gives up on it.
  late final joinLine = Command0<bool>(_joinLine);

  StreamSubscription<LiveSeats>? _watching;
  var _isPaused = false;

  DateTime get now => _clock.now();

  EventSituation? get situation =>
      state.event?.situationAt(now, seats: state.seats.map);

  /// Nobody is looking: there is no reason to keep the connection open.
  void pause() {
    _isPaused = true;
    _stopWatching();
    state = state.copyWith(
      seats: LiveSeats(isLive: false, map: state.seats.map),
    );
  }

  void resume() {
    _isPaused = false;
    if (state.failure == null) _watch();
  }

  @override
  void dispose() {
    _stopWatching();
    load.dispose();
    joinLine.dispose();
    super.dispose();
  }

  /// Asks for the event and for its seats at once: whoever opens it wants to
  /// know if there is one left.
  Future<Result<EventDetails>> _load() async {
    _watch();
    final answer = await _events.details(_eventId);
    switch (answer) {
      case Ok(:final value):
        state = state.copyWith(event: value, failure: null);
      case Failed(:final failure):
        _stopWatching();
        state = state.copyWith(failure: failure);
    }
    return answer;
  }

  Future<Result<bool>> _joinLine() async => _sessions.session.value == null
      ? await _sessions.signIn(.signIn)
      : const Ok(true);

  void _watch() {
    if (_isPaused) return;
    _stopWatching();
    _watching = _seats.watch(_eventId).listen((seats) {
      // Until the new map comes, the old one says more than none.
      state = state.copyWith(
        seats: LiveSeats(
          isLive: seats.isLive,
          map: seats.map ?? state.seats.map,
        ),
      );
    });
  }

  void _stopWatching() {
    unawaited(_watching?.cancel());
    _watching = null;
  }
}
