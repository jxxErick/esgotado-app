import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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
    late FakeTime time;
    late DemoHttpClient server;

    setUp(() {
      time = FakeTime();
      server = DemoHttpClient();
    });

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

      final looking = time.run(
        () => server
            .send(http.Request('GET', streamOf(id)))
            .asStream()
            .asyncExpand((answer) => answer.stream)
            .transform(utf8.decoder)
            .listen(heard.add),
      );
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
      final looking = time.run(
        () => server
            .send(http.Request('GET', streamOf(sarau)))
            .asStream()
            .asyncExpand((answer) => answer.stream)
            .listen((_) {}),
      );
      await time.pass(const Duration(minutes: 20));
      await looking.cancel();

      expect((await count(seatsOf(sarau)))['AVAILABLE'], greaterThan(0));
    });

    test('that are all sold stay so', () async {
      final id = await idOf('Contos da Meia-Noite');
      final heard = <String>[];
      final looking = time.run(
        () => server
            .send(http.Request('GET', streamOf(id)))
            .asStream()
            .asyncExpand((answer) => answer.stream)
            .transform(utf8.decoder)
            .listen(heard.add),
      );
      await time.pass(const Duration(seconds: 20));
      await looking.cancel();

      expect((await count(seatsOf(id))).keys, {'SOLD'});
      expect({...heard}, {':keep-alive\n\n'});
    });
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

  test('takes only GET to list the events', () async {
    final answer = await DemoHttpClient().post(showcase, body: '{}');

    expect(answer.statusCode, 404);
  });
}
