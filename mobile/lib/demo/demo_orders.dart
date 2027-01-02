import 'dart:io';

import 'package:clock/clock.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_coupon.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_gate.dart';
import 'package:soldout/demo/demo_holds.dart';
import 'package:soldout/demo/demo_order.dart';
import 'package:soldout/demo/demo_seats.dart';
import 'package:soldout/demo/demo_ticket.dart';

/// What the person buys in the demo, by the rules of the API: one order for
/// each hold, which ends with it unless the money comes before.
class DemoOrders(
  final DemoHolds _holds, {

  /// Where the tickets would go.
  required final String _email,

  /// The ones of other people: no two orders have the same number.
  required final int _numbersTaken,
}) {
  /// The oldest first.
  final _orders = <DemoOrder>[];

  /// The person was here before: the app is not for a stranger to look at.
  void remember(DemoEvent event, List<DemoSeat> seats) {
    final then = clock.now().toUtc().subtract(const Duration(days: 9));
    final order = DemoOrder(
      number: _next,
      holdId: 'de30fffe-0000-4000-8000-000000000000',
      event: event,
      tickets: {
        for (final (index, seat) in seats.indexed)
          seat: index.isEven ? 'FULL' : 'HALF',
      },
      method: 'PIX',
      createdAt: then,
      expiresAt: then.add(const Duration(minutes: 10)),
      ticketEmail: null,
    );
    _orders.add(order..confirm(then));
  }

  List<Object?> toMemory() => [for (final order in _orders) order.toMemory()];

  /// The ones from before the app closed.
  void recall(
    List<Object?> memory, {
    required DemoSeats? Function(String eventId) seatsOf,
  }) {
    for (final order in memory) {
      if (order case {
        'number': final int number,
        'holdId': final String holdId,
        'eventId': final String eventId,
        'tickets': final Map<String, Object?> tickets,
        'method': final String method,
        'createdAt': final String createdAt,
        'expiresAt': final String expiresAt,
        'hasCoupon': final bool hasCoupon,
        'ticketEmail': final String? ticketEmail,
        'status': final String status,
        'confirmedAt': final String? confirmedAt,
        'sentAt': final String? sentAt,
      }) {
        final from = seatsOf(eventId);
        if (from == null) continue;
        final seatIds = tickets.keys.toList();
        final seats = status == 'CONFIRMED'
            ? from.giveBack(seatIds, .sold)
            : from.withIds({...seatIds});
        _orders.add(
          DemoOrder(
              number: number,
              holdId: holdId,
              event: from.event,
              tickets: {for (final seat in seats) seat: '${tickets[seat.id]}'},
              method: method,
              createdAt: DateTime.parse(createdAt),
              expiresAt: DateTime.parse(expiresAt),
              hasCoupon: hasCoupon,
              ticketEmail: ticketEmail,
            )
            ..status = status
            ..confirmedAt = DateTime.tryParse(confirmedAt ?? '')
            ..sentAt = DateTime.tryParse(sentAt ?? ''),
        );
      }
    }
  }

  DemoAnswer place(Object? body) {
    if (body case {
      'holdId': final String holdId,
      'tickets': final List<Object?> tickets,
      'paymentMethod': final String method && ('PIX' || 'CARD'),
    }) {
      final coupon = body['couponCode'];
      final before = _orders.where((order) => order.holdId == holdId);
      if (before.firstOrNull case final order?) return _placed(order);
      final hold = _holds.withId(holdId);
      if (hold == null) return DemoHolds.notFound;
      if (!hold.isOpen) return DemoHolds.over;
      if (coupon is String && !DemoCoupon.isIt(coupon)) {
        return DemoHolds.refused(coupon);
      }
      final types = {
        for (final ticket in tickets)
          if (ticket case {
            'seatId': final String seatId,
            'type': final String type && ('FULL' || 'HALF'),
          })
            seatId: type,
      };
      final order = DemoOrder(
        number: _next,
        holdId: hold.id,
        event: hold.from.event,
        tickets: {for (final seat in hold.seats) seat: ?types[seat.id]},
        method: method,
        createdAt: clock.now().toUtc(),
        expiresAt: hold.expiresAt,
        ticketEmail: _email,
        hasCoupon: coupon != null,
      );
      if (order.tickets.length < hold.seats.length) return DemoAnswer.refused();
      hold.hasOrder = true;
      _orders.add(order);
      return _placed(order);
    }
    return DemoAnswer.refused();
  }

  DemoAnswer all() => DemoAnswer.json([
    for (final order in _orders.reversed) order.toJson(clock.now()),
  ]);

  DemoAnswer find(String id) => switch (_withId(id)) {
    final order? => DemoAnswer.json(order.toJson(clock.now())),
    null => DemoAnswer.notFound('Pedido não encontrado.'),
  };

  Iterable<DemoTicket> get issued => _orders.expand((order) => order.issued);

  DemoAnswer tickets({
    required DemoEntry? Function(DemoTicket ticket) entryOf,
  }) => DemoAnswer.json([
    for (final order in _orders)
      ...order.toTicketsJson(clock.now(), entryOf: entryOf),
  ]);

  DemoAnswer paymentOf(String orderId) =>
      switch (_withId(orderId)?.toPaymentJson(clock.now())) {
        final payment? => DemoAnswer.json(payment),
        null => DemoAnswer.notFound('Pagamento não encontrado.'),
      };

  /// The one that the bank has this charge of.
  DemoOrder? withCharge(String id) =>
      _orders.where((order) => order.chargeId == id).firstOrNull;

  /// Takes the money that came, and ends what nobody paid for in time.
  void settle() {
    final now = clock.now();
    for (final order in _orders.where((order) => order.isPending)) {
      final hold = _holds.withId(order.holdId);
      if (hold == null) continue;
      final paidAt = order.paidAt;
      if (paidAt != null && paidAt.isBefore(hold.expiresAt)) {
        if (now.isBefore(paidAt)) continue;
        order.confirm(paidAt);
        hold.end('CONVERTED', isSold: true);
      } else if (hold.isPastDueAt(now)) {
        order.status = 'EXPIRED';
      }
    }
  }

  int get _next => (_orders.lastOrNull?.number ?? _numbersTaken) + 1;

  DemoOrder? _withId(String id) =>
      _orders.where((order) => order.id == id).firstOrNull;

  static DemoAnswer _placed(DemoOrder order) =>
      DemoAnswer.json(order.toJson(clock.now()), status: HttpStatus.created);
}
