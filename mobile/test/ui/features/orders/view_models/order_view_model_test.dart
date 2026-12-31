import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/orders/view_models/order_state.dart';
import 'package:soldout/ui/features/orders/view_models/order_view_model.dart';

import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';

ServerFailure _failure(int status) => ServerFailure(
  status: status,
  type: 'about:blank',
  title: 'Não',
  detail: 'Não deu.',
);

void main() {
  late FakeTime time;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeTicketRepository tickets;
  late FakeSessionRepository sessions;
  late OrderViewModel viewModel;

  /// Ten minutes before the order ends.
  final now = DateTime.utc(2027, 1, 10, 13, 24);
  const moment = Duration(milliseconds: 500);
  const round = Duration(seconds: 2);

  OrderViewModel open() => time.run(
    () => OrderViewModel(
      orderId: 'order-1',
      orders: orders,
      pending: pending,
      tickets: tickets,
      sessions: sessions,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    ),
  );

  setUp(() {
    time = FakeTime();
    orders = FakeOrderRepository(orders: [someOrder()]);
    pending = FakePendingRepository();
    tickets = FakeTicketRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    viewModel = open();
  });
  tearDown(() => viewModel.dispose());

  OrderState state() => viewModel.state;

  Future<void> load() async {
    time.run(() => unawaited(viewModel.load.execute()));
    await time.pass(moment);
  }

  test('brings the order and what the bank needs, at once', () async {
    expect(state().order, isNull);

    await load();

    expect(state().order, someOrder());
    expect(state().pix, FakeOrderRepository.pix);
    expect(state().isAwaitingPayment, isTrue);
    expect(orders.looks, 1);
    // This phone may not have been where the order was placed.
    expect(pending.items, [somePending()]);
  });

  test('starts with what this phone knows already', () async {
    await orders.find('order-1');
    viewModel.dispose();
    viewModel = open();

    expect(state().order, someOrder());
  });

  test('asks again every two seconds, one question at a time', () async {
    await load();
    await time.pass(const Duration(seconds: 6));
    expect(orders.looks, 4);

    final slow = Completer<void>();
    orders.delay = slow.future;
    await time.pass(const Duration(seconds: 10));
    expect(orders.looks, 5);

    slow.complete();
    await time.pass(round + moment);
    expect(orders.looks, 6);
  });

  test('is in a hurry while there is no code to pay with', () async {
    orders.charge = null;
    await load();
    expect(state().needsPix, isTrue);

    orders.charge = FakeOrderRepository.pix;
    await time.pass(const Duration(seconds: 1));

    expect(state().pix, FakeOrderRepository.pix);
    expect(state().needsPix, isFalse);
  });

  test('sees the payment come, and stops asking', () async {
    await load();
    orders.change('order-1', .confirmed);
    await time.pass(round);

    expect(state().order?.status, OrderStatus.confirmed);
    expect(state().wasPaidHere, isTrue);
    expect(state().isMoving, isFalse);
    expect(pending.items, isEmpty);

    final looks = orders.looks;
    await time.pass(const Duration(minutes: 1));
    expect(orders.looks, looks);
  });

  test('brings the tickets to the phone once it is paid', () async {
    await load();
    expect(tickets.questions, 0);

    final slow = Completer<void>();
    tickets.delay = slow.future;
    orders.change('order-1', .confirmed);
    await time.pass(round);
    expect(tickets.questions, 1);
    expect(state().order?.status, OrderStatus.confirmed);
    expect(state().hasTickets, isNull);

    slow.complete();
    await time.pass(moment);
    expect(state().hasTickets, isTrue);
  });

  test('says when they did not come', () async {
    tickets.failure = const OfflineFailure();
    orders.change('order-1', .confirmed);
    await load();

    expect(state().hasTickets, isFalse);
  });

  test('one that was paid before is no news', () async {
    orders.change('order-1', .confirmed);
    await load();

    expect(state().order?.status, OrderStatus.confirmed);
    expect(state().wasPaidHere, isFalse);
  });

  test('a card has no code to wait for', () async {
    orders
      ..orders = [someOrder(method: .card)]
      ..charge = null;
    await load();

    expect(state().needsPix, isFalse);
    orders.change('order-1', .refused);
    await time.pass(round);

    expect(state().order?.status, OrderStatus.refused);
    expect(pending.items, isEmpty);
  });

  test('money on its way back is worth looking at', () async {
    orders.change('order-1', .refunding);
    await load();

    orders.change('order-1', .refunded);
    await time.pass(round);

    expect(state().order?.status, OrderStatus.refunded);
  });

  group('when an answer does not come', () {
    test('what is on the screen stays, and it asks again', () async {
      await load();
      orders.lookFailures.add(const OfflineFailure());
      await time.pass(round);

      expect(state().failure, isA<OfflineFailure>());
      expect(state().wall, isNull);
      expect(state().order, isNotNull);

      await time.pass(round);
      expect(state().failure, isNull);
    });

    test('there is nothing to show before the first one', () async {
      orders.lookFailures.add(_failure(503));
      await load();
      expect(state().wall, isA<ServerFailure>());

      await time.pass(round);
      expect(state().wall, isNull);
      expect(state().order, isNotNull);
    });

    for (final status in const [403, 404]) {
      test('$status is not worth asking again', () async {
        orders.lookFailures.add(_failure(status));
        await load();
        expect(state().wall, isA<ServerFailure>());

        await time.pass(const Duration(minutes: 1));
        expect(orders.looks, 1);
      });
    }

    test('the code of the Pix is asked for again', () async {
      orders.pixFailures.add(const OfflineFailure());
      await load();
      expect(state().needsPix, isTrue);
      expect(state().failure, isNull);

      await time.pass(const Duration(seconds: 1));
      expect(state().needsPix, isFalse);
    });
  });

  group('only for who is in', () {
    test('asks nothing before that', () async {
      sessions.session.value = null;
      await load();
      expect(state().wall, isA<SessionEndedFailure>());
      expect(orders.looks, 0);

      sessions.answer = const Ok(false);
      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);
      expect(state().wall, isA<SessionEndedFailure>());

      sessions.answer = const Ok(true);
      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);
      expect(state().wall, isNull);
      expect(state().order, isNotNull);
    });

    test('a login that ends on the way hides the order', () async {
      await load();
      orders.lookFailures.add(const SessionEndedFailure());
      await time.pass(round);

      expect(state().wall, isA<SessionEndedFailure>());
      final looks = orders.looks;
      await time.pass(const Duration(minutes: 1));
      expect(orders.looks, looks);
    });
  });

  group('the time', () {
    test('is over by the clock of the server', () async {
      await load();
      await time.pass(const Duration(minutes: 9, seconds: 59));
      expect(state().isPastDue, isFalse);

      await time.pass(moment);
      expect(state().isPastDue, isTrue);
      // The money may have come in the last second.
      expect(state().isAwaitingPayment, isTrue);

      orders.change('order-1', .expired);
      await time.pass(round);
      expect(state().order?.status, OrderStatus.expired);
      expect(pending.items, isEmpty);
    });

    test('is over already, when the person takes long to look', () async {
      orders.orders = [someOrder(expiresAt: now)];
      await load();

      expect(state().isPastDue, isTrue);
    });
  });

  group('while nobody looks', () {
    test('it asks nothing, and asks at once when they are back', () async {
      await load();
      viewModel.pause();
      await time.pass(const Duration(minutes: 1));
      expect(orders.looks, 1);

      orders.change('order-1', .confirmed);
      time.run(viewModel.resume);
      await time.pass(moment);

      expect(state().order?.status, OrderStatus.confirmed);
      expect(state().wasPaidHere, isTrue);
    });

    test('an answer from before they left does not count', () async {
      await load();
      final stuck = Completer<void>();
      orders.delay = stuck.future;
      await time.pass(round);
      viewModel.pause();

      orders
        ..delay = null
        ..change('order-1', .confirmed);
      time.run(viewModel.resume);
      await time.pass(moment);
      expect(state().order?.status, OrderStatus.confirmed);

      orders.change('order-1', .awaitingPayment);
      stuck.complete();
      await time.pass(moment);
      expect(state().order?.status, OrderStatus.confirmed);
    });

    test('there is nothing to ask of an order that is over', () async {
      orders.change('order-1', .expired);
      await load();
      viewModel.pause();
      time.run(viewModel.resume);
      await time.pass(moment);

      expect(orders.looks, 1);
    });

    test('nothing starts after the screen closes', () async {
      final closed = open();
      final slow = Completer<void>();
      orders.delay = slow.future;
      time.run(() => unawaited(closed.load.execute()));
      await time.pass(moment);

      closed.dispose();
      slow.complete();
      await time.pass(const Duration(minutes: 1));

      expect(orders.looks, 1);
    });
  });
}
