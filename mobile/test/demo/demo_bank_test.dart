import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_bank.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_order.dart';
import 'package:soldout/demo/demo_seats.dart';

void main() {
  final start = DateTime.utc(2027, 1, 10, 13, 22);
  const end = Duration(minutes: 10);

  late DemoOrder order;
  late int savings;
  late DemoBank bank;

  T at<T>(Duration after, T Function() body) =>
      withClock(Clock.fixed(start.add(after)), body);

  DemoChargeStatus? statusAt(Duration after) =>
      at(after, () => bank.find(order.chargeId))?.status;

  setUp(() {
    final event = demoEvents[1];
    final seats = DemoSeats(event).withIds({
      for (final number in [1, 2])
        event.seatId(sector: 0, row: 3, number: number),
    });
    order = DemoOrder(
      number: 2,
      holdId: 'hold-1',
      event: event,
      tickets: {seats.first: 'FULL', seats.last: 'HALF'},
      method: 'PIX',
      createdAt: start,
      expiresAt: start.add(end),
      ticketEmail: null,
    );
    savings = 0;
    bank = DemoBank(
      orderOf: (id) => id == order.chargeId ? order : null,
      onPaid: () => savings++,
    );
  });

  test('shows how much it is, and until when', () {
    final charge = at(.zero, () => bank.find(order.chargeId));

    expect(charge?.amount, order.total);
    expect(charge?.expiresAt, order.expiresAt);
    expect(charge?.status, DemoChargeStatus.open);
    expect(bank.find('another'), isNull);
  });

  test('a Pix is paid only once', () {
    at(.zero, () => bank.pay(order.chargeId));
    at(const Duration(minutes: 1), () => bank.pay(order.chargeId));

    expect(order.sentAt, start);
    expect(savings, 1);
    // By then the store has heard of it, and the time does not matter.
    expect(statusAt(end), DemoChargeStatus.paid);
  });

  test('and only while there is time', () {
    expect(statusAt(end), DemoChargeStatus.over);

    at(end, () => bank.pay(order.chargeId));

    expect(order.sentAt, isNull);
    expect(savings, 0);
  });

  test('nobody is charged for what somebody else bought', () async {
    final server = DemoHttpClient();
    final event = demoEvents[1];
    Future<Map<String, Object?>> ask(
      DemoLogin who,
      String path, {
      Object? body,
      Duration after = Duration.zero,
    }) async {
      final request = http.Request(
        body == null ? 'GET' : 'POST',
        Uri.https('esgotado.invalid', '/api/$path'),
      );
      request.headers.addAll({
        'Authorization':
            'Bearer ${who.toJson(isRenewal: false)['access_token']}',
        'Idempotency-Key': who.name,
      });
      if (body != null) request.body = jsonEncode(body);
      final answer = await at(after, () => server.send(request));
      return jsonDecode(await answer.stream.bytesToString())
          as Map<String, Object?>;
    }

    final charges = <Object?>[];
    for (final who in DemoLogin.values) {
      // The row that is the farthest from the stage is the last one to go.
      final seat = event.seatId(sector: 0, row: 6, number: who.index + 1);
      final held = await ask(
        who,
        'booking/holds',
        body: {
          'eventId': event.id,
          'seatIds': [seat],
        },
      );
      final placed = await ask(
        who,
        'booking/orders',
        body: {
          'holdId': held['holdId'],
          'tickets': [
            {'seatId': seat, 'type': 'FULL'},
          ],
          'paymentMethod': 'PIX',
        },
      );
      final payment = await ask(
        who,
        'payments/orders/${placed['orderId']}',
        after: const Duration(seconds: 1),
      );
      charges.add(payment['chargeId']);
    }

    expect({...charges}, hasLength(DemoLogin.values.length));
    expect(charges, everyElement(isA<String>()));
  });
}
