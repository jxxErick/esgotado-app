import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/demo/demo_http_client.dart';

void main() {
  final showcase = Uri.https('esgotado.invalid', '/api/catalog/events', {
    'size': '50',
  });

  Future<List<Map<String, Object?>>> eventsOn(DateTime day) async {
    final answer = await withClock(
      Clock.fixed(day),
      () => DemoHttpClient().get(showcase),
    );
    if (jsonDecode(utf8.decode(answer.bodyBytes)) case {
      'events': final List<Object?> events,
    }) {
      return events.cast();
    }
    return fail(answer.body);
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

  test('takes only GET to list the events', () async {
    final answer = await DemoHttpClient().post(showcase, body: '{}');

    expect(answer.statusCode, 404);
  });
}
