import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';

void main() {
  const moment = Duration(seconds: 1);

  /// Six minutes before the end of all that is pending here.
  final now = DateTime.utc(2027, 1, 10, 13, 28);
  final seats = somePending(id: 'hold-9', kind: .hold, eventId: 'event-9');

  late FakeTime time;
  late FakeHoldRepository holds;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;

  setUp(() {
    line = FakeWaitingRoomRepository();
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
          followLine: lineFollower(line: line, pending: pending),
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

  group('the line', () {
    /// Heard 24 seconds before the app opens, to be asked about 6 after.
    PendingItem placeOf({int position = 4812}) => somePendingPlace(
      somePlace(
        position: position,
        turnAt: now.add(const Duration(minutes: 16)),
        heardAt: now.subtract(const Duration(seconds: 24)),
      ),
    );
    final pass = somePass(expiresAt: now.add(const Duration(minutes: 15)));

    test('is asked about only when the server said to', () async {
      final viewModel = await open(items: [placeOf()]);
      line.answers = [
        Ok(
          somePlace(
            position: 4512,
            heardAt: now.add(const Duration(seconds: 6)),
          ),
        ),
      ];

      await time.pass(const Duration(seconds: 4));
      expect(line.questions, 0);

      await time.pass(const Duration(seconds: 2));
      expect(line.questions, 1);
      expect(viewModel.state.items.single.place?.position, 4512);

      await time.pass(const Duration(seconds: 28));
      expect(line.questions, 1);
      await time.pass(const Duration(seconds: 2));
      expect(line.questions, 2);
    });

    test('is asked about at once if the time went by meanwhile', () async {
      final viewModel = await open(items: [placeOf()]);
      time.run(viewModel.pause);
      await time.pass(const Duration(minutes: 5));
      expect(line.questions, 0);

      time.run(viewModel.resume);
      await time.pass(moment);

      expect(line.questions, 1);
    });

    test('with no answer, is asked about again without hurry', () async {
      await open(items: [placeOf()]);

      await time.pass(const Duration(seconds: 21));

      expect(line.questions, 4);
    });

    test('that comes to an end is told, once', () async {
      final viewModel = await open(items: [placeOf()]);
      line.answers = [Ok(pass)];
      expect(viewModel.state.hasTurnCome, isFalse);

      await time.pass(const Duration(seconds: 6));
      expect(viewModel.state.items, [somePendingPass(pass)]);
      expect(viewModel.state.hasTurnCome, isTrue);

      viewModel.turnTold();
      await time.pass(const Duration(seconds: 30));
      expect(viewModel.state.hasTurnCome, isFalse);
    });

    test('that ends on another screen is told by that one', () async {
      final viewModel = await open(items: [placeOf()]);

      time.run(() {
        viewModel.pause();
        unawaited(pending.keep(somePendingPass(pass)));
      });
      await time.pass(moment);

      expect(viewModel.state.items, [somePendingPass(pass)]);
      expect(viewModel.state.hasTurnCome, isFalse);
    });

    test('leaves a pass, that is asked about only at its end', () async {
      final viewModel = await open(items: [somePendingPass(pass)]);
      expect(viewModel.state.hasTurnCome, isFalse);
      final questions = line.questions;

      await time.pass(const Duration(minutes: 14, seconds: 58));
      expect(line.questions, questions);
      expect(viewModel.state.over, isNull);

      await time.pass(const Duration(seconds: 2));
      expect(viewModel.state.over?.outcome, PendingOutcome.turnLost);
      expect(viewModel.state.items, isEmpty);
    });

    test('does not slow down the news of the bank', () async {
      await open(
        items: [
          somePending(eventId: 'event-2'),
          placeOf(),
        ],
      );
      final looks = orders.looks;

      await time.pass(const Duration(seconds: 15));

      expect(orders.looks, greaterThanOrEqualTo(looks + 3));
    });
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
