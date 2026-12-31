import 'dart:async';

import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/account/view_models/account_state.dart';

class AccountViewModel({
  required final SessionRepository _sessions,
  required final PendingRepository _pending,
  required final TicketRepository _tickets,
  required final SignOutUseCase _signOut,
  required final ServerClock _clock,
}) extends StateNotifier<AccountState> {
  this : super(AccountState(session: _sessions.session.value)) {
    _sessions.session.addListener(_showWhoIsIn);
    _remembering = _pending.watch().listen(_onPending);
    _reading = _tickets.watch().listen((wallet) => _wallet = wallet);
  }

  StreamSubscription<List<PendingItem>>? _remembering;
  StreamSubscription<Wallet>? _reading;
  var _wallet = const Wallet();

  /// Tells whether the person came in.
  late final signIn = Command1<bool, SignInPage>(_signIn);

  late final signOut = Command0<void>(_leave);

  /// The tickets that leave with the person, and may still be needed.
  int get ticketsAtStake => _wallet.countOfUse(_clock.now());

  @override
  void dispose() {
    _sessions.session.removeListener(_showWhoIsIn);
    unawaited(_remembering?.cancel());
    unawaited(_reading?.cancel());
    signIn.dispose();
    signOut.dispose();
    super.dispose();
  }

  Future<Result<bool>> _signIn(SignInPage page) async {
    state = state.copyWith(opened: page, failure: null);
    final answer = await _sessions.signIn(page);
    state = state.copyWith(
      opened: null,
      failure: switch (answer) {
        Ok() => null,
        Failed(:final failure) => failure,
      },
    );
    return answer;
  }

  Future<Result<void>> _leave() async {
    await _signOut();
    return const Ok(null);
  }

  void _onPending(List<PendingItem> items) => state = state.copyWith(
    unpaid: items.where((item) => item.kind == .pix).length,
    isInLine: items.any((item) => item.kind == .line),
  );

  /// The person may also come in by another screen, and the login may end by
  /// itself. Either way, what did not work here before is old news.
  void _showWhoIsIn() =>
      state = state.copyWith(session: _sessions.session.value, failure: null);
}
