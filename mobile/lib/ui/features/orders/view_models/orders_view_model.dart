import 'dart:async';

import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/orders/view_models/orders_state.dart';

class OrdersViewModel({
  required final OrderRepository _orders,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<OrdersState> {
  this : super(const OrdersState());

  /// While the bank, or the time, has the last word about one of them.
  static const _pace = Duration(seconds: 5);

  late final load = Command0<void>(_load);
  late final signIn = Command0<bool>(_signIn);

  /// The answer to an old question is of no use.
  var _question = 0;
  Timer? _next;
  var _isPaused = false;

  DateTime get now => _clock.now();

  void pause() {
    _isPaused = true;
    _next?.cancel();
  }

  /// The person may be back from paying one of them.
  void resume() {
    _isPaused = false;
    if (state.failure is! SessionEndedFailure) unawaited(_ask());
  }

  @override
  void dispose() {
    // An answer may still come, and nothing should start from it.
    pause();
    load.dispose();
    signIn.dispose();
    super.dispose();
  }

  Future<Result<void>> _load() async {
    if (_sessions.session.value == null) {
      state = state.copyWith(failure: const SessionEndedFailure());
    } else {
      await _ask();
    }
    return const Ok(null);
  }

  Future<Result<bool>> _signIn() async {
    final answer = await _sessions.signIn(.signIn);
    if (answer case Ok(value: true)) {
      // Somebody else may have come in.
      state = const OrdersState();
      await load.execute();
    }
    return answer;
  }

  Future<void> _ask() async {
    final question = ++_question;
    _next?.cancel();
    final answer = await _orders.mine();
    if (question != _question) return;
    state = switch (answer) {
      Ok(:final value) => OrdersState(orders: value),
      Failed(:final failure) => state.copyWith(failure: failure),
    };
    if (_isPaused || !state.isMoving) return;
    _next = Timer(_pace, () => unawaited(_ask()));
  }
}
