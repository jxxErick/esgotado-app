import 'dart:async';

import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/settings_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/gate/view_models/gate_state.dart';

/// Sets this phone to work at a gate. It remembers where it was the last time.
class GateViewModel({
  required final CheckInRepository _checkIns,
  required final SessionRepository _sessions,
  required final SettingsRepository _settings,
  required final ServerClock _clock,
}) extends StateNotifier<GateState> {
  this : super(GateState(now: _clock.now()));

  /// The person asked, and sees that something is being done.
  late final refresh = Command0<void>(_ask);

  /// Read only once: from then on, what is on the screen is what counts.
  late final Future<void> _memory = _recall();
  var _isAsking = false;

  /// The tab is in sight, for the first time or again. By now some of the
  /// events may be over.
  void resume() {
    state = state.copyWith(now: _clock.now());
    if (!_isAsking) unawaited(_ask());
  }

  void choose(String eventId) => state = state.copyWith(eventId: eventId);

  void rename(String gate) => state = state.copyWith(gate: gate);

  void showAll() => state = state.copyWith(showsAll: true);

  Future<void> remember(GatePost post) =>
      _settings.rememberGatePost(eventId: post.event.id, gate: post.gate);

  @override
  void dispose() {
    refresh.dispose();
    super.dispose();
  }

  Future<void> _recall() async {
    final (:eventId, :gate) = await _settings.gatePost();
    state = state.copyWith(eventId: eventId, gate: gate);
  }

  Future<Result<void>> _ask() async {
    _isAsking = true;
    await _memory;
    final answer = await _checkIns.events();
    if (answer case Failed(failure: ServerFailure(status: 403))) {
      await _sessions.renew();
    }
    _isAsking = false;
    state = switch (answer) {
      Ok(:final value) => state.copyWith(events: value, failure: null),
      // The app is on its way out of here, and there is no more to say.
      Failed() when !_worksAtGate => state.copyWith(failure: null),
      Failed(:final failure) => state.copyWith(failure: failure),
    };
    return answer;
  }

  bool get _worksAtGate => _sessions.session.value?.worksAtGate ?? false;
}
