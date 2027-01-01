import 'dart:async';

import 'package:clock/clock.dart';
import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';

/// One ticket after the other, as fast as the line comes.
///
/// The camera tells of a QR many times while it is there. What counts as
/// another reading is decided here.
class CheckInViewModel({
  required GatePost post,
  required final CheckInRepository _checkIns,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<CheckInState> {
  this : super(CheckInState(post: post));

  /// How long a QR has to be away to count again. Before that, it is the same
  /// person still holding the phone up.
  static const _away = Duration(seconds: 3);

  /// With no answer the person is told to read it again, and is in a hurry.
  static const _awayWithNoAnswer = Duration(seconds: 1);

  /// The hour of the server moves a little at each answer. This one does not.
  final Stopwatch _time = clock.stopwatch()..start();

  /// When each QR that was read was last in sight.
  final _seen = <String, ({Duration at, Duration away})>{};

  /// There is a QR in front of the camera.
  void see(String code) {
    final now = _time.elapsed;
    _seen.removeWhere((_, last) => now - last.at >= last.away);
    if (_seen[code] case (at: _, :final away)) {
      _seen[code] = (at: now, away: away);
    } else if (!state.isChecking) {
      _seen[code] = (at: now, away: _away);
      unawaited(_read(code));
    }
  }

  Future<void> _read(String code) async {
    final at = _clock.now();
    state = state.copyWith(isChecking: true, last: null);
    final CheckInState(post: GatePost(:event, :gate)) = state;
    final answer = switch (await _checkIns.checkIn(
      code,
      eventId: event.id,
      gate: gate,
    )) {
      Ok(:final value) => value,
      Failed(:final failure) => await _refusalOf(failure),
    };
    // It may have been away all this time, and back just now.
    _seen[code] = (
      at: _time.elapsed,
      away: answer is UnansweredCheckIn ? _awayWithNoAnswer : _away,
    );
    state = state.copyWith(
      isChecking: false,
      last: answer == null ? null : (answer: answer, at: at),
    );
  }

  /// It was the person that was refused, and not the ticket. The app is on its
  /// way out of here, unless the account still has the role.
  Future<CheckIn?> _refusalOf(Failure failure) async {
    if (failure is! ServerFailure) return null;
    await _sessions.renew();
    final worksAtGate = _sessions.session.value?.worksAtGate ?? false;
    return worksAtGate ? UnansweredCheckIn(reason: failure.detail) : null;
  }
}
