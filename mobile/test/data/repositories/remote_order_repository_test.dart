import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/remote_order_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/payment_api_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/payment_method.dart';
import 'package:soldout/domain/models/pix_charge.dart';
import 'package:soldout/domain/models/result.dart';

void main() {
  late http.Response answer;
  late http.Request asked;
  late RemoteOrderRepository orders;

  setUp(() {
    final signed = ApiHttpClient(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      inner: MockClient((request) async {
        asked = request;
        return answer;
      }),
    );
    orders = RemoteOrderRepository(
      booking: BookingApiService(
        http: ApiHttpClient(
          siteUrl: Uri.parse('https://esgotado.invalid'),
          inner: MockClient((request) => fail('Not signed: ${request.url}')),
        ),
        signed: signed,
      ),
      payments: PaymentApiService(signed: signed),
    );
  });

  void say(int status, Object body) {
    answer = http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  }

  void refuse(int status) => say(status, {
    'type': 'urn:soldout:problem:some',
    'title': 'Não',
    'detail': 'Não deu.',
  });

  Map<String, Object?> order({
    String id = 'o1',
    String holdId = 'h1',
    String status = 'PENDING_PAYMENT',
    String method = 'PIX',
    Object? email = 'ana@example.com',
  }) => {
    'orderId': id,
    'holdId': holdId,
    'eventId': 'e1',
    'eventTitle': 'Noite do Rock',
    'startsAt': '2027-01-17T00:00:00Z',
    'status': status,
    'paymentMethod': method,
    'totalAmount': 267.3,
    'couponCode': 'ROCK10',
    'ticketEmail': email,
    'expiresAt': '2027-01-10T13:34:00Z',
    'createdAt': '2027-01-10T13:25:30Z',
    'confirmedAt': null,
    'items': [
      {
        'seatId': 'c7',
        'sectorName': 'Cadeira Inferior',
        'row': 'C',
        'number': 7,
        'ticketType': 'FULL',
        'unitPrice': 162.0,
        'serviceFee': 16.2,
        'total': 178.2,
      },
      {
        'seatId': 'c8',
        'sectorName': 'Cadeira Inferior',
        'row': 'C',
        'number': 8,
        'ticketType': 'HALF',
        'unitPrice': 81.0,
        'serviceFee': 8.1,
        'total': 89.1,
      },
    ],
  };

  T valueOf<T>(Result<T> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => fail('Got $failure'),
  };

  Failure failureOf(Result<Object?> result) => switch (result) {
    Failed(:final failure) => failure,
    Ok(:final value) => fail('Got $value'),
  };

  const draft = OrderDraft(
    holdId: 'h1',
    types: {'c7': .full, 'c8': .half},
    method: .pix,
    coupon: 'ROCK10',
  );

  group('placing an order', () {
    test('sends what was chosen, and reads what came of it', () async {
      say(201, order());

      final placed = valueOf(await orders.place(draft));

      expect(asked.method, 'POST');
      expect(asked.url.path, '/api/booking/orders');
      expect(jsonDecode(asked.body), {
        'holdId': 'h1',
        'tickets': [
          {'seatId': 'c7', 'type': 'FULL'},
          {'seatId': 'c8', 'type': 'HALF'},
        ],
        'paymentMethod': 'PIX',
        'couponCode': 'ROCK10',
      });
      expect(
        placed,
        Order(
          id: 'o1',
          holdId: 'h1',
          eventId: 'e1',
          eventTitle: 'Noite do Rock',
          startsAt: DateTime.utc(2027, 1, 17),
          status: .awaitingPayment,
          method: .pix,
          total: const Money(26730),
          createdAt: DateTime.utc(2027, 1, 10, 13, 25, 30),
          expiresAt: DateTime.utc(2027, 1, 10, 13, 34),
          seats: const [
            OrderedSeat(
              seat: NamedSeat(
                id: 'c7',
                sector: 'Cadeira Inferior',
                row: 'C',
                number: 7,
                price: Money(17820),
              ),
              type: .full,
            ),
            OrderedSeat(
              seat: NamedSeat(
                id: 'c8',
                sector: 'Cadeira Inferior',
                row: 'C',
                number: 8,
                price: Money(8910),
              ),
              type: .half,
            ),
          ],
          ticketEmail: 'ana@example.com',
        ),
      );
      expect(orders.seen('o1'), placed);
    });

    test('by card, and with no coupon to tell', () async {
      say(201, order(method: 'CARD', email: null));

      final placed = valueOf(
        await orders.place(
          const OrderDraft(holdId: 'h1', types: {'c7': .full}, method: .card),
        ),
      );

      expect(jsonDecode(asked.body), {
        'holdId': 'h1',
        'tickets': [
          {'seatId': 'c7', 'type': 'FULL'},
        ],
        'paymentMethod': 'CARD',
      });
      expect(placed.method, PaymentMethod.card);
      expect(placed.ticketEmail, isNull);
    });

    test('may be refused, in words', () async {
      refuse(409);

      final failure = failureOf(await orders.place(draft));

      expect((failure as ServerFailure).detail, 'Não deu.');
      expect(orders.seen('o1'), isNull);
    });
  });

  for (final (code, status) in [
    ('PENDING_PAYMENT', OrderStatus.awaitingPayment),
    ('CONFIRMED', OrderStatus.confirmed),
    ('CANCELLED', OrderStatus.refused),
    ('EXPIRED', OrderStatus.expired),
    ('REFUND_PENDING', OrderStatus.refunding),
    ('REFUNDED', OrderStatus.refunded),
    ('SOMETHING_NEW', OrderStatus.unknown),
  ]) {
    test('an order may be $code', () async {
      say(200, order(status: code));

      final found = valueOf(await orders.find('o1'));

      expect(found.status, status);
      expect(asked.url.path, '/api/booking/orders/o1');
    });
  }

  test('only an order that moves by itself is worth looking at again', () {
    expect(OrderStatus.values.where((status) => status.isMoving), [
      OrderStatus.awaitingPayment,
      OrderStatus.refunding,
    ]);
  });

  test('knows all that the person bought, until told to forget', () async {
    say(200, [order(id: 'o2'), order(status: 'CONFIRMED')]);

    final mine = valueOf(await orders.mine());

    expect(mine.map((order) => order.id), ['o2', 'o1']);
    expect(orders.seen('o1'), mine.last);

    orders.forget();
    expect(orders.seen('o1'), isNull);
  });

  test('says when the list does not come', () async {
    refuse(503);

    expect(failureOf(await orders.mine()), isA<ServerFailure>());
    expect(failureOf(await orders.ofHold('h1')), isA<ServerFailure>());
  });

  test('finds what a hold became, if it did', () async {
    say(200, [order(id: 'o2', holdId: 'h2'), order()]);

    expect(valueOf(await orders.ofHold('h1'))?.id, 'o1');
    expect(valueOf(await orders.ofHold('h3')), isNull);
  });

  test('keeps the choices of each hold, until told to forget', () {
    const draft = OrderDraft(
      holdId: 'h1',
      types: {'s1': .half},
      method: .card,
      coupon: 'ROCK10',
    );
    expect(orders.draftOf('h1'), isNull);

    orders.keepDraft(draft);
    expect(orders.draftOf('h1'), draft);
    expect(orders.draftOf('h2'), isNull);

    orders.forget();
    expect(orders.draftOf('h1'), isNull);
  });

  group('the Pix', () {
    Map<String, Object?> payment({String? charge, String? pix}) => {
      'paymentId': 'p1',
      'orderId': 'o1',
      'status': 'AWAITING_PAYMENT',
      'chargeId': charge,
      'pixCopyPaste': pix,
    };

    test('is a code, and the charge that it pays', () async {
      say(200, payment(charge: 'c1', pix: '000201'));

      expect(
        valueOf(await orders.pixOf('o1')),
        const PixCharge(id: 'c1', code: '000201'),
      );
      expect(asked.url.path, '/api/payments/orders/o1');
    });

    test('takes a moment to be made', () async {
      say(200, payment());
      expect(valueOf(await orders.pixOf('o1')), isNull);

      // The payment service has not even heard of the order.
      refuse(404);
      expect(valueOf(await orders.pixOf('o1')), isNull);
    });

    test('may not come at all', () async {
      refuse(503);

      expect(failureOf(await orders.pixOf('o1')), isA<ServerFailure>());
    });
  });
}
