import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/config/network.dart';
import 'package:soldout/domain/models/server_clock.dart';

import '../fakes/fake_access_token_source.dart';
import '../fakes/fake_time.dart';

void main() {
  final url = Uri.parse('https://esgotado.invalid/api');

  /// Runs one request against answers given in order, the last one forever, and
  /// tells at which second each try was made and what came out.
  Future<({List<double> tries, int? status, Object? error})> run(
    List<Future<http.Response> Function()> answers, {
    int retries = 2,
    Duration answerWithin = const Duration(seconds: 35),
  }) async {
    final time = FakeTime();
    final tries = <double>[];
    final client = buildClient(
      clock: ServerClock(),
      tokens: FakeAccessTokenSource(['one']),
      retries: retries,
      answerWithin: answerWithin,
      network: MockClient((request) {
        expect(request.headers['authorization'], 'Bearer one');
        expect(request.body, 'c7');
        final answer = answers[tries.length.clamp(0, answers.length - 1)];
        tries.add(time.elapsed.inMilliseconds / 1000);
        return answer();
      }),
    );
    final outcome = time.run(() => Outcome(client.post(url, body: 'c7')));
    await time.pass(const Duration(minutes: 2));
    return (
      tries: tries,
      status: outcome.value?.statusCode,
      error: outcome.error,
    );
  }

  test('what is open to anyone goes with no signature', () async {
    final client = buildClient(
      clock: ServerClock(),
      network: MockClient(
        (request) async => http.Response('${request.headers}', 200),
      ),
    );

    expect((await client.get(url)).body, isNot(contains('authorization')));
  });

  Future<http.Response> ok() async => http.Response('', 200);
  Future<http.Response> lost() => Future.error(http.ClientException('Lost'));
  Future<http.Response> silence() => Completer<http.Response>().future;
  Future<http.Response> Function() busy(int status, [String? wait]) =>
      () async => http.Response('', status, headers: {'retry-after': ?wait});

  test('a lost connection is tried again, a little later each time', () async {
    final (:tries, :status, :error) = await run([lost, lost, ok]);

    expect(status, 200);
    expect(tries, hasLength(3));
    expect(tries[0], 0);
    expect(tries[1] - tries[0], inInclusiveRange(1, 2));
    expect(tries[2] - tries[1], inInclusiveRange(2, 3));
  });

  test('two tries more, and it gives up', () async {
    final (:tries, :status, :error) = await run([lost]);

    expect(tries, hasLength(3));
    expect(error, isA<http.ClientException>());
  });

  for (final code in [429, 503]) {
    test('$code waits what the server asks, and a draw', () async {
      final (:tries, :status, :error) = await run([busy(code, '7'), ok]);

      expect(status, 200);
      expect(tries, hasLength(2));
      expect(tries.last, inInclusiveRange(7, 8));
    });
  }

  test('the phones do not come back all at once', () async {
    final phones = await Future.wait([
      for (var phone = 0; phone < 20; phone++) run([busy(503, '1'), ok]),
    ]);

    expect({
      for (final phone in phones) phone.tries.last,
    }, hasLength(greaterThan(10)));
  });

  test('without a wait it uses its own', () async {
    final (:tries, :status, :error) = await run([busy(503), ok]);

    expect(tries.last, inInclusiveRange(1, 2));
  });

  test('a wait that nobody would bear comes back as it is', () async {
    final (:tries, :status, :error) = await run([busy(503, '3600'), ok]);

    expect(tries, hasLength(1));
    expect(status, 503);
  });

  test('other refusals are answers: they are not repeated', () async {
    for (final code in [400, 403, 404, 409, 422, 500, 502, 504]) {
      final (:tries, :status, :error) = await run([busy(code), ok]);

      expect((tries.length, status), (1, code));
    }
  });

  test('each try has the whole time to be answered', () async {
    final (:tries, :status, :error) = await run([silence, ok]);

    expect(status, 200);
    expect(tries.last, inInclusiveRange(36, 37));
  });

  test('at the gate there is one try, and a short one', () async {
    final (:tries, :status, :error) = await run(
      [silence],
      retries: 0,
      answerWithin: const Duration(seconds: 8),
    );

    expect(tries, hasLength(1));
    expect(error, isA<TimeoutException>());
  });
}
