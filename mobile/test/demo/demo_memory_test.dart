import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_memory.dart';
import 'package:soldout/demo/demo_seats.dart';

/// The app closes and opens again, and the server of the demo with it.
void main() {
  final start = DateTime.utc(2027, 1, 10, 13);
  final [event, other, ...] = [
    for (final event in demoEvents)
      if (!event.isSoldOut && !event.waitingRoomEnabled && event.bought.isEmpty)
        event.id,
  ];
  final withLine = demoEvents.firstWhere((it) => it.waitingRoomEnabled).id;

  late File file;
  late DemoHttpClient server;

  /// How long after the [start] it is.
  late Duration elapsed;

  T now<T>(T Function() body) =>
      withClock(Clock.fixed(start.add(elapsed)), body);

  void open() => server = now(() => DemoHttpClient(memory: DemoMemory(file)));

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('demo');
    addTearDown(() => folder.deleteSync(recursive: true));
    file = File('${folder.path}/demo.json');
    elapsed = .zero;
    open();
  });

  Future<Object?> ask(
    String method,
    String path, {
    Object? body,
    DemoLogin by = .customer,
  }) async {
    final request = http.Request(
      method,
      Uri.https('esgotado.invalid', '/api/$path'),
    );
    request.headers.addAll({
      'Authorization': 'Bearer ${by.toJson(isRenewal: false)['access_token']}',
      'Idempotency-Key': '${jsonEncode(body)} at $elapsed',
    });
    if (body != null) request.body = jsonEncode(body);
    final answer = await now(() => server.send(request));
    return jsonDecode(await answer.stream.bytesToString());
  }

  Future<Map<String, String>> seatsIn(String event) async => _statusesIn(
    (await ask('GET', 'booking/events/$event/seats'))! as Map<String, Object?>,
  );

  Future<String> freeSeatIn(String event) async =>
      (await seatsIn(event)).entries
          .firstWhere((seat) => seat.value == 'AVAILABLE')
          .key;

  Future<Map<String, Object?>> hold(String event, String seat) async =>
      (await ask(
            'POST',
            'booking/holds',
            body: {
              'eventId': event,
              'seatIds': [seat],
            },
          ))!
          as Map<String, Object?>;

  Future<Map<String, Object?>> order(Object? holdId, String seat) async =>
      (await ask(
            'POST',
            'booking/orders',
            body: {
              'holdId': holdId,
              'tickets': [
                {'seatId': seat, 'type': 'HALF'},
              ],
              'paymentMethod': 'PIX',
              'couponCode': 'ROCK10',
            },
          ))!
          as Map<String, Object?>;

  /// What the QR of the first ticket of the person says.
  Future<Object?> theirTicket() async {
    final tickets = (await ask('GET', 'booking/tickets'))! as List;
    return (tickets.first as Map)['code'];
  }

  Future<Map<String, Object?>> checkIn(Object? code) async =>
      (await ask(
            'POST',
            'booking/check-ins',
            by: .gate,
            body: {
              'eventId': demoEvents.firstWhere((it) => it.bought.isNotEmpty).id,
              'gate': 'Portão A',
              'code': code,
            },
          ))!
          as Map<String, Object?>;

  test('the seats are still of the person', () async {
    final seat = await freeSeatIn(event);
    final held = await hold(event, seat);

    open();

    expect(await ask('GET', 'booking/holds/${held['holdId']}'), held);
    expect((await seatsIn(event))[seat], 'HELD');
  });

  test('time runs with the app closed too', () async {
    final seat = await freeSeatIn(event);
    final {'holdId': id} = await hold(event, seat);

    elapsed = const Duration(minutes: 10);
    open();

    expect(
      await ask('GET', 'booking/holds/$id'),
      containsPair('status', 'EXPIRED'),
    );
    expect((await seatsIn(event))[seat], 'AVAILABLE');
  });

  test('a Pix waits for the person, and then gets there', () async {
    final seat = await freeSeatIn(event);
    final {'holdId': holdId} = await hold(event, seat);
    final placed = await order(holdId, seat);

    elapsed = const Duration(minutes: 5);
    open();
    expect(await ask('GET', 'booking/orders/${placed['orderId']}'), placed);
    expect(
      await ask('GET', 'booking/holds/$holdId'),
      containsPair('status', 'ACTIVE'),
    );

    final payment = await ask('GET', 'payments/orders/${placed['orderId']}');
    now(() => server.bank.pay('${(payment! as Map)['chargeId']}'));
    // The app may close right after it, and the money does not go back.
    open();
    elapsed += const Duration(seconds: 1);
    expect(
      await ask('GET', 'booking/orders/${placed['orderId']}'),
      containsPair('status', 'CONFIRMED'),
    );

    // It is not only on its way anymore: it is paid for good.
    open();
    expect((await seatsIn(event))[seat], 'SOLD');
    expect(await ask('GET', 'booking/orders'), hasLength(2));
  });

  test('a line goes on without the person', () async {
    final path = 'booking/waiting-room/$withLine';
    await ask('POST', '$path/join');

    open();
    expect(await ask('GET', path), containsPair('position', 4812));

    elapsed = const Duration(minutes: 10);
    open();
    expect(await ask('GET', path), containsPair('position', 1812));

    now(server.hurryLines);
    open();
    elapsed += const Duration(seconds: 30);
    final turn = await ask('GET', path);
    expect(turn, containsPair('state', 'ADMITTED'));

    open();
    expect(await ask('GET', path), turn);
  });

  test('a ticket that was read is still used', () async {
    final code = await theirTicket();
    final entry = await checkIn(code);
    expect(entry, containsPair('result', 'VALID'));

    open();
    elapsed = const Duration(minutes: 1);

    expect(await checkIn(code), {...entry, 'result': 'ALREADY_USED'});
  });

  test('who took the internet away finds it gone', () {
    final internet = ValueNotifier(true);
    now(() => DemoHttpClient(memory: DemoMemory(file), internet: internet));
    internet.value = false;

    final next = ValueNotifier(true);
    now(() => DemoHttpClient(memory: DemoMemory(file), internet: next));
    expect(next.value, isFalse);
    next.value = true;

    final last = ValueNotifier(true);
    now(() => DemoHttpClient(memory: DemoMemory(file), internet: last));
    expect(last.value, isTrue);
  });

  test('nobody else gets the seats, whatever the new draw says', () {
    final seats = DemoSeats(demoEvents.firstWhere((it) => it.id == event));
    Map<String, String> all() => _statusesIn(seats.toMapJson(start));
    final taken = all().entries.firstWhere((seat) => seat.value == 'HELD').key;

    seats.giveBack([taken], .held);
    // Whoever had it pays, or gives up.
    for (var i = 0; i < 20; i++) {
      seats.change();
    }

    expect(all()[taken], 'HELD');
  });

  test('the next one has a number of its own', () async {
    final first = await hold(event, await freeSeatIn(event));

    open();
    final second = await hold(other, await freeSeatIn(other));

    expect(second['holdId'], isNot(first['holdId']));
  });

  for (final (what, text) in const [
    ('that was cut short', '{"holds": [{"num'),
    ('of something else', '[1, 2, 3]'),
    ('of an event that is gone', _ofAnotherVersion),
    ('of a line that makes no sense', _ofNoLine),
    ('of an entry that makes no sense', _ofNoEntry),
  ]) {
    test('a memory $what does not stop the app', () async {
      file.writeAsStringSync(text);

      open();

      expect(await hold(event, await freeSeatIn(event)), contains('holdId'));
    });
  }
}

Map<String, String> _statusesIn(Map<String, Object?> map) => {
  for (final sector in (map['sectors']! as List).cast<Map<String, Object?>>())
    for (final seat in (sector['seats']! as List).cast<Map<String, Object?>>())
      '${seat['seatId']}': '${seat['status']}',
};

const _ofNoLine =
    '{"gate": {}, "accounts": {"cliente": {"holds": [], "orders": [], '
    '"lines": {"e": {"at": "?", "paceInMilliseconds": 60000}, '
    '"f": {"at": "2027-01-10T13:10:00.000Z", "paceInMilliseconds": 0}}}}}';

const _ofNoEntry =
    '{"accounts": {}, "gate": {"a": 1, "b": {"at": "?", "gate": "Portão A"}}}';

const _ofAnotherVersion =
    '{"gate": {}, "accounts": {"cliente": {"lines": {}, "orders": [], '
    '"holds": [{"number": 1, "key": "k", "eventId": "gone", '
    '"expiresAt": "2027-01-10T13:10:00.000Z", "seatIds": [], '
    '"status": "ACTIVE", "hasOrder": false}]}}}';
