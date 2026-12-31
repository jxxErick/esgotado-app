import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_end.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';

import '../../fakes/fake_hold_repository.dart';
import '../../fakes/fake_order_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/fake_ticket_repository.dart';
import '../../fakes/some_orders.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';

void main() {
  /// Some minutes before the end of all that is pending here.
  final intime = DateTime.utc(2027, 1, 10, 13, 28);
  final late = DateTime.utc(2027, 1, 10, 13, 34);
  final seats = somePending(id: 'hold-1', kind: .hold);
  const notMine = ServerFailure(
    status: 403,
    type: 'urn:soldout:problem:forbidden',
    title: 'Sem acesso',
    detail: 'Este pedido é de outra pessoa.',
  );

  late FakeHoldRepository holds;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeTicketRepository tickets;

  setUp(() {
    tickets = FakeTicketRepository();
    holds = FakeHoldRepository();
    orders = FakeOrderRepository(orders: [someOrder(holdId: 'hold-9')]);
    pending = FakePendingRepository(items: [seats, somePending()]);
  });

  Future<PendingEnd?> check(PendingItem item, {DateTime? at}) =>
      CheckPendingUseCase(
        pending: pending,
        holds: holds,
        orders: orders,
        tickets: tickets,
        clock: ServerClock()..learn(at ?? intime, trip: Duration.zero),
      )(item);

  Iterable<String> left() => pending.items.map((item) => item.id);

  group('the seats that are kept', () {
    test('go on while the server keeps them', () async {
      holds.truth = someHold();

      expect(await check(seats), isNull);
      expect(left(), contains('hold-1'));
    });

    for (final (status, outcome) in const <(HoldStatus, PendingOutcome?)>[
      (.expired, .timeOver),
      (.released, .released),
      (.paid, .paid),
      (.unknown, null),
    ]) {
      test('are over when they are ${status.name}', () async {
        holds.truth = someHold(status: status);

        expect((await check(seats))?.outcome, outcome);
        expect(left(), isNot(contains('hold-1')));
        expect(tickets.questions, outcome == .paid ? 1 : 0);
      });
    }

    test('are over with the time, whatever the server says', () async {
      holds.truth = someHold();

      expect(
        await check(seats, at: late),
        PendingEnd(item: seats, outcome: .timeOver),
      );
      expect(left(), isNot(contains('hold-1')));
    });

    test('are still there with no internet, until the time is over', () async {
      orders.lookFailures.addAll(const [OfflineFailure(), OfflineFailure()]);

      expect(await check(seats), isNull);
      expect(left(), contains('hold-1'));

      expect((await check(seats, at: late))?.outcome, PendingOutcome.timeOver);
      expect(left(), isNot(contains('hold-1')));
    });

    test('of somebody else leave without a word', () async {
      holds.findFailure = notMine;

      expect(await check(seats), isNull);
      expect(left(), isNot(contains('hold-1')));
    });

    test('may already be an order, that is what is left to pay', () async {
      orders.orders = [someOrder(id: 'order-2')];

      expect(await check(seats), isNull);
      expect(left(), ['order-1', 'order-2']);
    });

    test('may already be paid, on the site', () async {
      orders.orders = [someOrder(id: 'order-2', status: .confirmed)];

      final end = await check(seats);

      expect(end?.outcome, PendingOutcome.paid);
      expect(end?.item.id, 'order-2');
      expect(left(), ['order-1']);
    });
  });

  group('the order', () {
    test('goes on while the bank does not answer', () async {
      expect(await check(somePending()), isNull);
      expect(left(), contains('order-1'));
    });

    test('goes on after its time, until the server ends it', () async {
      expect(await check(somePending(), at: late), isNull);
      expect(left(), contains('order-1'));
    });

    for (final (status, outcome) in const <(OrderStatus, PendingOutcome?)>[
      (.confirmed, .paid),
      (.refused, .refused),
      (.expired, .timeOver),
      (.refunding, .paidTooLate),
      (.refunded, .refunded),
      (.unknown, null),
    ]) {
      test('is over when it is ${status.name}', () async {
        orders.change('order-1', status);

        expect((await check(somePending()))?.outcome, outcome);
        expect(left(), isNot(contains('order-1')));
        expect(tickets.questions, outcome == .paid ? 1 : 0);
      });
    }

    test('is still there with no internet', () async {
      orders.lookFailures.add(const OfflineFailure());

      expect(await check(somePending(), at: late), isNull);
      expect(left(), contains('order-1'));
    });

    test('of somebody else leaves without a word', () async {
      orders.lookFailures.add(notMine);

      expect(await check(somePending()), isNull);
      expect(left(), isNot(contains('order-1')));
    });
  });
}
