import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/testing.dart';
import 'package:soldout/data/services/http/deadline_client.dart';

import '../../../fakes/fake_time.dart';

void main() {
  final url = Uri.parse('https://esgotado.invalid/api');

  http.Client patient(http.Client network) =>
      DeadlineClient(answerWithin: const Duration(seconds: 35), inner: network);

  /// An answer that starts at once and goes on for as long as the body does.
  http.Client flowing(StreamController<List<int>> body) => patient(
    MockClient.streaming(
      (_, _) async => http.StreamedResponse(body.stream, 200),
    ),
  );

  test('gives up on time, and lets the request go', () async {
    final time = FakeTime();
    var isGone = false;
    final client = patient(
      MockClient.streaming((request, _) async {
        await (request as http.Abortable).abortTrigger;
        isGone = true;
        throw http.RequestAbortedException();
      }),
    );
    final answer = time.run(() => Outcome(client.get(url)));

    await time.pass(const Duration(seconds: 34));
    expect(answer.error, isNull);
    expect(isGone, isFalse);

    await time.pass(const Duration(seconds: 1));
    expect(answer.error, isA<TimeoutException>());
    expect(isGone, isTrue);
  });

  test('once it starts, an answer may take as long as it needs', () async {
    final time = FakeTime();
    final body = StreamController<List<int>>();
    final answer = time.run(() => Outcome(flowing(body).get(url)));

    for (var part = 0; part < 20; part++) {
      await time.pass(const Duration(seconds: 15));
      body.add([part]);
    }
    await body.close();
    await time.pass(const Duration(seconds: 1));

    expect(answer.error, isNull);
    expect(answer.value?.bodyBytes, hasLength(20));
  });

  test('a long silence in the middle is a lost connection', () async {
    final time = FakeTime();
    final body = StreamController<List<int>>();
    final answer = time.run(() => Outcome(flowing(body).get(url)));

    await time.pass(const Duration(seconds: 20));
    body.add([1]);
    await time.pass(const Duration(seconds: 39));
    expect(answer.error, isNull);

    await time.pass(const Duration(seconds: 2));
    expect(answer.error, isA<TimeoutException>());
    expect(body.hasListener, isFalse);
  });

  test('sends the same request', () async {
    late http.Request sent;
    final client = patient(
      MockClient((request) async {
        sent = request;
        return http.Response('', 204);
      }),
    );

    await client.send(
      http.Request('POST', url)
        ..headers['idempotency-key'] = 'c7'
        ..followRedirects = false
        ..body = '{"seats":2}',
    );

    expect(sent.method, 'POST');
    expect(sent.url, url);
    expect(sent.headers, containsPair('idempotency-key', 'c7'));
    expect(sent.followRedirects, isFalse);
    expect(sent.body, '{"seats":2}');
  });

  test('closes the connection of an answer that never comes', () async {
    // The tests of Flutter answer 400 to everything, unless told otherwise.
    HttpOverrides.global = null;
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    final isClosed = Completer<void>();
    server.listen(
      (socket) => socket.listen(
        (_) {},
        onDone: isClosed.complete,
        onError: (_) => isClosed.complete(),
        cancelOnError: true,
      ),
    );
    final client = DeadlineClient(
      answerWithin: const Duration(milliseconds: 200),
      inner: IOClient(),
    );
    addTearDown(client.close);

    await expectLater(
      client.get(Uri.parse('http://localhost:${server.port}')),
      throwsA(isA<TimeoutException>()),
    );

    await isClosed.future.timeout(const Duration(seconds: 2));
  });
}
