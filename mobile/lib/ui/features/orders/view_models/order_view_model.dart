import 'dart:async';

import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/data/repositories/ticket_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/orders/view_models/order_state.dart';

/// Follows an order by itself, for as long as it may change.
class OrderViewModel({
  required final String _orderId,
  required final OrderRepository _orders,
  required final PendingRepository _pending,
  required final TicketRepository _tickets,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<OrderState> {
  this : super(OrderState(order: _orders.seen(_orderId)));

  /// From an answer to the next question.
  static const _pace = Duration(seconds: 2);

  /// While there is not even a code to pay with.
  static const _hurry = Duration(seconds: 1);

  late final load = Command0<void>(_load);
  late final signIn = Command0<bool>(_signIn);

  /// The answer to an old question is of no use.
  var _question = 0;
  Timer? _next;
  Timer? _deadline;
  var _isPaused = false;

  DateTime get now => _clock.now();

  void pause() {
    _isPaused = true;
    _next?.cancel();
    _deadline?.cancel();
  }

  /// The person may be back from the app of the bank.
  void resume() {
    _isPaused = false;
    if (state.isMoving) unawaited(_ask());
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
      state = state.copyWith(failure: null);
      await load.execute();
    }
    return answer;
  }

  Future<void> _ask() async {
    final question = ++_question;
    _next?.cancel();
    final (order, pix) = await (_orders.find(_orderId), _findPix()).wait;
    if (question != _question) return;
    if (pix case Ok(value: final pix?)) state = state.copyWith(pix: pix);
    switch (order) {
      case Ok(:final value):
        await _show(value);
      case Failed(:final failure):
        state = state.copyWith(failure: failure);
    }
    _watchTheTime();
    _askLater();
  }

  /// Before the first answer nobody knows what kind of order it is.
  Future<Result<PixCharge?>> _findPix() async =>
      state.order == null || state.needsPix
      ? await _orders.pixOf(_orderId)
      : const Ok(null);

  Future<void> _show(Order order) async {
    final before = state.order;
    state = state.copyWith(
      order: order,
      failure: null,
      wasPaidHere:
          state.wasPaidHere ||
          before?.status == .awaitingPayment && order.status == .confirmed,
    );
    if (order.status == .confirmed) unawaited(_bringTickets());
    await _pending.follow(order);
  }

  /// The server makes them together with the approval, and the person may be on
  /// the way to a place with no internet.
  Future<void> _bringTickets() async {
    final answer = await _tickets.refresh();
    state = state.copyWith(hasTickets: answer is Ok);
  }

  void _askLater() {
    if (_isPaused || !state.isMoving) return;
    _next = Timer(state.needsPix ? _hurry : _pace, () => unawaited(_ask()));
  }

  /// Nobody should pay from the moment that the time is over.
  void _watchTheTime() {
    _deadline?.cancel();
    final order = state.order;
    if (_isPaused || order == null || !state.isAwaitingPayment) return;
    final left = order.expiresAt.difference(now);
    if (left <= Duration.zero) {
      state = state.copyWith(isPastDue: true);
    } else {
      _deadline = Timer(left, _watchTheTime);
    }
  }
}
