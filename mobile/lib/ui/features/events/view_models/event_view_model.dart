import 'dart:async';

import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/events/view_models/event_state.dart';

class EventViewModel({
  required final String _eventId,
  required final EventRepository _events,
  required final SeatRepository _seats,
  required final SessionRepository _sessions,
  required final PendingRepository _pending,
  required final FollowLineUseCase _followLine,
  required final ServerClock _clock,
}) extends StateNotifier<EventState> {
  this : super(EventState(listed: _events.listed(_eventId)));

  late final load = Command0<EventDetails>(_load);

  /// The line is for who is in, so the login may come first. False when the
  /// person gives up on it.
  late final joinLine = Command0<bool>(_sessions.comeIn);

  StreamSubscription<LiveSeats>? _watching;
  StreamSubscription<List<PendingItem>>? _remembering;
  var _items = const <PendingItem>[];
  Timer? _deadline;
  var _isPaused = false;

  DateTime get now => _clock.now();

  EventSituation? get situation =>
      state.event?.situationAt(now, seats: state.seats.map);

  /// Nobody is looking: there is no reason to keep the connection open.
  void pause() {
    _isPaused = true;
    _deadline?.cancel();
    _stopWatching();
    state = state.copyWith(
      seats: LiveSeats(isLive: false, map: state.seats.map),
    );
  }

  void resume() {
    _isPaused = false;
    _onPending(_items);
    if (state.failure == null) _watch();
  }

  @override
  void dispose() {
    _stopWatching();
    unawaited(_remembering?.cancel());
    _deadline?.cancel();
    load.dispose();
    joinLine.dispose();
    super.dispose();
  }

  /// Asks for the event and for its seats at once: whoever opens it wants to
  /// know if there is one left.
  Future<Result<EventDetails>> _load() async {
    _watch();
    _remembering ??= _pending.watch().listen(_onPending);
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

  /// Only for as long as there is time to go on with it. The phone knows it by
  /// itself, and who opens it hears the rest from the server.
  void _onPending(List<PendingItem> items) {
    _items = items;
    _deadline?.cancel();
    final pending = items
        .where((item) => item.eventId == _eventId && !item.isPastDueAt(now))
        .firstOrNull;
    state = state.copyWith(pending: pending);
    if (pending == null || _isPaused) return;
    _deadline = Timer(
      pending.expiresAt.difference(now),
      // The answer comes back here, as something else that is pending.
      () => pending.kind == .line
          ? unawaited(_followLine.find(_eventId))
          : _onPending(items),
    );
  }
}
