import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/services/http/authenticated_client.dart';
import 'package:soldout/domain/models/failure.dart';

import '../../../fakes/fake_access_token_source.dart';

void main() {
  final url = Uri.parse('https://esgotado.invalid/api/booking/holds');
  late List<http.Request> sent;

  setUp(() => sent = []);

  /// A server that only takes one token.
  http.Client signedWith(
    List<String> tokens, {
    String? takes,
    Failure failure = const SessionEndedFailure(),
  }) => AuthenticatedClient(
    tokens: FakeAccessTokenSource(tokens, failure: failure),
    inner: MockClient((request) async {
      sent.add(request);
      final isWelcome = request.headers['authorization'] == 'Bearer $takes';
      return http.Response(isWelcome ? 'ok' : 'no', isWelcome ? 200 : 401);
    }),
  );

  test('signs with the token of who is in', () async {
    final client = signedWith(['one'], takes: 'one');

    expect((await client.get(url)).body, 'ok');
    expect(sent, hasLength(1));
  });

  for (final why in const <Failure>[SessionEndedFailure(), OfflineFailure()]) {
    test('sends nothing without who signs: ${why.runtimeType}', () async {
      final client = signedWith([], failure: why);

      await expectLater(client.get(url), throwsA(why));
      expect(sent, isEmpty);
    });
  }

  test('tries once more, with another token and the same request', () async {
    final client = signedWith(['one', 'two'], takes: 'two');

    final answer = await client.send(
      http.Request('POST', url)
        ..headers['idempotency-key'] = 'c7'
        ..followRedirects = false
        ..body = '{"seats":2}',
    );

    expect(answer.statusCode, 200);
    expect(sent, hasLength(2));
    for (final request in sent) {
      expect(request.method, 'POST');
      expect(request.headers, containsPair('idempotency-key', 'c7'));
      expect(request.followRedirects, isFalse);
      expect(request.body, '{"seats":2}');
    }
  });

  test('when there is no other token, says why', () async {
    final client = signedWith(['one']);

    await expectLater(client.get(url), throwsA(isA<SessionEndedFailure>()));
    expect(sent, hasLength(1));
  });

  test('does not insist after the second refusal', () async {
    final client = signedWith(['one', 'two', 'three'], takes: 'three');

    expect((await client.get(url)).statusCode, 401);
    expect(sent, hasLength(2));
  });
}
