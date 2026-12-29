import 'dart:async';

import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/order_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/session_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/use_cases/place_order_use_case.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/core/state_notifier.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_state.dart';

class CheckoutViewModel({
  required final String _holdId,
  required final HoldRepository _holds,
  required final OrderRepository _orders,
  required final PlaceOrderUseCase _placeOrder,
  required final PendingRepository _pending,
  required final SessionRepository _sessions,
  required final ServerClock _clock,
}) extends StateNotifier<CheckoutState> {
  this : super(_known(_holdId, holds: _holds, pending: _pending));

  late final load = Command0<void>(_load);
  late final signIn = Command0<bool>(_signIn);
  late final applyCoupon = Command0<void>(_applyCoupon);

  /// Null when it was not the time for an order: the login was given up on, or
  /// the coupon was not good.
  late final submit = Command0<Order?>(_submit);

  /// How the hold ended. Null when the login was given up on.
  late final release = Command0<HoldStatus?>(_release);

  Timer? _deadline;
  var _isPaused = false;

  DateTime get now => _clock.now();

  /// What is chosen stays as it is: it went, or may have gone, with an order.
  bool get isLocked =>
      state.isInDoubt ||
      state.order != null ||
      submit.isRunning ||
      release.isRunning;

  /// What this phone knows before it asks.
  static CheckoutState _known(
    String holdId, {
    required HoldRepository holds,
    required PendingRepository pending,
  }) {
    final draft = pending.draftOf(holdId);
    return CheckoutState(
      hold: holds.open.value.values
          .where((hold) => hold.id == holdId)
          .firstOrNull,
      types: draft?.types ?? const {},
      method: draft?.method ?? .pix,
    );
  }

  void pause() {
    _isPaused = true;
    _deadline?.cancel();
  }

  /// The hold may have ended while nobody was looking.
  void resume() {
    _isPaused = false;
    unawaited(_check());
  }

  @override
  void dispose() {
    // An answer may still come, and nothing should start from it.
    pause();
    for (final command in [load, signIn, applyCoupon, submit, release]) {
      command.dispose();
    }
    super.dispose();
  }

  void refusalShown() => state = state.copyWith(refusal: null);

  void chooseType(String seatId, TicketType type) {
    if (isLocked) return;
    state = state.copyWith(types: {...state.types, seatId: type});
    _keepChoices();
  }

  void chooseMethod(PaymentMethod method) {
    if (isLocked) return;
    state = state.copyWith(method: method);
    _keepChoices();
  }

  void typeCoupon(String code) =>
      state = state.copyWith(typedCoupon: code, couponRefusal: null);

  /// Also folds the field.
  void removeCoupon() {
    if (isLocked) return;
    state = state.copyWith(
      typedCoupon: null,
      couponRefusal: null,
      discounted: null,
    );
    _keepChoices();
  }

  void _keepChoices() {
    if (state.draft case final draft?) unawaited(_pending.keepDraft(draft));
  }

  Future<Result<void>> _load() async {
    if (_sessions.session.value == null) {
      return _fail(const SessionEndedFailure());
    }
    final (order, priced) = await (
      _orders.ofHold(_holdId),
      _holds.price(_holdId),
    ).wait;
    switch ((order, priced)) {
      case (Ok(value: final order?), _):
        await _goOnWith(order);
      case (_, Failed(:final failure)):
        return _fail(failure);
      case (_, Ok(:final value)):
        await _show(value);
        if (_pending.draftOf(_holdId)?.coupon case final code? when !_isOver) {
          await _discount(code);
        }
    }
    return const Ok(null);
  }

  Failed<void> _fail(Failure failure) {
    state = state.copyWith(failure: failure);
    return Failed(failure);
  }

  Future<Result<bool>> _signIn() async {
    final answer = await _sessions.signIn(.signIn);
    if (answer case Ok(value: true)) {
      state = state.copyWith(failure: null);
      await load.execute();
    }
    return answer;
  }

  void _onLogin(bool isSigningIn) =>
      state = state.copyWith(isSigningIn: isSigningIn);

  bool get _isOver => !(state.hold?.isOpen ?? true);

  Future<void> _show(PricedHold priced) async {
    state = state.copyWith(plain: priced, failure: null);
    await _follow(priced.hold);
  }

  /// What the server says of the hold now.
  Future<void> _follow(Hold hold) async {
    state = state.copyWith(hold: hold);
    if (hold.isOpen) return _countDown();
    _deadline?.cancel();
    await _pending.drop(hold.id);
    if (hold.status == .paid) await _hasBecomeOrder();
  }

  /// An order that this phone did not know of.
  Future<void> _goOnWith(Order order) async {
    await _pending.follow(order);
    _leaveTo(order);
  }

  void _leaveTo(Order order) {
    _deadline?.cancel();
    state = state.copyWith(order: order, isInDoubt: false);
  }

  Future<Result<void>> _applyCoupon() async {
    final code = state.typedCoupon?.trim() ?? '';
    if (code.isEmpty || isLocked && !submit.isRunning) return const Ok(null);
    await _discount(code);
    _keepChoices();
    return const Ok(null);
  }

  /// Asks what is left to pay with a coupon. None of its uses is taken yet.
  Future<void> _discount(String code) async {
    final answer = await _sessions.whenIn(
      () => _holds.price(_holdId, coupon: code),
      onLogin: _onLogin,
    );
    switch (answer) {
      case Ok(value: final priced?):
        state = state.copyWith(
          discounted: priced,
          typedCoupon: null,
          couponRefusal: null,
        );
        await _follow(priced.hold);
      case Ok():
        break;
      case Failed(:final failure):
        state = state.copyWith(
          discounted: null,
          typedCoupon: code,
          couponRefusal: failure,
        );
    }
  }

  Future<Result<Order?>> _submit() async {
    // A code that was typed and not applied is still meant to count. One that
    // was refused is not: the person has seen it, and the price without it.
    if (state.hasCouponToCheck) {
      await applyCoupon.execute();
      if (state.coupon == null) return const Ok(null);
    }
    final answer = await _sessions.whenIn<Order?>(() async {
      final draft = state.draft;
      if (draft == null) return const Ok(null);
      return await _placeOrder(draft);
    }, onLogin: _onLogin);
    switch (answer) {
      case Ok(value: final order?):
        _leaveTo(order);
      case Ok():
        break;
      case Failed(failure: NoAnswerFailure()):
        state = state.copyWith(isInDoubt: true);
      case Failed(:final failure):
        await _onRefused(failure);
    }
    return answer;
  }

  /// The seats may not be kept anymore, or the coupon may not be good. The
  /// words of the server say which; what to do about it, only the prices do.
  Future<void> _onRefused(Failure failure) async {
    final code = state.coupon?.code;
    // There is no order, not even from the time that no answer came.
    if (failure.isRefusal) state = state.copyWith(isInDoubt: false);
    switch (failure.isRefusal ? await _holds.price(_holdId) : null) {
      case Ok(:final value):
        await _show(value);
        if (!_isOver && code != null) await _discount(code);
        if (!_isOver && state.couponRefusal == null) _tell(failure);
      case Failed() || null:
        _tell(failure);
    }
  }

  Future<Result<HoldStatus?>> _release() async {
    final hold = state.hold;
    if (hold == null) return const Ok(null);
    final answer = await _sessions.whenIn(
      () => _holds.release(hold),
      onLogin: _onLogin,
    );
    switch (answer) {
      // The screen closes: nobody has to be told of what they did.
      case Ok(value: HoldStatus.released):
        _deadline?.cancel();
        await _pending.drop(hold.id);
      case Ok(value: final status?):
        await _follow(hold.copyWith(status: status, seats: const []));
      case Ok():
        break;
      case Failed(:final failure):
        if (!await _hasBecomeOrder()) _tell(failure);
    }
    return answer;
  }

  /// Looks for the order that this phone did not hear of.
  Future<bool> _hasBecomeOrder() async {
    switch (await _orders.ofHold(_holdId)) {
      case Ok(value: final order?):
        await _goOnWith(order);
        return true;
      case Ok():
        state = state.copyWith(isInDoubt: false);
        return false;
      case Failed():
        return false;
    }
  }

  /// The server takes a while to end a hold, and may be out of reach by then.
  /// One that is past its time and still here is asked about again, but never
  /// at once: that would be a loop.
  void _countDown() {
    _deadline?.cancel();
    final expiresAt = state.hold?.expiresAt;
    if (expiresAt == null || _isPaused || state.order != null) return;
    final left = expiresAt.difference(now);
    _deadline = Timer(
      (left.isNegative ? Duration.zero : left) + const Duration(seconds: 1),
      () => unawaited(_check()),
    );
  }

  /// A hold may end somewhere else: on the site, on another phone, by the
  /// clock.
  Future<void> _check() async {
    final hold = state.hold;
    if (hold == null || !hold.isOpen || state.order != null) return;
    // The answer on its way may say it all.
    if (load.isRunning || submit.isRunning || release.isRunning) {
      return _countDown();
    }
    if (state.isInDoubt && await _hasBecomeOrder()) return;
    // While in doubt, the seats may well be of the person.
    if (state.isInDoubt) return _countDown();
    await _follow(await _holds.refresh(hold));
  }

  void _tell(Failure failure) => state = state.copyWith(refusal: failure);
}
