import 'dart:async';

import 'package:collection/collection.dart';
import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';

class SeatsViewModel({
  required final String _eventId,
  required final EventRepository _events,
  required final SeatRepository _seats,
  required final HoldRepository _holds,
  required final HoldSeatsUseCase _holdSeats,
  required final WaitingRoomRepository _line,
  required final FollowLineUseCase _followLine,
  required final PendingRepository _pending,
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
          spot: _line.spots.value[_eventId],
        ),
      ) {
    _holds.open.addListener(_onHolds);
    _line.spots.addListener(_onSpots);
  }

  late final load = Command0<EventDetails>(_load);

  /// The line is for who is in, so the login may come first. False when the
  /// person gives up on it.
  late final joinLine = Command0<bool>(
    () => _sessions.comeIn(onLogin: _onLogin),
  );

  /// Asks the server for the chosen seats, all or none. Null when the person
  /// gives up on the login.
  late final reserve = Command0<Hold?>(_reserve);
  late final release = Command0<HoldStatus?>(_release);

  /// Lets go of the seats that are kept, and asks for the chosen ones.
  late final swap = Command0<Hold?>(_swap);

  static const _least = Duration(seconds: 1);

  StreamSubscription<LiveSeats>? _watching;
  StreamSubscription<List<PendingItem>>? _remembering;
  Timer? _deadline;
  Timer? _turn;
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
    unawaited(_remembering?.cancel());
    _holds.open.removeListener(_onHolds);
    _line.spots.removeListener(_onSpots);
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
    _remembering ??= _pending.watch().listen(_onPending);
    unawaited(_recallView());
    final answer = await _events.details(_eventId);
    switch (answer) {
      case Ok(:final value):
        state = state.copyWith(event: value, failure: null);
        _openSomeSector();
        unawaited(_lookForPass());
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

  /// The person may be in the line from the site, or from another phone.
  Future<void> _lookForPass() async {
    if (_sessions.session.value == null) return;
    if (situation == .hasLine) await _followLine.find(_eventId);
  }

  void _watch() {
    if (_isPaused) return;
    _stopWatching();
    _watching = _seats.watch(_eventId).listen(_onSeats);
    _countDown();
    _awaitTurn();
  }

  void _stopWatching() {
    unawaited(_watching?.cancel());
    _watching = null;
    _deadline?.cancel();
    _turn?.cancel();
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

  void _onLogin(bool isSigningIn) =>
      state = state.copyWith(isSigningIn: isSigningIn);

  Future<Result<Hold?>> _reserve() async {
    final answer = await _sessions.whenIn<Hold?>(() async {
      final event = state.event;
      final seats = [for (final seat in state.chosen) seat.id];
      // Somebody may have taken them all during the login.
      if (event == null || seats.isEmpty) return const Ok(null);
      return await _holdSeats(event, seats);
    }, onLogin: _onLogin);
    switch (answer) {
      case Ok(value: final hold?):
        // The server may keep other seats for the person, and does not keep
        // more until they choose between the two.
        _isTheChoice(hold) ? _choose(const []) : _tell(HoldFound(hold));
      case Ok():
        break;
      case Failed(:final failure):
        if (!_dropLost()) _tell(HoldRefused(failure));
    }
    return answer;
  }

  bool _isTheChoice(Hold hold) => const SetEquality<String>().equals(
    {for (final seat in hold.seats) seat.id},
    {for (final seat in state.chosen) seat.id},
  );

  Future<Result<HoldStatus?>> _release() async {
    final seats = state.hold?.seats ?? const [];
    final answer = await _letGo();
    if (answer case Ok(value: final how) when state.hold == null) {
      if (!_dropLost() && how != null) {
        _tell(
          how == .released
              ? SeatsReleased(seats)
              : HoldEnded(how, seatCount: seats.length),
        );
      }
    }
    return answer;
  }

  /// How the hold ended. Null when it did not.
  Future<Result<HoldStatus?>> _letGo() async {
    final hold = state.hold;
    if (hold == null) return const Ok(null);
    final answer = await _sessions.whenIn(
      () => _holds.release(hold),
      onLogin: _onLogin,
    );
    if (answer case Failed(:final failure)) {
      _tell(ReleaseRefused(failure));
    } else if (state.hold == null) {
      _ended.add(hold.id);
      await _pending.drop(hold.id);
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

  void _onPending(List<PendingItem> items) => state = state.copyWith(
    isOrdered: items.any(
      (item) =>
          item.eventId == _eventId && (item.kind == .pix || item.kind == .card),
    ),
  );

  void _onHolds() {
    state = state.copyWith(hold: _holds.open.value[_eventId]);
    _countDown();
  }

  void _onSpots() {
    final before = state.spot;
    final now = _line.spots.value[_eventId];
    if (now == before) return;
    state = state.copyWith(spot: now);
    if (before is PlaceInLine && now is QueuePass) _tell(const TurnCame());
    _awaitTurn();
  }

  /// The turn may come, or go by, while the person looks at the seats.
  void _awaitTurn() {
    _turn?.cancel();
    if (_isPaused) return;
    final (at, act) = switch (state.spot) {
      PlaceInLine(:final turnAt) => (
        turnAt,
        () => unawaited(_followLine.find(_eventId)),
      ),
      QueuePass(:final expiresAt) => (
        expiresAt,
        () => state = state.copyWith(
          spot: LostTurn(eventId: _eventId, endedAt: expiresAt),
        ),
      ),
      LostTurn() || null => (null, null),
    };
    if (at == null || act == null) return;
    final left = at.difference(now);
    // Never at once: an answer that says the same would make a loop.
    _turn = Timer(left < _least ? _least : left, act);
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
    if (now.isOpen || !_ended.add(hold.id)) return;
    _tell(HoldEnded(now.status, seatCount: hold.seats.length));
    await _pending.drop(hold.id);
  }

  void _tell(SeatNotice notice) => state = state.copyWith(notice: notice);
}
