import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';

/// The line of the demo, seen from the outside: it has to be as the one of the
/// server, that is in the recordings, and to move by itself.
void main() {
  final start = DateTime.utc(2027, 1, 10, 13);
  final [event, other, ...] = [
    for (final event in demoEvents)
      if (event.waitingRoomEnabled) event.id,
  ];
  final withNoLine = demoEvents.firstWhere((it) => !it.waitingRoomEnabled).id;

  late DemoHttpClient server;

  /// How long after the [start] it is.
  late Duration elapsed;

  setUp(() {
    server = DemoHttpClient();
    elapsed = .zero;
  });

  T now<T>(T Function() body) =>
      withClock(Clock.fixed(start.add(elapsed)), body);

  Future<Map<String, Object?>> ask(
    String method,
    String path, {
    Object? body,
    String? pass,
  }) async {
    final request = http.Request(
      method,
      Uri.https('esgotado.invalid', '/api/booking/$path'),
    );
    request.headers.addAll({
      'Authorization': 'Bearer of-the-demo',
      'Idempotency-Key': jsonEncode(body),
      'X-Queue-Pass': ?pass,
    });
    if (body != null) request.body = jsonEncode(body);
    final answer = await now(() => server.send(request));
    final json = jsonDecode(await answer.stream.bytesToString());
    return (json as Map<String, Object?>)..['status'] ??= answer.statusCode;
  }

  Future<Map<String, Object?>> join([String? id]) =>
      ask('POST', 'waiting-room/${id ?? event}/join');
  Future<Map<String, Object?>> find([String? id]) =>
      ask('GET', 'waiting-room/${id ?? event}');

  Future<String> aFreeSeat() async {
    final map = await ask('GET', 'events/$event/seats');
    return RegExp('"seatId":"([^"]+)"[^}]*"status":"AVAILABLE"')
        .firstMatch(jsonEncode(map))!
        .group(1)!;
  }

  Future<Map<String, Object?>> hold({String? pass}) async => await ask(
    'POST',
    'holds',
    body: {
      'eventId': event,
      'seatIds': [await aFreeSeat()],
    },
    pass: pass,
  );

  test('has a lot of people, and goes one batch at a time', () async {
    expect(await join(), {
      'eventId': event,
      'state': 'WAITING',
      'position': 4812,
      // Twenty seconds for the first batch, sixteen minutes for the others, and
      // the second that the server takes to see that the time has come.
      'estimatedWaitSeconds': 981,
      'retryAfterSeconds': 30,
      'pass': null,
      'passExpiresAt': null,
      'status': 200,
    });

    elapsed = const Duration(seconds: 19);
    expect((await find())['position'], 4812);
    elapsed = const Duration(seconds: 20);
    expect((await find())['position'], 4512);
    elapsed = const Duration(seconds: 80);
    expect((await find())['position'], 4212);
  });

  test('always ends when it said that it would', () async {
    await join();
    for (; elapsed.inSeconds < 980; elapsed += const Duration(seconds: 7)) {
      final wait = (await find())['estimatedWaitSeconds']! as int;
      expect(elapsed.inSeconds + wait, 981, reason: 'After $elapsed');
    }
    elapsed = const Duration(seconds: 980);
    expect((await find())['state'], 'ADMITTED');
  });

  test('keeps the place of whoever comes in twice', () async {
    await join();
    elapsed = const Duration(minutes: 5);

    expect((await join())['position'], 3312);
  });

  test('asks for patience, and less of it near the end', () async {
    await join();
    elapsed = const Duration(seconds: 975);

    expect(
      await find(),
      allOf(
        containsPair('position', 12),
        containsPair('estimatedWaitSeconds', 6),
        containsPair('retryAfterSeconds', 6),
      ),
    );
  });

  test('gives a pass, that opens the seats for a while', () async {
    await join();
    elapsed = const Duration(minutes: 17);
    final turn = await find();
    expect(turn['state'], 'ADMITTED');
    expect(turn['passExpiresAt'], '2027-01-10T13:31:20.000Z');

    final refusal = await hold();
    expect(refusal['type'], 'urn:soldout:problem:queue-pass');
    expect(refusal['detail'], startsWith('Este evento tem fila virtual'));
    expect((await hold(pass: 'mine'))['status'], 403);
    final held = await hold(pass: '${turn['pass']}');
    expect(held['status'], 'ACTIVE');

    // The pass is over, and what was held with it is not.
    elapsed = const Duration(minutes: 40);
    expect((await find())['status'], 404);
  });

  test('a pass that is over opens nothing', () async {
    await join();
    elapsed = const Duration(minutes: 32);

    final refusal = await hold(pass: 'demo.${_turnOf(start)}');

    expect(refusal['status'], 403);
    expect(
      refusal['detail'],
      'Seu passe da fila venceu. Entre na sala de espera de novo.',
    );
    expect((await join())['position'], 4812);
  });

  test('goes faster for whoever does not want to wait', () async {
    await join();
    await join(other);
    elapsed = const Duration(minutes: 2);

    now(server.hurryLines);

    for (final id in [event, other]) {
      expect(
        await find(id),
        allOf(
          containsPair('position', 4212),
          containsPair('estimatedWaitSeconds', 31),
        ),
      );
    }
    elapsed += const Duration(seconds: 15);
    expect((await find())['position'], inInclusiveRange(1800, 2400));
    elapsed += const Duration(seconds: 15);
    final turn = await find();
    expect(turn['state'], 'ADMITTED');

    // Whoever has the pass does not lose any of its time.
    now(server.hurryLines);
    expect(await find(), turn);
  });

  test('is only there for whoever comes in', () async {
    expect((await find())['detail'], 'Você não está na fila deste evento.');
    await join(other);
    expect((await find())['status'], 404);
  });

  test('is not in every event', () async {
    for (final answer in [await join(withNoLine), await find(withNoLine)]) {
      expect(answer['status'], 422);
      expect(answer['detail'], startsWith('Este evento não tem fila'));
    }
  });
}

/// When the turn comes, for whoever came in at the [start].
int _turnOf(DateTime start) =>
    start.add(const Duration(seconds: 980)).millisecondsSinceEpoch;
