import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';

void main() {
  const moment = Duration(seconds: 1);

  /// Six minutes before the end of all that is pending here.
  final now = DateTime.utc(2027, 1, 10, 13, 28);
  final seats = somePending(id: 'hold-9', kind: .hold, eventId: 'event-9');

  late FakeTime time;
  late FakeHoldRepository holds;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;

  setUp(() {
    time = FakeTime();
    holds = FakeHoldRepository()..truth = someHold(id: 'hold-9');
    orders = FakeOrderRepository(orders: [someOrder()]);
    pending = FakePendingRepository();
  });

  Future<PendingViewModel> open({List<PendingItem> items = const []}) async {
    pending.items = items;
    final viewModel = time.run(() {
      final clock = ServerClock()..learn(now, trip: Duration.zero);
      return PendingViewModel(
        pending: pending,
        check: CheckPendingUseCase(
          pending: pending,
          holds: holds,
          orders: orders,
          tickets: FakeTicketRepository(),
          clock: clock,
        ),
        clock: clock,
      );
    });
    addTearDown(viewModel.dispose);
    await time.pass(moment);
    return viewModel;
  }

  test('shows what the phone kept from the last time', () async {
    final viewModel = await open(items: [somePending(), seats]);

    expect(viewModel.state.items, [somePending(), seats]);
    expect(viewModel.state.over, isNull);
  });

  test('asks at once what became of it', () async {
    orders.change('order-1', .confirmed);

    final viewModel = await open(items: [somePending()]);

    expect(viewModel.state.items, isEmpty);
    expect(viewModel.state.over?.outcome, PendingOutcome.paid);
  });

  test('says what ended for long enough to be read, and no longer', () async {
    final viewModel = await open(items: [somePending()]);
    orders.change('order-1', .refused);

    await time.pass(const Duration(seconds: 5));
    expect(viewModel.state.over?.outcome, PendingOutcome.refused);
    await time.pass(const Duration(seconds: 2));
    expect(viewModel.state.over, isNotNull);
    await time.pass(moment);
    expect(viewModel.state.over, isNull);
  });

  test('says one thing at a time', () async {
    orders.change('order-1', .confirmed);
    holds.truth = someHold(id: 'hold-9', status: .released);

    final viewModel = await open(items: [somePending(), seats]);
    expect(viewModel.state.over?.outcome, PendingOutcome.paid);

    await time.pass(const Duration(seconds: 4));
    expect(viewModel.state.over?.outcome, PendingOutcome.released);
    await time.pass(const Duration(seconds: 4));
    expect(viewModel.state.over, isNull);
  });

  test('asks again while there is an order to be paid', () async {
    await open(items: [somePending()]);
    final looks = orders.looks;

    await time.pass(const Duration(seconds: 15));

    expect(orders.looks, looks + 3);
  });

  test('seats only run out of time, and need no question before', () async {
    final viewModel = await open(items: [seats]);
    holds.truth = null;

    await time.pass(const Duration(minutes: 5, seconds: 58));
    expect(viewModel.state.items, [seats]);
    expect(viewModel.state.over, isNull);

    await time.pass(const Duration(seconds: 2));
    expect(viewModel.state.items, isEmpty);
    expect(viewModel.state.over?.outcome, PendingOutcome.timeOver);
  });

  test('what another screen changes shows here too', () async {
    final viewModel = await open(items: [seats]);

    time.run(() => unawaited(pending.drop('hold-9')));
    await time.pass(moment);

    expect(viewModel.state.items, isEmpty);
    expect(viewModel.state.over, isNull);
  });

  group('while nobody looks', () {
    test('asks nothing, and asks at once when somebody does', () async {
      final viewModel = await open(items: [somePending()]);
      time.run(viewModel.pause);
      final looks = orders.looks;

      await time.pass(const Duration(minutes: 1));
      expect(orders.looks, looks);

      time.run(viewModel.resume);
      await time.pass(moment);
      expect(orders.looks, looks + 1);
    });

    test('what was on the way is not news anymore', () async {
      final viewModel = await open(items: [somePending()]);
      orders
        ..change('order-1', .confirmed)
        ..delay = time.run(() => Future<void>.delayed(moment * 6));
      await time.pass(const Duration(seconds: 5));

      time.run(viewModel.pause);
      await time.pass(const Duration(seconds: 10));

      expect(viewModel.state.over, isNull);
      expect(viewModel.state.items, isEmpty);
    });

    test('what was being said is not said again', () async {
      orders.change('order-1', .confirmed);
      final viewModel = await open(items: [somePending()]);
      expect(viewModel.state.over, isNotNull);

      time.run(viewModel.pause);

      expect(viewModel.state.over, isNull);
    });
  });
}
