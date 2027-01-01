import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_sample.dart';

void main() {
  late DemoHttpClient server;

  setUp(() => server = DemoHttpClient());

  Future<Object?> ask(
    String method,
    String path, {
    DemoLogin by = .customer,
    Object? body,
  }) async {
    final request = http.Request(
      method,
      Uri.https('esgotado.invalid', '/api/booking/$path'),
    );
    request.headers.addAll({
      'Authorization': 'Bearer ${by.toJson(isRenewal: false)['access_token']}',
      'Idempotency-Key': jsonEncode(body),
    });
    if (body != null) request.body = jsonEncode(body);
    final answer = await server.send(request);
    return jsonDecode(await answer.stream.bytesToString());
  }

  Future<Map<String, Object?>> read(
    DemoSample sample, {
    required String event,
  }) async =>
      (await ask(
            'POST',
            'check-ins',
            by: .gate,
            body: {'eventId': event, 'gate': 'Portão A', 'code': sample.code},
          ))!
          as Map<String, Object?>;

  for (final event in demoEvents) {
    test('there is a ticket of each kind for ${event.title}', () async {
      final whole = await read(.whole, event: event.id);
      expect(whole, containsPair('result', 'VALID'));
      expect(whole, containsPair('ticketType', 'FULL'));
      expect(whole, containsPair('eventTitle', event.title));

      final half = await read(.half, event: event.id);
      expect(half, containsPair('result', 'VALID'));
      expect(half, containsPair('ticketType', 'HALF'));

      final other = await read(.ofAnotherEvent, event: event.id);
      expect(other, containsPair('result', 'INVALID'));
      expect(other['eventTitle'], isNot(event.title));

      final fake = await read(.fake, event: event.id);
      expect(fake, containsPair('result', 'INVALID'));
      expect(fake, containsPair('eventTitle', null));
    });
  }

  test('an answer may get lost, but the ticket went in', () async {
    final event = demoEvents.first.id;
    await expectLater(
      read(.unheard, event: event),
      throwsA(isA<http.ClientException>()),
    );

    final again = await read(.unheard, event: event);

    expect(again, containsPair('result', 'ALREADY_USED'));
    expect(again, containsPair('checkedInGate', 'Portão A'));
  });

  test('the first ones are of the person, if they bought any', () async {
    Future<List<Object?>> statuses() async => [
      for (final ticket in (await ask('GET', 'tickets'))! as List)
        (ticket as Map)['status'],
    ];
    final bought = demoEvents.firstWhere((it) => it.bought.isNotEmpty).id;
    expect(await statuses(), ['VALID', 'VALID']);

    await read(.whole, event: bought);
    expect(await statuses(), ['USED', 'VALID']);
    await read(.half, event: bought);
    expect(await statuses(), ['USED', 'USED']);
  });

  test('whoever works there has nothing that somebody else bought', () async {
    expect(await ask('GET', 'tickets'), hasLength(2));
    expect(await ask('GET', 'tickets', by: .gate), isEmpty);
    expect(await ask('GET', 'orders', by: .gate), isEmpty);
  });
}
