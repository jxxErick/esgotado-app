import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/orders/view_models/orders_state.dart';
import 'package:soldout/ui/features/orders/view_models/orders_view_model.dart';

import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_orders.dart';

void main() {
  const moment = Duration(seconds: 1);
  const pace = Duration(seconds: 5);

  late FakeTime time;
  late FakeOrderRepository orders;
  late FakeSessionRepository sessions;

  setUp(() {
    time = FakeTime();
    orders = FakeOrderRepository(orders: [someOrder(status: .confirmed)]);
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
  });

  Future<OrdersViewModel> open() async {
    final viewModel = time.run(() {
      final viewModel = OrdersViewModel(
        orders: orders,
        sessions: sessions,
        clock: ServerClock(),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    });
    addTearDown(viewModel.dispose);
    await time.pass(moment);
    return viewModel;
  }

  OrderStatus? statusIn(OrdersViewModel viewModel) =>
      viewModel.state.orders?.first.status;

  test('shows what the server has', () async {
    final viewModel = await open();

    expect(viewModel.state, OrdersState(orders: orders.orders));
  });

  test('asks only once when nothing else can happen', () async {
    final viewModel = await open();
    orders.lookFailures.add(const OfflineFailure());

    await time.pass(const Duration(minutes: 1));

    expect(viewModel.state.failure, isNull);
  });

  for (final status in const <OrderStatus>[.awaitingPayment, .refunding]) {
    test('follows the ones that are ${status.name}', () async {
      orders.change('order-1', status);
      final viewModel = await open();
      orders.change('order-1', .refunded);

      expect(statusIn(viewModel), status);
      await time.pass(pace);
      expect(statusIn(viewModel), OrderStatus.refunded);
    });
  }

  test('with no internet, keeps the last list and goes on asking', () async {
    orders.change('order-1', .awaitingPayment);
    final viewModel = await open();
    orders.lookFailures.add(const OfflineFailure());

    await time.pass(pace);
    expect(viewModel.state.failure, const OfflineFailure());
    expect(statusIn(viewModel), OrderStatus.awaitingPayment);

    await time.pass(pace);
    expect(viewModel.state.failure, isNull);
  });

  test('asks nothing while nobody looks, and at once after', () async {
    orders.change('order-1', .awaitingPayment);
    final viewModel = await open();
    time.run(viewModel.pause);
    orders.change('order-1', .confirmed);

    await time.pass(const Duration(minutes: 1));
    expect(statusIn(viewModel), OrderStatus.awaitingPayment);

    time.run(viewModel.resume);
    await time.pass(moment);
    expect(statusIn(viewModel), OrderStatus.confirmed);
  });

  group('without a login', () {
    test('asks for it before anything else', () async {
      sessions.session.value = null;
      final viewModel = await open();

      expect(
        viewModel.state,
        const OrdersState(failure: SessionEndedFailure()),
      );

      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);
      expect(viewModel.state, OrdersState(orders: orders.orders));
    });

    test('that ended, asks nothing more until somebody comes in', () async {
      orders.change('order-1', .awaitingPayment);
      final viewModel = await open();
      orders.lookFailures.add(const SessionEndedFailure());

      await time.pass(pace);
      expect(viewModel.state.failure, const SessionEndedFailure());
      await time.pass(const Duration(minutes: 1));
      expect(viewModel.state.failure, const SessionEndedFailure());
      time.run(viewModel.resume);
      await time.pass(moment);
      expect(viewModel.state.failure, const SessionEndedFailure());
    });

    test('of who gives up, stays as it was', () async {
      sessions.session.value = null;
      sessions.answer = const Ok(false);
      final viewModel = await open();

      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);

      expect(viewModel.state.failure, const SessionEndedFailure());
    });
  });
}
