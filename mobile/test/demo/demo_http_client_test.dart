import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/services/http/deadline_client.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';

import '../fakes/fake_time.dart';

void main() {
  final showcase = Uri.https('esgotado.invalid', '/api/catalog/events', {
    'size': '50',
  });
  Uri detailsOf(Object? id) =>
      Uri.https('esgotado.invalid', '/api/catalog/events/$id');
  Uri seatsOf(Object? id) =>
      Uri.https('esgotado.invalid', '/api/booking/events/$id/seats');
  Uri streamOf(Object? id) =>
      Uri.https('esgotado.invalid', '/api/booking/events/$id/seats/stream');

  late FakeTime time;
  late DemoHttpClient server;

  setUp(() {
    time = FakeTime();
    server = DemoHttpClient();
  });

  /// From now on somebody looks at the map, and hears what changes.
  StreamSubscription<String> look(Object? id, {List<String>? heard}) =>
      time.run(
        () => server
            .send(http.Request('GET', streamOf(id)))
            .asStream()
            .asyncExpand((answer) => answer.stream)
            .transform(utf8.decoder)
            .listen((said) => heard?.add(said)),
      );

  Map<String, Object?> jsonOf(http.Response answer) {
    if (jsonDecode(utf8.decode(answer.bodyBytes))
        case final Map<String, Object?> json) {
      return json;
    }
    return fail(answer.body);
  }

  Future<List<Map<String, Object?>>> eventsOn(DateTime day) async {
    final answer = await withClock(
      Clock.fixed(day),
      () => DemoHttpClient().get(showcase),
    );
    return (jsonOf(answer)['events'] as List?)?.cast() ?? fail(answer.body);
  }

  test('has something ahead on any day of the year', () async {
    final weekend = {DateTime.friday, DateTime.saturday, DateTime.sunday};
    for (var day = 0; day < 366; day++) {
      final today = DateTime(2027, 12, 1 + day, 23, 59);
      final events = await eventsOn(today);

      expect(events, hasLength(14));
      for (final event in events) {
        final startsAt = DateTime.parse('${event['startsAt']}').toLocal();
        expect(startsAt.isAfter(today), isTrue);
        if (event['title'] == 'Noite do Rock') {
          expect(weekend, contains(startsAt.weekday));
          expect(startsAt.hour, 21);
          expect(startsAt.difference(today).inDays, lessThan(7));
        }
      }
    }
  });

  test('gives every event an id of its own', () async {
    final events = await eventsOn(DateTime(2027));

    expect({for (final event in events) event['id']}, hasLength(14));
  });

  test('says the same of an event wherever it is', () async {
    final server = DemoHttpClient();
    for (final event in await eventsOn(DateTime(2027))) {
      final details = jsonOf(await server.get(detailsOf(event['id'])));
      final map = jsonOf(await server.get(seatsOf(event['id'])));

      expect(details['title'], event['title']);
      expect(map['title'], event['title']);
      final prices = <num>[];
      for (final (index, sector) in (details['sectors']! as List).indexed) {
        final {
          'id': String id,
          'name': String name,
          'rowCount': int rows,
          'seatsPerRow': int seatsPerRow,
          'price': num price,
        } = sector as Map;
        final {
          'sectorId': String sectorId,
          'name': String sameName,
          'price': num samePrice,
          'seats': List<Object?> seats,
        } = (map['sectors']! as List)[index] as Map;

        prices.add(price);
        expect((sectorId, sameName, samePrice), (id, name, price));
        expect(seats, hasLength(rows * seatsPerRow));
      }
      expect(event['priceFrom'], (prices..sort()).first);
    }
  });

  test('gives every seat of an event an id of its own', () async {
    final events = await eventsOn(DateTime(2027));
    final answer = await DemoHttpClient().get(seatsOf(events.first['id']));

    final ids = RegExp('"seatId":"([^"]+)"').allMatches(answer.body);

    expect({for (final id in ids) id[1]}, hasLength(ids.length));
  });

  group('the seats', () {
    /// How many of each kind the server says that there are.
    Future<Map<String, int>> count(Uri seats) async {
      final answer = await server.get(seats);
      final statuses = RegExp('"status":"([A-Z]+)"').allMatches(answer.body);
      final byStatus = <String, int>{};
      for (final status in statuses) {
        byStatus.update('${status[1]}', (it) => it + 1, ifAbsent: () => 1);
      }
      return byStatus;
    }

    Future<Object?> idOf(String title) async {
      final events = await eventsOn(DateTime(2027));
      return events.firstWhere((event) => event['title'] == title)['id'];
    }

    test('start always the same', () async {
      final rock = seatsOf(await idOf('Noite do Rock'));
      final first = await server.get(rock);
      server = DemoHttpClient();
      final again = await server.get(rock);

      expect(jsonOf(first)['sectors'], jsonOf(again)['sectors']);
      expect((await count(rock)).keys, {'AVAILABLE', 'HELD', 'SOLD'});
    });

    test('change while somebody looks, and only then', () async {
      final id = await idOf('Noite do Rock');
      final before = await count(seatsOf(id));
      final heard = <String>[];

      await time.pass(const Duration(minutes: 1));
      expect(await count(seatsOf(id)), before);

      final looking = look(id, heard: heard);
      await time.pass(const Duration(minutes: 1));
      expect(heard, hasLength(greaterThan(10)));
      expect(heard, everyElement(startsWith('event:seats-changed\ndata: {')));
      final after = await count(seatsOf(id));
      expect(after, isNot(before));

      await looking.cancel();
      await time.pass(const Duration(minutes: 1));
      expect(await count(seatsOf(id)), after);
    });

    test('last for as long as anyone could look', () async {
      final sarau = await idOf('Sarau de Domingo');
      final looking = look(sarau);
      await time.pass(const Duration(minutes: 20));
      await looking.cancel();

      expect((await count(seatsOf(sarau)))['AVAILABLE'], greaterThan(0));
    });

    test('that are all sold stay so', () async {
      final id = await idOf('Contos da Meia-Noite');
      final heard = <String>[];
      final looking = look(id, heard: heard);
      await time.pass(const Duration(seconds: 20));
      await looking.cancel();

      expect((await count(seatsOf(id))).keys, {'SOLD'});
      expect({...heard}, {':keep-alive\n\n'});
    });

    group('with a crowd', () {
      late ValueNotifier<bool> crowd;

      setUp(() {
        crowd = ValueNotifier(true);
        server = DemoHttpClient(crowd: crowd);
      });

      for (final event in demoEvents.where((event) => !event.isSoldOut)) {
        test('${event.title} sells out in a minute or so', () async {
          final heard = <String>[];
          final looking = look(event.id, heard: heard);
          await time.pass(const Duration(seconds: 20));
          final halfway = (await count(seatsOf(event.id)))['AVAILABLE'];
          expect(halfway, greaterThan(0));

          await time.pass(const Duration(seconds: 70));
          expect((await count(seatsOf(event.id))).keys, {'SOLD'});

          // And then nobody is in a hurry anymore.
          heard.clear();
          await time.pass(const Duration(seconds: 10));
          expect(heard, [':keep-alive\n\n', ':keep-alive\n\n']);
          await looking.cancel();
        });
      }

      test('there is peace again once it leaves', () async {
        final id = await idOf('Noite do Rock');
        final looking = look(id);
        await time.pass(const Duration(seconds: 10));
        crowd.value = false;
        final before = (await count(seatsOf(id)))['AVAILABLE']!;
        await time.pass(const Duration(seconds: 30));
        await looking.cancel();

        final after = (await count(seatsOf(id)))['AVAILABLE']!;
        expect(after, closeTo(before, 20));
      });

      test('a full house stays so after it', () async {
        final id = await idOf('Sarau de Domingo');
        final looking = look(id);
        await time.pass(const Duration(seconds: 90));
        crowd.value = false;
        await time.pass(const Duration(seconds: 30));
        await looking.cancel();

        expect((await count(seatsOf(id))).keys, {'SOLD'});
      });
    });
  });

  group('the seats that the person holds', () {
    late String event;

    setUp(() async {
      // Whoever wants one of the others has to stand in line for it.
      final [_, sarau, ...] = await eventsOn(DateTime(2027));
      event = '${sarau['id']}';
    });

    /// The answer to a request that leaves now, on the clock of the test.
    Future<http.Response> send(
      String method,
      String path, {
      Object? body,
      String? key,
    }) async {
      final request = http.Request(
        method,
        Uri.https('esgotado.invalid', '/api/$path'),
      )..headers['Authorization'] = 'Bearer of-the-demo';
      if (body != null) request.body = jsonEncode(body);
      if (key != null) request.headers['Idempotency-Key'] = key;
      final answer = time.run(
        () => Outcome(server.send(request).then(http.Response.fromStream)),
      );
      await time.pass(const Duration(seconds: 1));
      return answer.value ?? fail('No answer to $path');
    }

    Future<Map<String, Object?>> ask(
      String method,
      String path, {
      Object? body,
      String? key,
    }) async =>
        jsonOf(await send(method, 'booking/$path', body: body, key: key));

    Future<List<String>> freeSeatsIn(String event) async {
      final map = jsonOf(await server.get(seatsOf(event)));
      return [
        for (final sector
            in (map['sectors']! as List).cast<Map<String, Object?>>())
          for (final seat
              in (sector['seats']! as List).cast<Map<String, Object?>>())
            if (seat['status'] == 'AVAILABLE') '${seat['seatId']}',
      ];
    }

    Future<Map<String, Object?>> hold(String event, List<String> seats) => ask(
      'POST',
      'holds',
      body: {'eventId': event, 'seatIds': seats},
      key: seats.join(),
    );

    test('are told at once to whoever is looking', () async {
      final heard = <String>[];
      look(event, heard: heard);
      final [seat, ...] = await freeSeatsIn(event);

      await hold(event, [seat]);

      expect(time.elapsed, const Duration(seconds: 1));
      expect(heard.single, contains('{"seatId":"$seat","status":"HELD"}'));
    });

    test('go back when nobody pays for them in time', () async {
      final looking = look(event);
      final seats = (await freeSeatsIn(event)).take(2).toList();
      final {'holdId': id, 'status': status} = await hold(event, seats);
      expect(status, 'ACTIVE');

      await time.pass(const Duration(minutes: 9, seconds: 50));
      expect((await ask('GET', 'holds/$id'))['status'], 'ACTIVE');

      await time.pass(const Duration(seconds: 10));
      expect((await ask('GET', 'holds/$id'))['status'], 'EXPIRED');
      await looking.cancel();
    });

    test('are safe from a crowd', () async {
      server = DemoHttpClient(crowd: ValueNotifier(true));
      final {'holdId': id} = await hold(event, [
        (await freeSeatsIn(event)).first,
      ]);

      final looking = look(event);
      await time.pass(const Duration(seconds: 90));
      await looking.cancel();

      expect(await freeSeatsIn(event), isEmpty);
      expect((await ask('GET', 'holds/$id'))['status'], 'ACTIVE');
    });

    test('are one hold in each event', () async {
      final events = await eventsOn(DateTime(2027));
      final other = '${events[2]['id']}';

      final first = await hold(event, [(await freeSeatsIn(event)).first]);
      final second = await hold(other, [(await freeSeatsIn(other)).first]);
      final third = await hold(other, [(await freeSeatsIn(other)).last]);

      expect(first['status'], 'ACTIVE');
      expect(second['status'], 'ACTIVE');
      expect(third['type'], 'urn:soldout:problem:active-hold');
      expect(third['holdId'], second['holdId']);
    });

    group('and pays for', () {
      late String seat;
      late String holdId;

      setUp(() async {
        [seat, ...] = await freeSeatsIn(event);
        holdId = '${(await hold(event, [seat]))['holdId']}';
      });

      Future<Map<String, Object?>> place({
        String method = 'PIX',
        String type = 'FULL',
        String? coupon,
      }) => ask(
        'POST',
        'orders',
        body: {
          'holdId': holdId,
          'tickets': [
            {'seatId': seat, 'type': type},
          ],
          'paymentMethod': method,
          'couponCode': ?coupon,
        },
      );

      Future<Object?> statusOf(Object? orderId) async =>
          (await ask('GET', 'orders/$orderId'))['status'];

      Future<bool> isFree() async => (await freeSeatsIn(event)).contains(seat);

      Future<Map<String, Object?>> paymentOf(Object? orderId) async =>
          jsonOf(await send('GET', 'payments/orders/$orderId'));

      Future<void> payAtTheBank(Object? orderId) async {
        final {'chargeId': charge} = await paymentOf(orderId);
        time.run(() => server.bank.pay('$charge'));
      }

      test('are paid by Pix, which waits for the person', () async {
        final {'orderId': id} = await place();
        await time.pass(const Duration(minutes: 5));

        final payment = await paymentOf(id);
        expect(payment['status'], 'AWAITING_PAYMENT');
        expect(payment['pixCopyPaste'], contains('br.gov.bcb.pix'));
        expect(await statusOf(id), 'PENDING_PAYMENT');

        await payAtTheBank(id);
        expect(await statusOf(id), 'PENDING_PAYMENT');
        await time.pass(const Duration(seconds: 1));
        expect(await statusOf(id), 'CONFIRMED');
        expect((await ask('GET', 'holds/$holdId'))['status'], 'CONVERTED');
        expect(await isFree(), isFalse);
      });

      test('are paid by card at once, with nothing to copy', () async {
        final {'orderId': id} = await place(method: 'CARD');
        await time.pass(const Duration(seconds: 2));

        expect(await statusOf(id), 'CONFIRMED');
        final payment = await paymentOf(id);
        expect(payment['status'], 'APPROVED');
        expect(payment['pixCopyPaste'], isNull);
      });

      test('become tickets when the money comes', () async {
        Future<List<Map<String, Object?>>> tickets() async {
          final answer = await send('GET', 'booking/tickets');
          return (jsonDecode(utf8.decode(answer.bodyBytes)) as List).cast();
        }

        // The person had already bought two.
        final {'orderId': id} = await place();
        expect(await tickets(), hasLength(2));
        await payAtTheBank(id);
        await time.pass(const Duration(seconds: 1));

        final all = await tickets();
        expect(all, hasLength(3));
        expect({for (final ticket in all) ticket['ticketId']}, hasLength(3));
        expect({for (final ticket in all) ticket['code']}, hasLength(3));
        expect(all.last['eventId'], event);
        for (final {'code': code} in all) {
          // As long as the ones of the API, and it says what it is.
          expect(code, hasLength(221));
          expect(code, contains('demonstração'));
        }
      });

      test('go back when nobody pays in time', () async {
        final {'orderId': id} = await place();

        await time.pass(const Duration(minutes: 10));
        await payAtTheBank(id);
        await time.pass(const Duration(seconds: 1));

        expect(await statusOf(id), 'EXPIRED');
        expect((await ask('GET', 'holds/$holdId'))['status'], 'EXPIRED');
        expect(await isFree(), isTrue);
        final late = await place();
        expect(late['orderId'], id);
        expect(late['status'], 'EXPIRED');
      });

      test('cost half for some, and less with the coupon', () async {
        final whole = await ask('GET', 'holds/$holdId');
        final price = ((whole['seats']! as List).first as Map)['price'] as num;

        final placed = await place(type: 'HALF', coupon: ' rock10 ');

        expect(placed['couponCode'], 'ROCK10');
        expect(placed['totalAmount'], closeTo(price * 0.5 * 0.9 * 1.1, 0.02));
      });

      test('need a type each, and a coupon that is one', () async {
        expect((await place(type: 'SENIOR'))['status'], 400);
        expect((await place(method: 'CASH'))['status'], 400);
        final refusal = await place(coupon: 'nada');
        expect(refusal['detail'], 'O cupom NADA não vale para este evento.');
      });
    });
  });

  test('the person has bought something before, and it is sold', () async {
    final server = DemoHttpClient();
    final answer = await server.get(
      Uri.https('esgotado.invalid', '/api/booking/orders'),
      headers: {'Authorization': 'Bearer of-the-demo'},
    );

    final [bought] = (jsonDecode(utf8.decode(answer.bodyBytes)) as List)
        .cast<Map<String, Object?>>();
    expect(bought['status'], 'CONFIRMED');
    final map = await server.get(seatsOf(bought['eventId']));
    final items = (bought['items']! as List).cast<Map<String, Object?>>();
    expect(items, hasLength(2));
    for (final {'seatId': id} in items) {
      expect(map.body, contains(RegExp('"seatId":"$id"[^}]*"status":"SOLD"')));
    }
  });

  test('the best seats go first', () async {
    final server = DemoHttpClient();
    final time = FakeTime();
    final events = await eventsOn(DateTime(2027));
    final stadium = events.firstWhere(
      (event) => event['title'] == 'Clássico da Praia',
    )['id'];
    final map = jsonOf(await server.get(seatsOf(stadium)));
    final stand = (map['sectors']! as List).cast<Map<String, Object?>>().last;
    final seats = (stand['seats']! as List).cast<Map<String, Object?>>();
    expect(seats, hasLength(5000));
    expect(seats.last['row'], 'AX');

    final heard = <String>[];
    time.run(
      () => server
          .send(http.Request('GET', streamOf(stadium)))
          .asStream()
          .asyncExpand((answer) => answer.stream)
          .transform(utf8.decoder)
          .listen(heard.add),
    );
    await time.pass(const Duration(minutes: 5));

    final wanted = [
      for (final seat in seats)
        if (heard.any((news) => news.contains('${seat['seatId']}'))) seat,
    ];
    expect(wanted, isNotEmpty);
    for (final seat in wanted) {
      expect('${seat['row']}'.length, 1, reason: '$seat is far away');
      expect(seat['number'], inInclusiveRange(30, 70));
    }
  });

  test('tells the time, which the app sets its clock by', () async {
    final answer = await withClock(
      Clock.fixed(DateTime.utc(2027, 1, 16, 21)),
      () => DemoHttpClient().get(showcase),
    );

    expect(answer.headers['date'], 'Sat, 16 Jan 2027 21:00:00 GMT');
  });

  test('knows no other address', () async {
    final answer = await DemoHttpClient().get(
      Uri.https('esgotado.invalid', '/api/nada'),
    );

    expect(answer.statusCode, 404);
    expect(answer.headers['content-type'], 'application/problem+json');
    expect(answer.body, contains('urn:soldout:problem:not-found'));
  });

  test('knows no other event', () async {
    for (final address in [detailsOf('x'), seatsOf('x'), streamOf('x')]) {
      final answer = await DemoHttpClient().get(address);

      expect(answer.statusCode, 404);
      expect(jsonOf(answer)['detail'], 'Evento não encontrado.');
    }
  });

  test('is out of reach while its internet is off', () async {
    final internet = ValueNotifier(false);
    final server = DemoHttpClient(internet: internet);
    await expectLater(server.get(showcase), throwsA(predicate(isNetworkError)));

    internet.value = true;
    expect((await server.get(showcase)).statusCode, 200);
  });

  test('takes only GET to list the events', () async {
    final answer = await DemoHttpClient().post(showcase, body: '{}');

    expect(answer.statusCode, 404);
  });
}
