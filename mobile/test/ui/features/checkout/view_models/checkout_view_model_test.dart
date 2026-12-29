import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/use_cases/place_order_use_case.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_state.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';

const _c7 = 'stalls-C7';
const _c8 = 'stalls-C8';

ServerFailure _refusal(String detail, {int status = 409}) => ServerFailure(
  status: status,
  type: 'urn:soldout:problem:conflict',
  title: 'Conflito',
  detail: detail,
);

void main() {
  late FakeHoldRepository holds;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeSessionRepository sessions;
  late CheckoutViewModel viewModel;

  /// What the screen would have told, in order.
  late List<Failure> told;

  /// Ten minutes before the end of the hold.
  final now = DateTime.utc(2027, 1, 10, 13, 24);

  CheckoutViewModel open() {
    final viewModel = CheckoutViewModel(
      holdId: 'hold-1',
      holds: holds,
      orders: orders,
      placeOrder: PlaceOrderUseCase(orders: orders, pending: pending),
      pending: pending,
      sessions: sessions,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    );
    return viewModel..addListener(() {
      final refusal = viewModel.state.refusal;
      if (refusal == null) return;
      told.add(refusal);
      viewModel.refusalShown();
    });
  }

  setUp(() {
    holds = FakeHoldRepository(open: someHold());
    orders = FakeOrderRepository();
    pending = FakePendingRepository(
      items: [somePending(id: 'hold-1', kind: .hold)],
    );
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    told = [];
    viewModel = open();
  });
  tearDown(() => viewModel.dispose());

  CheckoutState state() => viewModel.state;

  Future<void> applyCoupon(String code) {
    viewModel.typeCoupon(code);
    return viewModel.applyCoupon.execute();
  }

  group('opening', () {
    test('starts with the seats, and then brings what they cost', () async {
      expect(state().hold, someHold());
      expect(state().total, isNull);

      await viewModel.load.execute();

      expect(state().totalOf(_c7), const Money(19800));
      expect(state().tickets, const Money(36000));
      expect(state().fee, const Money(3600));
      expect(state().discount, isNull);
      expect(state().total, const Money(39600));
      expect(holds.priced, [null]);
    });

    test('everything is chosen already', () {
      expect(state().typeOf(_c7), TicketType.full);
      expect(state().method, PaymentMethod.pix);
      expect(state().typedCoupon, isNull);
      expect(viewModel.isLocked, isFalse);
    });

    test('knows nothing of a hold from another day until it asks', () async {
      viewModel.dispose();
      holds
        ..open.value = const {}
        ..truth = someHold();
      viewModel = open();
      expect(state().isWaiting, isTrue);

      await viewModel.load.execute();

      expect(state().hold, someHold());
    });

    test('the choices from before are still there', () async {
      await pending.keepDraft(
        const OrderDraft(
          holdId: 'hold-1',
          types: {_c7: .full, _c8: .half},
          method: .card,
          coupon: 'ROCK10',
        ),
      );
      viewModel.dispose();
      viewModel = open();
      expect(state().typeOf(_c8), TicketType.half);
      expect(state().method, PaymentMethod.card);

      await viewModel.load.execute();

      expect(state().coupon?.code, 'ROCK10');
      expect(state().total, const Money(26730));
    });

    test('is only for who is in', () async {
      sessions.session.value = null;

      await viewModel.load.execute();
      expect(state().failure, isA<SessionEndedFailure>());
      expect(holds.priced, isEmpty);

      sessions.answer = const Ok(false);
      await viewModel.signIn.execute();
      expect(state().failure, isA<SessionEndedFailure>());

      sessions.answer = const Ok(true);
      await viewModel.signIn.execute();
      expect(state().failure, isNull);
      expect(state().total, isNotNull);
    });

    test('says when there is no internet, and tries again', () async {
      holds.priceFailures.add(const OfflineFailure());

      await viewModel.load.execute();
      expect(state().failure, isA<OfflineFailure>());

      await viewModel.load.execute();
      expect(state().failure, isNull);
      expect(state().total, isNotNull);
    });

    test('goes on with the order that the hold is already', () async {
      orders.orders = [someOrder(id: 'order-9', holdId: 'hold-9'), someOrder()];

      await viewModel.load.execute();

      expect(state().order?.id, 'order-1');
      expect(pending.items, [somePending()]);
    });

    test('does not need the orders to go on with the hold', () async {
      orders.lookFailures.add(const OfflineFailure());

      await viewModel.load.execute();

      expect(state().failure, isNull);
      expect(state().total, isNotNull);
    });

    test('says when the hold is over', () async {
      holds.truth = someHold(status: .released, seats: []);

      await viewModel.load.execute();

      expect(state().hold?.status, HoldStatus.released);
      expect(state().draft, isNull);
      expect(pending.items, isEmpty);
    });

    test('looks again for the order of a hold that was paid', () async {
      holds.truth = someHold(status: .paid, seats: []);
      orders
        ..orders = [someOrder(status: .confirmed)]
        ..lookFailures.add(const OfflineFailure());

      await viewModel.load.execute();

      expect(state().order?.id, 'order-1');
      expect(pending.items, isEmpty);
    });
  });

  group('choosing', () {
    setUp(() => viewModel.load.execute());

    test('who pays half changes what there is to pay', () {
      expect(state().hasHalf, isFalse);

      viewModel.chooseType(_c8, .half);

      expect(state().hasHalf, isTrue);
      expect(state().totalOf(_c7), const Money(19800));
      expect(state().totalOf(_c8), const Money(9900));
      expect(state().total, const Money(29700));

      viewModel.chooseType(_c8, .full);
      expect(state().total, const Money(39600));
    });

    test('is not forgotten when the screen closes', () {
      viewModel
        ..chooseType(_c8, .half)
        ..chooseMethod(.card);

      expect(
        pending.draftOf('hold-1'),
        const OrderDraft(
          holdId: 'hold-1',
          types: {_c7: .full, _c8: .half},
          method: .card,
        ),
      );
    });
  });

  group('the coupon', () {
    setUp(() => viewModel.load.execute());

    test('comes off the tickets, and the fee comes down with them', () async {
      viewModel.chooseType(_c8, .half);
      await applyCoupon(' rock10 ');

      expect(holds.priced, [null, 'rock10']);
      expect(state().coupon?.code, 'ROCK10');
      expect(state().typedCoupon, isNull);
      expect(state().tickets, const Money(27000));
      expect(state().discount, const Money(2700));
      expect(state().fee, const Money(2430));
      expect(state().total, const Money(26730));
      expect(pending.draftOf('hold-1')?.coupon, 'ROCK10');
    });

    test('may be taken off, with nothing to ask', () async {
      await applyCoupon('ROCK10');
      viewModel.removeCoupon();

      expect(state().coupon, isNull);
      expect(state().typedCoupon, isNull);
      expect(state().total, const Money(39600));
      expect(holds.priced, hasLength(2));
      expect(pending.draftOf('hold-1')?.coupon, isNull);
    });

    test('that is not good says why, and stays to be fixed', () async {
      await applyCoupon('ROCK99');

      expect(state().typedCoupon, 'ROCK99');
      expect(state().couponRefusal, isA<ServerFailure>());
      expect(state().total, const Money(39600));
      expect(told, isEmpty);

      viewModel.typeCoupon('ROCK9');
      expect(state().couponRefusal, isNull);
    });

    test('with nothing typed asks for nothing', () async {
      await applyCoupon('  ');

      expect(holds.priced, [null]);
      expect(state().couponRefusal, isNull);
    });

    test('may tell that the hold is over', () async {
      holds.truth = someHold(status: .expired, seats: []);

      await applyCoupon('ROCK10');

      expect(state().hold?.status, HoldStatus.expired);
      expect(pending.items, isEmpty);
    });
  });

  group('closing the order', () {
    setUp(() => viewModel.load.execute());

    test('sends the choices, and leaves with the order', () async {
      viewModel.chooseType(_c8, .half);
      await applyCoupon('ROCK10');

      await viewModel.submit.execute();

      expect(orders.placed, [
        const OrderDraft(
          holdId: 'hold-1',
          types: {_c7: .full, _c8: .half},
          method: .pix,
          coupon: 'ROCK10',
        ),
      ]);
      expect(state().order?.id, 'order-1');
      expect(pending.items.single.kind.name, 'pix');
      expect(viewModel.isLocked, isTrue);
    });

    test('counts a coupon that was typed and not applied', () async {
      viewModel.typeCoupon('ROCK10');

      await viewModel.submit.execute();

      expect(orders.placed.single.coupon, 'ROCK10');
    });

    test('but does not go on without it when it is not good', () async {
      viewModel.typeCoupon('ROCK99');

      await viewModel.submit.execute();

      expect(orders.placed, isEmpty);
      expect(state().couponRefusal, isNotNull);
      expect(state().order, isNull);
    });

    test('until who has seen that closes it for the price there is', () async {
      await applyCoupon('ROCK99');
      expect(state().total, const Money(39600));

      await viewModel.submit.execute();

      expect(orders.placed.single.coupon, isNull);
      expect(state().order?.id, 'order-1');
    });

    test('asks again about a coupon that had no answer', () async {
      holds.priceFailures.add(const OfflineFailure());
      await applyCoupon('ROCK10');
      expect(state().coupon, isNull);

      await viewModel.submit.execute();

      expect(orders.placed.single.coupon, 'ROCK10');
    });

    group('with no answer', () {
      setUp(() async {
        viewModel.chooseType(_c8, .half);
        orders.placeFailures.add(const NoAnswerFailure());
        await viewModel.submit.execute();
      });

      test('the choices stay as they went', () {
        expect(state().isInDoubt, isTrue);
        expect(viewModel.isLocked, isTrue);
        expect(told, isEmpty);

        viewModel
          ..chooseType(_c8, .full)
          ..chooseMethod(.card)
          ..removeCoupon();

        expect(state().typeOf(_c8), TicketType.half);
        expect(state().method, PaymentMethod.pix);
      });

      test('asking again gives the order that there is', () async {
        await viewModel.submit.execute();

        expect(state().order?.id, 'order-1');
        expect(orders.orders, hasLength(1));
        expect(state().isInDoubt, isFalse);
      });

      test('no internet says nothing of it either', () async {
        orders.placeFailures.add(const OfflineFailure());
        await viewModel.submit.execute();

        expect(told.single, isA<OfflineFailure>());
        expect(state().isInDoubt, isTrue);
      });

      test('a refusal means that there was no order', () async {
        orders.placeFailures.add(_refusal('Hoje não.'));
        await viewModel.submit.execute();

        expect(state().isInDoubt, isFalse);
        expect(viewModel.isLocked, isFalse);
      });

      test('coming back to the screen finds out', () async {
        viewModel
          ..pause()
          ..resume();
        await pumpEventQueue();

        expect(state().order?.id, 'order-1');
      });
    });

    test('with no internet the choices are still free', () async {
      orders.placeFailures.add(const OfflineFailure());

      await viewModel.submit.execute();

      expect(told.single, isA<OfflineFailure>());
      expect(viewModel.isLocked, isFalse);
      expect(state().order, isNull);
    });

    test('too late, it says that the time is over', () async {
      orders.placeFailures.add(
        _refusal('O tempo da reserva acabou. Escolha os assentos de novo.'),
      );
      holds.truth = someHold(status: .expired, seats: []);

      await viewModel.submit.execute();

      expect(state().hold?.status, HoldStatus.expired);
      expect(told, isEmpty, reason: 'The screen itself says it');
    });

    test('a coupon that ran out goes back to its field', () async {
      await applyCoupon('ROCK10');
      final ranOut = _refusal('O cupom ROCK10 já foi usado todas as vezes.');
      orders.placeFailures.add(ranOut);
      // The price without it, and then the price with it.
      holds.priceFailures.addAll([ranOut]);
      holds.failPricesOnlyWithCoupon = true;

      await viewModel.submit.execute();

      expect(state().typedCoupon, 'ROCK10');
      expect(state().couponRefusal, ranOut);
      expect(state().total, const Money(39600));
      expect(told, isEmpty);
    });

    test('any other refusal is told in the words of the server', () async {
      final refusal = _refusal('Hoje não.', status: 422);
      orders.placeFailures.add(refusal);

      await viewModel.submit.execute();

      expect(told, [refusal]);
      expect(state().hold?.isOpen, isTrue);
    });

    test('takes a login when the one before is over', () async {
      sessions.session.value = null;
      final page = Completer<void>();
      sessions.delay = page.future;

      final closing = viewModel.submit.execute();
      expect(state().isSigningIn, isTrue);
      page.complete();
      await closing;

      expect(state().isSigningIn, isFalse);
      expect(state().order?.id, 'order-1');
    });

    test('and nothing goes when the person gives up on it', () async {
      sessions
        ..session.value = null
        ..answer = const Ok(false);

      await viewModel.submit.execute();

      expect(orders.placed, isEmpty);
      expect(state().order, isNull);
      expect(told, isEmpty);
    });
  });

  group('the time', () {
    late FakeTime time;

    setUp(() {
      time = FakeTime();
      viewModel.dispose();
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel;
      });
    });

    const almost = Duration(minutes: 9, seconds: 59);
    const rest = Duration(seconds: 3);

    test('runs out by the clock of the server', () async {
      await time.pass(almost);
      expect(state().hold?.isOpen, isTrue);

      holds.truth = someHold(status: .expired, seats: []);
      await time.pass(rest);

      expect(state().hold?.status, HoldStatus.expired);
      expect(pending.items, isEmpty);
    });

    test('is not up while the server may have the order', () async {
      orders.placeFailures.add(const NoAnswerFailure());
      time.run(() => unawaited(viewModel.submit.execute()));
      await time.pass(almost);
      expect(state().isInDoubt, isTrue);

      // It cannot say so yet.
      orders.lookFailures.add(const OfflineFailure());
      holds.truth = someHold(status: .expired, seats: []);
      await time.pass(const Duration(seconds: 2));
      expect(state().hold?.isOpen, isTrue);

      await time.pass(const Duration(seconds: 2));
      expect(state().order?.id, 'order-1');
    });

    test('is up when the server does not have it', () async {
      orders
        ..placeFailures.add(const NoAnswerFailure())
        ..isPlacedAnyway = false;
      time.run(() => unawaited(viewModel.submit.execute()));

      holds.truth = someHold(status: .expired, seats: []);
      await time.pass(almost + rest);

      expect(state().isInDoubt, isFalse);
      expect(state().hold?.status, HoldStatus.expired);
    });

    test('is nobody’s business after the screen closes', () async {
      final slow = Completer<void>();
      holds.delay = slow.future;
      final closed = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel;
      });
      await time.pass(rest);

      closed.dispose();
      slow.complete();
      viewModel.pause();
      final asked = holds.refreshes;
      await time.pass(almost + rest);

      expect(holds.refreshes, asked);
    });

    test('is looked at when the person comes back, and not before', () async {
      await time.pass(const Duration(minutes: 1));
      final asked = holds.refreshes;
      viewModel.pause();
      holds.truth = someHold(status: .released, seats: []);
      await time.pass(const Duration(hours: 1));
      expect(holds.refreshes, asked);

      time.run(viewModel.resume);
      await time.pass(const Duration(seconds: 1));

      expect(state().hold?.status, HoldStatus.released);
    });
  });

  group('letting go', () {
    setUp(() => viewModel.load.execute());

    test('gives the seats back', () async {
      await viewModel.release.execute();

      expect(holds.released, ['hold-1']);
      expect(pending.items, isEmpty);
      expect(
        viewModel.release.result,
        isA<Ok<HoldStatus?>>().having(
          (it) => it.value,
          'status',
          HoldStatus.released,
        ),
      );
    });

    test('is too late when it became an order somewhere else', () async {
      orders.orders = [someOrder()];
      holds.releaseFailure = _refusal('Essa reserva já virou um pedido.');

      await viewModel.release.execute();

      expect(state().order?.id, 'order-1');
      expect(told, isEmpty);
    });

    test('says how the hold ended, when it was before this', () async {
      holds.releaseStatus = .expired;

      await viewModel.release.execute();

      expect(state().hold?.status, HoldStatus.expired);
    });

    test('keeps them when no answer comes', () async {
      holds.releaseFailure = const NoAnswerFailure();

      await viewModel.release.execute();

      expect(state().hold?.isOpen, isTrue);
      expect(told.single, isA<NoAnswerFailure>());
    });
  });
}
