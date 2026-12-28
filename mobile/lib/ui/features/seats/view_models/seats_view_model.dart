import 'dart:async';

import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';

class SeatsViewModel({
  required final String _eventId,
  required final EventRepository _events,
  required final SeatRepository _seats,
  required final HoldRepository _holds,
  required final SessionRepository _sessions,
  required final SettingsRepository _settings,
  required final ServerClock _clock,

  /// The one that the person touched on the page of the event.
  String? sectorId,
}) extends StateNotifier<SeatsState> {
  this
    : super(
        SeatsState(
          event: _events.seen(_eventId),
          sectorId: sectorId,
          chosen: _seats.choiceIn(_eventId),
          hold: _holds.open.value[_eventId],
        ),
      ) {
    _holds.open.addListener(_onHolds);
  }

  late final load = Command0<EventDetails>(_load);

  /// The line is for who is in, so the login may come first. False when the
  /// person gives up on it.
  late final joinLine = Command0<bool>(_signIn);

  /// Asks the server for the chosen seats, all or none. Null when the person
  /// gives up on the login.
  late final reserve = Command0<Hold?>(_reserve);
  late final release = Command0<HoldStatus?>(_release);

  /// Lets go of the seats that are kept, and asks for the chosen ones.
  late final swap = Command0<Hold?>(_swap);

  StreamSubscription<LiveSeats>? _watching;
  Timer? _deadline;
  var _isPaused = false;

  /// The holds whose end the person already knows of.
  final _ended = <String>{};

  DateTime get now => _clock.now();

  EventSituation? get situation => state.situationAt(now);

  /// While the server is at it, the choice stays as it was sent.
  bool get isBusy => reserve.isRunning || release.isRunning || swap.isRunning;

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
    _holds.open.removeListener(_onHolds);
    for (final command in [load, joinLine, reserve, release, swap]) {
      command.dispose();
    }
    super.dispose();
  }

  void openSector(String sectorId) =>
      state = state.copyWith(sectorId: sectorId);

  void show(SeatView view) {
    state = state.copyWith(pickedView: view);
    unawaited(_settings.rememberSeatView(view));
  }

  void noticeShown() => state = state.copyWith(notice: null);

  /// The person would rather have the seats from before.
  void giveUpChoice() => _choose(const []);

  /// Takes a seat of the open sector, or gives it back. When it cannot be, says
  /// why.
  void touch(Seat seat) {
    final sector = state.sector;
    if (sector == null || isBusy) return;
    if (state.reasonAgainst(seat, now: now) case final reason?) {
      return _tell(reason);
    }
    final others = [
      for (final other in state.chosen)
        if (other.id != seat.id) other,
    ];
    final isChosen = others.length < state.chosen.length;
    _choose([
      ...others,
      if (!isChosen)
        NamedSeat(
          id: seat.id,
          sector: sector.name,
          row: seat.row,
          number: seat.number,
          price: sector.price,
        ),
    ]);
  }

  /// The seats come at once, and so does what is known of the event. The way of
  /// choosing does not wait for the server.
  Future<Result<EventDetails>> _load() async {
    _watch();
    unawaited(_recallView());
    final answer = await _events.details(_eventId);
    switch (answer) {
      case Ok(:final value):
        state = state.copyWith(event: value, failure: null);
        _openSomeSector();
      // What the last screen had of the event is still good.
      case Failed() when state.event != null:
        break;
      case Failed(:final failure):
        _stopWatching();
        state = state.copyWith(failure: failure);
    }
    return answer;
  }

  Future<void> _recallView() async {
    final view = await _settings.seatView();
    state = state.copyWith(usualView: view);
  }

  void _watch() {
    if (_isPaused) return;
    _stopWatching();
    _watching = _seats.watch(_eventId).listen(_onSeats);
    _countDown();
  }

  void _stopWatching() {
    unawaited(_watching?.cancel());
    _watching = null;
    _deadline?.cancel();
  }

  void _onSeats(LiveSeats news) {
    final before = state.seats;
    state = state.copyWith(
      // Until the new map comes, the old one says more than none.
      seats: LiveSeats(isLive: news.isLive, map: news.map ?? before.map),
    );
    if (!news.isLive) return;
    _openSomeSector();
    _dropLost();
    if (!before.isLive || _isHoldNews(before.map)) unawaited(_checkHold());
  }

  void _openSomeSector() {
    final sectors = state.event?.sectors ?? const [];
    final isOpen = sectors.any((sector) => sector.id == state.sectorId);
    if (isOpen || state.seats.map == null) return;
    state = state.copyWith(sectorId: state.bestSectorId);
  }

  void _choose(List<NamedSeat> seats) {
    final inOrder = state.seats.map?.inOrder(seats) ?? seats;
    _seats.keepChoice(_eventId, inOrder);
    state = state.copyWith(chosen: inOrder);
  }

  /// Says whether somebody else took a chosen seat. With a hold the choice is
  /// out of sight, and so are its losses.
  bool _dropLost() {
    if (state.hold != null) return false;
    final lost = state.lostSeats(awaited: _holds.awaitedIn(_eventId));
    if (lost.isEmpty) return false;
    _choose([
      for (final seat in state.chosen)
        if (!lost.contains(seat)) seat,
    ]);
    _tell(SeatsLost(lost));
    return true;
  }

  Future<Result<bool>> _signIn() async {
    if (_sessions.session.value != null) return const Ok(true);
    state = state.copyWith(isSigningIn: true);
    final answer = await _sessions.signIn(.signIn);
    state = state.copyWith(isSigningIn: false);
    return answer;
  }

  /// Does what only somebody who is in can do. A login that ends halfway takes
  /// another one, and what the person asked for goes on after it. Null when
  /// they give up on it.
  Future<Result<T?>> _signedIn<T>(
    Future<Result<T>> Function() act, {
    bool isAgain = false,
  }) async {
    switch (await _signIn()) {
      case Ok(value: true):
        break;
      case Ok():
        return const Ok(null);
      case Failed(:final failure):
        return Failed(failure);
    }
    final answer = await act();
    if (answer case Failed(failure: SessionEndedFailure()) when !isAgain) {
      return await _signedIn<T>(act, isAgain: true);
    }
    return answer;
  }

  Future<Result<Hold?>> _reserve({bool isAgain = false}) async {
    final answer = await _signedIn<Hold?>(() async {
      final seats = [for (final seat in state.chosen) seat.id];
      // Somebody may have taken them all during the login.
      if (seats.isEmpty) return const Ok(null);
      return await _holds.hold(_eventId, seats);
    });
    switch (answer) {
      case Ok(value: Hold()):
        _choose(const []);
      case Ok():
        break;
      case Failed(failure: ServerFailure(extras: {'holdId': final String id}))
          when !isAgain:
        return await _findOther(id);
      case Failed(:final failure):
        if (!_dropLost()) _tell(HoldRefused(failure));
    }
    return answer;
  }

  /// The server keeps other seats for the person, and does not keep more until
  /// they choose between the two.
  Future<Result<Hold?>> _findOther(String holdId) async {
    final found = await _holds.find(holdId);
    switch (found) {
      case Ok(:final value) when value.isOpen:
        _tell(HoldFound(value));
      // It ended on the way.
      case Ok():
        return await _reserve(isAgain: true);
      case Failed(:final failure):
        _tell(HoldRefused(failure));
    }
    return found;
  }

  Future<Result<HoldStatus?>> _release() async {
    final seats = state.hold?.seats ?? const [];
    final answer = await _letGo();
    if (answer case Ok(value: final how) when state.hold == null) {
      if (!_dropLost() && how != null) {
        _tell(how == .released ? SeatsReleased(seats) : HoldEnded(how));
      }
    }
    return answer;
  }

  /// How the hold ended. Null when it did not.
  Future<Result<HoldStatus?>> _letGo() async {
    final hold = state.hold;
    if (hold == null) return const Ok(null);
    final answer = await _signedIn(() => _holds.release(hold));
    if (answer case Failed(:final failure)) {
      _tell(ReleaseRefused(failure));
    } else if (state.hold == null) {
      _ended.add(hold.id);
    }
    return answer;
  }

  Future<Result<Hold?>> _swap() async {
    final answer = await _letGo();
    if (answer case Failed(:final failure)) return Failed(failure);
    if (state.hold != null) return const Ok(null);
    _dropLost();
    return await _reserve();
  }

  void _onHolds() {
    state = state.copyWith(hold: _holds.open.value[_eventId]);
    _countDown();
  }

  /// The server takes a while to end a hold, and may be out of reach by then.
  /// One that is past its time and still here is asked about again, but never
  /// at once: that would be a loop.
  void _countDown() {
    _deadline?.cancel();
    final expiresAt = state.hold?.expiresAt;
    if (expiresAt == null || _isPaused) return;
    final left = expiresAt.difference(now);
    _deadline = Timer(
      (left.isNegative ? Duration.zero : left) + const Duration(seconds: 1),
      () => unawaited(_checkHold()),
    );
  }

  /// Whether a seat of the hold was held and is not anymore.
  bool _isHoldNews(SeatMap? before) {
    final ids = {
      for (final seat in state.hold?.seats ?? const <NamedSeat>[]) seat.id,
    };
    final now = state.seats.map?.statusesOf(ids) ?? const {};
    final then = before?.statusesOf(ids) ?? const {};
    return ids.any((id) => then[id] == .held && now[id] != .held);
  }

  /// A hold may end somewhere else: on the site, on another phone, by the
  /// clock.
  Future<void> _checkHold() async {
    final hold = state.hold;
    if (hold == null) return;
    // The answer on its way may say it all, and then there is nothing to ask.
    if (isBusy) return _countDown();
    final now = await _holds.refresh(hold);
    if (!now.isOpen && _ended.add(hold.id)) _tell(HoldEnded(now.status));
  }

  void _tell(SeatNotice notice) => state = state.copyWith(notice: notice);
}
