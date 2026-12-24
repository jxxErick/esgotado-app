import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/services/http/authenticated_client.dart';

import '../../../fakes/fake_access_token_source.dart';

void main() {
  final url = Uri.parse('https://esgotado.invalid/api/booking/holds');
  late List<http.Request> sent;

  setUp(() => sent = []);

  /// A server that only takes the tokens it knows.
  http.Client signedWith(List<String?> tokens, {required Set<String?> takes}) =>
      AuthenticatedClient(
        tokens: FakeAccessTokenSource(tokens),
        inner: MockClient((request) async {
          sent.add(request);
          final isWelcome = takes.contains(request.headers['authorization']);
          return http.Response(isWelcome ? 'ok' : 'no', isWelcome ? 200 : 401);
        }),
      );

  test('signs with the token of who is in', () async {
    final client = signedWith(['one'], takes: {'Bearer one'});

    expect((await client.get(url)).body, 'ok');
    expect(sent, hasLength(1));
  });

  test('signs nothing when nobody is in', () async {
    final client = signedWith([null], takes: {null});

    expect((await client.get(url)).body, 'ok');
    expect(sent.single.headers, isNot(contains('authorization')));
  });

  test('tries once more, with another token and the same request', () async {
    final client = signedWith(['one', 'two'], takes: {'Bearer two'});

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

  test('gives the refusal back when there is no other token', () async {
    final client = signedWith(['one'], takes: {});

    final answer = await client.get(url);

    expect((answer.statusCode, answer.body), (401, 'no'));
    expect(sent, hasLength(1));
  });

  test('does not insist after the second refusal', () async {
    final client = signedWith(['one', 'two', 'three'], takes: {'Bearer three'});

    expect((await client.get(url)).statusCode, 401);
    expect(sent, hasLength(2));
  });

  test('who was put out still sees what everyone sees', () async {
    final client = signedWith(['one', null], takes: {null});

    expect((await client.get(url)).body, 'ok');
    expect(sent.last.headers, isNot(contains('authorization')));
  });
}
