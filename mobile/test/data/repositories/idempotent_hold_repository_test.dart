import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/idempotent_hold_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/coupon.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/priced_hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket_price.dart';
import 'package:soldout/domain/models/ticket_type.dart';

import '../../fakes/some_spots.dart';

void main() {
  final now = DateTime.utc(2027, 1, 10, 13, 24);
  final inTenMinutes = now.add(const Duration(minutes: 10));

  /// What the server answers to each request, in the order that they come.
  late List<Future<http.Response> Function()> answers;
  late List<http.Request> asked;
  late IdempotentHoldRepository holds;

  setUp(() {
    answers = [];
    asked = [];
    ApiHttpClient client(
      Future<http.Response> Function(http.Request) handler,
    ) => ApiHttpClient(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      inner: MockClient(handler),
    );
    holds = IdempotentHoldRepository(
      clock: ServerClock(),
      booking: BookingApiService(
        http: client((request) => fail('Not signed: ${request.url}')),
        signed: client((request) {
          asked.add(request);
          return answers.removeAt(0)();
        }),
      ),
    );
  });

  Future<http.Response> say(int status, [Object? body]) async =>
      http.Response.bytes(
        body == null ? const [] : utf8.encode(jsonEncode(body)),
        status,
      );

  Future<http.Response> getLost() => throw http.ClientException('Lost');

  Future<http.Response> refuse(int status, String type) => say(status, {
    'type': 'urn:soldout:problem:$type',
    'title': 'Não',
    'detail': 'Não deu: $type.',
  });

  Map<String, Object?> option(String type, List<double> amounts) => {
    'type': type,
    'unitPrice': amounts[0],
    'serviceFee': amounts[1],
    'total': amounts[2],
  };

  Future<http.Response> give({
    String id = 'h1',
    String status = 'ACTIVE',
    int http = 201,
    List<Object?> options = const [],
    Object? coupon,
  }) => say(http, {
    'holdId': id,
    'eventId': 'e1',
    'status': status,
    'expiresAt': inTenMinutes.toIso8601String(),
    'seats': [
      if (status == 'ACTIVE')
        {
          'seatId': 'c7',
          'sectorName': 'Cadeira Inferior',
          'row': 'C',
          'number': 7,
          'price': 180.0,
          'options': options,
        },
    ],
    'total': 180.0,
    'coupon': coupon,
  });

  const c7 = NamedSeat(
    id: 'c7',
    sector: 'Cadeira Inferior',
    row: 'C',
    number: 7,
    price: Money(18000),
  );

  test('the pass of the line goes along, where there is one', () async {
    answers
      ..add(give)
      ..add(give);

    await holds.hold('e1', ['c7'], pass: somePass(code: 'abc'));
    await holds.hold('e2', ['c7']);

    expect(asked.first.headers['X-Queue-Pass'], 'abc');
    expect(asked.last.headers, isNot(contains('X-Queue-Pass')));
  });

  Hold open({String id = 'h1'}) => Hold(
    id: id,
    eventId: 'e1',
    status: .open,
    expiresAt: inTenMinutes,
    seats: const [c7],
  );

  /// Everything happens at the same minute, or at another one.
  Future<T> at<T>(DateTime time, Future<T> Function() body) =>
      withClock(Clock.fixed(time), body);

  Future<Result<Hold>> hold(List<String> seatIds) =>
      at(now, () => holds.hold('e1', seatIds));

  Hold holdOf(Result<Hold> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => fail('Got $failure'),
  };

  Failure failureOf(Result<Object?> result) => switch (result) {
    Failed(:final failure) => failure,
    Ok(:final value) => fail('Got $value'),
  };

  List<String?> keys() => [
    for (final request in asked)
      if (request.method == 'POST') request.headers['idempotency-key'],
  ];

  group('holding', () {
    test('keeps the hold where the others can see it', () async {
      answers = [give];
      var news = 0;
      holds.open.addListener(() => news++);

      expect(holdOf(await hold(['c7'])), open());

      expect(asked.single.method, 'POST');
      expect(asked.single.url.path, '/api/booking/holds');
      expect(jsonDecode(asked.single.body), {
        'eventId': 'e1',
        'seatIds': ['c7'],
      });
      expect(keys().single, hasLength(36));
      expect(holds.open.value, {'e1': open()});
      expect(news, 1);
    });

    test('goes again with the same key when the answer got lost', () async {
      answers = [getLost, give];

      expect(failureOf(await hold(['c7', 'c8'])), isA<NoAnswerFailure>());
      // Until then they may already be of the person.
      expect(holds.awaitedIn('e1'), {'c7', 'c8'});
      expect(holds.awaitedIn('e2'), isEmpty);

      // The order of the seats makes no other choice.
      expect(holdOf(await hold(['c8', 'c7'])), open());
      expect(keys()[1], keys()[0]);
      expect(holds.awaitedIn('e1'), isEmpty);
    });

    test('other seats are another request', () async {
      answers = [getLost, give];

      await hold(['c7']);
      await hold(['c7', 'c8']);

      expect(keys()[1], isNot(keys()[0]));
    });

    test('after a no, the same seats are a new request too', () async {
      answers = [() => refuse(409, 'seat-unavailable'), give];

      final failure = failureOf(await hold(['c7']));
      expect(failure, isA<ServerFailure>());
      expect((failure as ServerFailure).isA('seat-unavailable'), isTrue);
      expect(holds.awaitedIn('e1'), isEmpty);
      expect(holds.open.value, isEmpty);

      await hold(['c7']);
      expect(keys()[1], isNot(keys()[0]));
    });

    for (final (status, type) in [
      (401, 'unauthenticated'),
      (429, 'too-many-requests'),
      (500, 'internal'),
      (503, 'busy'),
    ]) {
      test('a $status does not say how the one before ended', () async {
        answers = [getLost, () => refuse(status, type), give];

        await hold(['c7']);
        await hold(['c7']);
        expect(holds.awaitedIn('e1'), {'c7'});

        await hold(['c7']);
        expect(keys().toSet(), hasLength(1));
      });

      test('a $status alone leaves no doubt', () async {
        answers = [() => refuse(status, type)];

        await hold(['c7']);

        expect(holds.awaitedIn('e1'), isEmpty);
      });
    }

    test('a no settles the one that got lost', () async {
      answers = [getLost, () => refuse(409, 'seat-unavailable')];

      await hold(['c7']);
      await hold(['c7']);

      expect(holds.awaitedIn('e1'), isEmpty);
    });

    test('a yes that got lost may be over by now', () async {
      answers = [getLost, () => give(status: 'EXPIRED'), () => give(id: 'h2')];

      await hold(['c7']);
      final again = holdOf(await hold(['c7']));

      expect(again, open(id: 'h2'));
      expect(keys()[1], keys()[0]);
      expect(keys()[2], isNot(keys()[0]));
      expect(holds.open.value, {'e1': open(id: 'h2')});
    });

    test('a server that ends every hold does not keep it going', () async {
      answers = [() => give(status: 'PAUSED')];

      final hold1 = holdOf(await hold(['c7']));

      expect(hold1.status, HoldStatus.unknown);
      expect(asked, hasLength(1));
      expect(holds.open.value, isEmpty);
    });

    test('while it is on its way, nobody knows', () async {
      final answer = Completer<http.Response>();
      answers = [() => answer.future];

      final holding = hold(['c7']);
      expect(holds.awaitedIn('e1'), {'c7'});

      answer.complete(give());
      await holding;
      expect(holds.awaitedIn('e1'), isEmpty);
    });

    test('an answer only settles its own request', () async {
      final first = Completer<http.Response>();
      final second = Completer<http.Response>();
      answers = [() => first.future, () => second.future];
      final holding = hold(['c7']);
      final alsoHolding = hold(['d1']);

      first.complete(refuse(409, 'seat-unavailable'));
      await holding;
      expect(holds.awaitedIn('e1'), {'d1'});

      second.complete(give());
      await alsoHolding;
      expect(holds.awaitedIn('e1'), isEmpty);
    });
  });

  group('a hold made somewhere else', () {
    test('is found by its id, and kept', () async {
      answers = [() => give(id: 'h9', http: 200)];

      expect(holdOf(await at(now, () => holds.find('h9'))), open(id: 'h9'));

      expect(asked.single.method, 'GET');
      expect(asked.single.url.path, '/api/booking/holds/h9');
      expect(holds.open.value, {'e1': open(id: 'h9')});
    });

    test('that has ended is not kept', () async {
      answers = [() => give(id: 'h9', status: 'RELEASED', http: 200)];

      final found = holdOf(await at(now, () => holds.find('h9')));

      expect(found.status, HoldStatus.released);
      expect(found.seats, isEmpty);
      expect(holds.open.value, isEmpty);
    });

    test('may not be found', () async {
      answers = [getLost];

      expect(
        failureOf(await at(now, () => holds.find('h9'))),
        isA<OfflineFailure>(),
      );
    });
  });

  group('the prices', () {
    Future<Result<PricedHold>> price({String? coupon, DateTime? at_}) =>
        at(at_ ?? now, () => holds.price('h1', coupon: coupon));

    PricedHold pricesOf(Result<PricedHold> result) => switch (result) {
      Ok(:final value) => value,
      Failed(:final failure) => fail('Got $failure'),
    };

    test('are of each seat, by the type of the ticket', () async {
      answers = [
        () => give(
          http: 200,
          options: [
            option('FULL', [180, 18, 198]),
            option('HALF', [90, 9, 99]),
            option('SENIOR', [60, 6, 66]),
          ],
        ),
      ];

      final priced = pricesOf(await price());

      expect(priced.hold, open());
      expect(priced.coupon, isNull);
      expect(priced.prices, {
        'c7': {
          TicketType.full: const TicketPrice(
            price: Money(18000),
            fee: Money(1800),
            total: Money(19800),
          ),
          TicketType.half: const TicketPrice(
            price: Money(9000),
            fee: Money(900),
            total: Money(9900),
          ),
        },
      });
      expect(asked.single.url.path, '/api/booking/holds/h1');
      expect(asked.single.url.queryParameters, isEmpty);
      expect(holds.open.value, {'e1': open()});
    });

    test('come with the coupon that was asked for', () async {
      answers = [
        () => give(http: 200, coupon: {'code': 'ROCK10', 'percentOff': 10}),
      ];

      final priced = pricesOf(await price(coupon: ' rock10'));

      expect(priced.coupon, const Coupon(code: 'ROCK10', percentOff: 10));
      expect(asked.single.url.queryParameters, {'coupon': ' rock10'});
    });

    test('of a coupon that is worth nothing are a no', () async {
      answers = [() => refuse(422, 'business-rule')];

      final failure = failureOf(await price(coupon: 'NAO'));

      expect((failure as ServerFailure).detail, 'Não deu: business-rule.');
    });

    test('of a hold that is over are none, and it is forgotten', () async {
      answers = [give, () => give(status: 'EXPIRED', http: 200)];
      await hold(['c7']);

      final priced = pricesOf(await price());

      expect(priced.hold.status, HoldStatus.expired);
      expect(priced.prices, isEmpty);
      expect(holds.open.value, isEmpty);
    });

    test(
      'say it is over when the time is up, even before the server',
      () async {
        answers = [() => give(http: 200)];

        final priced = pricesOf(await price(at_: inTenMinutes));

        expect(priced.hold.status, HoldStatus.expired);
        expect(holds.open.value, isEmpty);
      },
    );
  });

  group('looking at it again', () {
    setUp(() async {
      answers = [give];
      await hold(['c7']);
    });

    Future<Hold> refresh({DateTime? at_}) =>
        at(at_ ?? now, () => holds.refresh(open()));

    test('it is still there', () async {
      answers = [() => give(http: 200)];

      expect(await refresh(), open());
      expect(holds.open.value, {'e1': open()});
    });

    for (final (code, status) in [
      ('CONVERTED', HoldStatus.paid),
      ('RELEASED', HoldStatus.released),
      ('EXPIRED', HoldStatus.expired),
      ('SOMETHING_NEW', HoldStatus.unknown),
    ]) {
      test('$code ends it', () async {
        answers = [() => give(status: code, http: 200)];

        expect((await refresh()).status, status);
        expect(holds.open.value, isEmpty);
      });
    }

    test('the clock ends it before the server does', () async {
      answers = [() => give(http: 200)];

      final ended = await refresh(at_: inTenMinutes);

      expect(ended.status, HoldStatus.expired);
      expect(ended.seats, isEmpty);
      expect(holds.open.value, isEmpty);
    });

    test('without internet it goes on, until its time is up', () async {
      answers = [getLost, getLost];

      expect(await refresh(), open());
      expect(holds.open.value, {'e1': open()});

      expect((await refresh(at_: inTenMinutes)).status, HoldStatus.expired);
      expect(holds.open.value, isEmpty);
    });

    for (final (status, type) in [(403, 'forbidden'), (404, 'not-found')]) {
      test('$status: it is not of who is in now', () async {
        answers = [() => refuse(status, type)];

        final ended = await refresh();

        expect(ended.status, HoldStatus.unknown);
        expect(ended.seats, isEmpty);
        expect(holds.open.value, isEmpty);
      });
    }
  });

  group('letting the seats go', () {
    setUp(() async {
      answers = [give];
      await hold(['c7']);
    });

    Future<Result<HoldStatus>> release() =>
        at(now, () => holds.release(open()));

    HoldStatus? endOf(Result<HoldStatus> answer) => switch (answer) {
      Ok(:final value) => value,
      Failed() => null,
    };

    test('ends the hold', () async {
      answers = [() => say(204)];

      expect(endOf(await release()), HoldStatus.released);

      expect(asked.last.method, 'DELETE');
      expect(asked.last.url.path, '/api/booking/holds/h1');
      expect(holds.open.value, isEmpty);
    });

    for (final (code, status) in [
      ('RELEASED', HoldStatus.released),
      ('EXPIRED', HoldStatus.expired),
      ('CONVERTED', HoldStatus.paid),
    ]) {
      test('comes late for one that is $code, and says so', () async {
        answers = [
          () => refuse(409, 'conflict'),
          () => give(status: code, http: 200),
        ];

        expect(endOf(await release()), status);
        expect(holds.open.value, isEmpty);
      });
    }

    test('is not possible after the order', () async {
      answers = [() => refuse(409, 'conflict'), () => give(http: 200)];

      final failure = failureOf(await release());

      expect((failure as ServerFailure).detail, 'Não deu: conflict.');
      expect(holds.open.value, {'e1': open()});
    });

    test('with no answer, the hold is still there', () async {
      answers = [getLost];

      expect(failureOf(await release()), isA<NoAnswerFailure>());
      expect(holds.open.value, {'e1': open()});
    });

    test('of an old one does not touch the one of now', () async {
      answers = [() => say(204)];

      await at(now, () => holds.release(open(id: 'h0')));

      expect(holds.open.value, {'e1': open()});
    });
  });

  test('forgets what is of the person', () async {
    answers = [give, getLost];
    await hold(['c7']);
    await at(now, () => holds.hold('e2', ['a1']));

    holds.forget();

    expect(holds.open.value, isEmpty);
    expect(holds.awaitedIn('e2'), isEmpty);
  });
}
