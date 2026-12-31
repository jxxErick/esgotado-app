import 'dart:async';

import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/notice_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';
import 'package:soldout/domain/use_cases/schedule_turn_notice_use_case.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_state.dart';

/// Goes along with the line for as long as somebody looks at it, and asks only
/// when the server said to.
class WaitingRoomViewModel({
  required final String _eventId,

  /// The person wants a place. Whoever only comes back to theirs may have lost
  /// the turn, and it is up to them to start over at the end of the line.
  required bool isJoining,
  required WaitingRoomRepository line,
  required final FollowLineUseCase _followLine,
  required final ScheduleTurnNoticeUseCase _scheduleNotice,
  required final NoticeRepository _notices,
  required final EventRepository _events,
  required final PendingRepository _pending,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<WaitingRoomState> {
  this
    : super(
        WaitingRoomState(
          title: _events.seen(_eventId)?.title,
          startsAt: _events.seen(_eventId)?.startsAt,
          spot: switch (line.spots.value[_eventId]) {
            final PlaceInLine place => place,
            // The server has the last word on a turn, even on a good one.
            QueuePass() || LostTurn() || null => null,
          },
          isJoining: isJoining,
        ),
      );

  /// After a question that got no answer.
  static const _breath = Duration(seconds: 5);

  late final load = Command0<void>(_load);
  late final signIn = Command0<bool>(_signIn);

  /// Takes a place at the end, for whoever is out of the line.
  late final join = Command0<void>(_join);

  late final turnNoticeOn = Command0<NoticeStatus>(
    () => _showNotice(_scheduleNotice.turnOn),
  );
  late final turnNoticeOff = Command0<NoticeStatus>(
    () => _showNotice(_scheduleNotice.turnOff),
  );

  /// Without it Android may leave the notice for later.
  late final askToBeOnTime = Command0<NoticeStatus>(
    () => _showNotice(_scheduleNotice.askToBeOnTime),
  );

  /// The answer to an old question is of no use.
  var _question = 0;
  Timer? _next;
  var _isPaused = false;

  DateTime get now => _clock.now();

  /// In the background nothing asks.
  void pause() {
    _isPaused = true;
    _next?.cancel();
  }

  void resume() {
    _isPaused = false;
    if (_isWaiting) unawaited(_ask());
    // The person may be back from the settings of the phone.
    unawaited(_showNotice(_scheduleNotice.call));
  }

  /// Where the person can let the notices through again.
  void openNoticeSettings() => unawaited(_notices.openSettings());

  @override
  void dispose() {
    // An answer may still come, and nothing should start from it.
    pause();
    for (final command in [
      load,
      signIn,
      join,
      turnNoticeOn,
      turnNoticeOff,
      askToBeOnTime,
    ]) {
      command.dispose();
    }
    super.dispose();
  }

  bool get _isWaiting =>
      state.wall == null &&
      switch (state.spot) {
        PlaceInLine() || null => true,
        QueuePass() || LostTurn() => false,
      };

  Future<Result<void>> _load() async {
    if (_sessions.session.value == null) {
      state = state.copyWith(failure: const SessionEndedFailure());
    } else {
      unawaited(_nameEvent());
      unawaited(_showNotice(_scheduleNotice.call));
      await _ask();
    }
    return const Ok(null);
  }

  /// With no internet, what the phone kept of the line still has the name.
  Future<void> _nameEvent() async {
    if (state.startsAt != null) return;
    final kept = await _pending.find(_eventId);
    if (state.title == null) state = state.copyWith(title: kept?.eventTitle);
    if (await _events.details(_eventId) case Ok(value: final event)) {
      state = state.copyWith(title: event.title, startsAt: event.startsAt);
    }
  }

  Future<Result<NoticeStatus>> _showNotice(
    Future<NoticeStatus> Function() change,
  ) async {
    final status = await change();
    state = state.copyWith(notice: status);
    return Ok(status);
  }

  Future<Result<bool>> _signIn() async {
    final answer = await _sessions.signIn(.signIn);
    if (answer case Ok(value: true)) {
      state = state.copyWith(failure: null);
      await load.execute();
    }
    return answer;
  }

  /// What was there before, a lost turn or a refusal, is over.
  Future<Result<void>> _join() async {
    state = state.copyWith(
      spot: null,
      failure: null,
      isJoining: true,
      isOut: false,
    );
    await _ask();
    return const Ok(null);
  }

  Future<void> _ask() async {
    final question = ++_question;
    _next?.cancel();
    final isJoining = state.isJoining;
    final answer = isJoining
        ? await _followLine.join(_eventId)
        : await _followLine.find(_eventId);
    if (question != _question) return;
    state = switch (answer) {
      Ok(value: final spot) => state.copyWith(
        spot: spot,
        failure: null,
        isJoining: false,
        isOut: false,
      ),
      Failed(:final failure) when failure.isRefusal => state.copyWith(
        spot: null,
        failure: failure,
        isJoining: false,
        // No event is like no place, for whoever asks for the place.
        isOut: !isJoining && failure is ServerFailure && failure.status == 404,
      ),
      Failed(:final failure) => state.copyWith(failure: failure),
    };
    _askLater();
  }

  void _askLater() {
    if (_isPaused || !_isWaiting) return;
    final wait = switch (state.spot) {
      PlaceInLine(:final askAgainIn) when state.failure == null => askAgainIn,
      _ => _breath,
    };
    _next = Timer(wait, () => unawaited(_ask()));
  }
}
