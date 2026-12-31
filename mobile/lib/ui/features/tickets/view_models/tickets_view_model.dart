import 'dart:async';

import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_state.dart';

/// Shows what the phone has, and asks for news at every chance: when the
/// tickets are needed, there may be no internet.
class TicketsViewModel({
  required final TicketRepository _tickets,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<TicketsState> {
  this : super(TicketsState(now: _clock.now())) {
    _reading = _tickets.watch().listen(_onWallet);
    _sessions.session.addListener(_onSession);
    _onSession();
  }

  StreamSubscription<Wallet>? _reading;

  /// The person asked, and gets to know when it does not work.
  late final refresh = Command0<void>(_ask);

  late final signIn = Command0<bool>(() => _sessions.signIn(.signIn));

  var _isAsking = false;

  /// The app is back, or its tab is. When both are, one question is enough.
  void resume() {
    state = state.copyWith(now: _clock.now());
    if (!_isAsking) unawaited(_ask());
  }

  @override
  void dispose() {
    _sessions.session.removeListener(_onSession);
    unawaited(_reading?.cancel());
    refresh.dispose();
    signIn.dispose();
    super.dispose();
  }

  /// Somebody came in, by this screen or by another one, or the login is over.
  void _onSession() {
    final isIn = _sessions.session.value != null;
    state = state.copyWith(isIn: isIn, failure: null);
    if (isIn) unawaited(_ask());
  }

  void _onWallet(Wallet wallet) =>
      state = state.copyWith(wallet: wallet, now: _clock.now());

  Future<Result<void>> _ask() async {
    if (!state.isIn) return const Failed(SessionEndedFailure());
    _isAsking = true;
    final answer = await _tickets.refresh();
    _isAsking = false;
    state = state.copyWith(
      failure: switch (answer) {
        Ok() => null,
        Failed(:final failure) => failure,
      },
    );
    return answer;
  }
}
