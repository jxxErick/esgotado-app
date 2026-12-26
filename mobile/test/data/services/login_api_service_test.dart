import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

import '../../fakes/fake_keycloak.dart';

void main() {
  late List<http.Request> sent;

  LoginApiService answering(FutureOr<http.Response> Function() answer) =>
      LoginApiService(
        siteUrl: Uri.parse('https://esgotado.invalid'),
        http: MockClient((request) async {
          sent.add(request);
          return await answer();
        }),
      );

  LoginApiService saying(int status, String body) => answering(
    // With no charset, as Keycloak does: JSON is always UTF-8.
    () => http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'application/json'},
    ),
  );

  String login(Map<String, Object?> claims) => jsonEncode({
    'access_token': 'access-1',
    'expires_in': 900,
    'refresh_token': 'refresh-1',
    'id_token': FakeKeycloak.tokenOf(claims),
    'token_type': 'Bearer',
  });

  setUp(() => sent = []);

  Object? outcomeOf(Result<Object?> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => failure.runtimeType,
  };

  void expectSent(String end, Map<String, String> form) {
    final request = sent.single;
    expect(request.method, 'POST');
    expect(
      '${request.url}',
      'https://esgotado.invalid/auth/realms/soldout/protocol/openid-connect/'
          '$end',
    );
    expect(request.bodyFields, {'client_id': 'soldout-mobile', ...form});
    // Whoever is at another address has no business with a login.
    expect(request.followRedirects, isFalse);
  }

  test('trades the code of the page for a login', () async {
    final result = await saying(
      200,
      login({
        'preferred_username': 'joao',
        'name': 'João Conceição',
        'email': 'joao@example.com',
        'nonce': 'the-nonce',
      }),
    ).exchange(FakeKeycloak.code);

    expectSent('token', {
      'grant_type': 'authorization_code',
      'code': 'the-code',
      'code_verifier': 'the-verifier',
      'redirect_uri': 'br.dev.erick.soldout:/login',
    });
    if (result case Ok(:final value)) {
      expect(value.accessToken, 'access-1');
      expect(value.expiresIn, 900);
      expect(value.refreshToken, 'refresh-1');
      expect(value.idToken.preferredUsername, 'joao');
      expect(value.idToken.name, 'João Conceição');
      expect(value.idToken.email, 'joao@example.com');
      expect(value.idToken.nonce, 'the-nonce');
    } else {
      fail('Got $result');
    }
  });

  test('renews it, for as long as it is good', () async {
    final service = saying(200, login({'preferred_username': 'joao'}));

    expect(await service.renew('refresh-0'), isA<Ok<Object?>>());

    expectSent('token', {
      'grant_type': 'refresh_token',
      'refresh_token': 'refresh-0',
    });
  });

  test('only Keycloak ends a login, and with these words', () async {
    final service = saying(
      400,
      '{"error":"invalid_grant","error_description":"Token is not active"}',
    );

    expect(outcomeOf(await service.renew('refresh-0')), SessionEndedFailure);
  });

  for (final (status, body) in [
    (400, '{"error":"invalid_request"}'),
    (401, '{"error":"invalid_client"}'),
    (404, '{"error":"Realm does not exist"}'),
    (502, '<html>Bad Gateway</html>'),
    (503, ''),
    (200, '<html>Conecte-se ao Wi-Fi</html>'),
    (200, '[]'),
    (200, '{"access_token":"access-1"}'),
    (200, login({'name': 'Sem login'})),
    (200, login({}).replaceAll('.', '')),
  ]) {
    test('$status $body is trouble, and not the end of it', () async {
      final result = await saying(status, body).renew('refresh-0');

      expect(outcomeOf(result), ServerFailure);
    });
  }

  test('no answer is no internet', () async {
    final service = answering(() => throw http.ClientException('No network'));

    expect(outcomeOf(await service.renew('refresh-0')), OfflineFailure);
    expect(
      outcomeOf(await service.exchange(FakeKeycloak.code)),
      OfflineFailure,
    );
  });

  test('a mistake of ours is not the fault of the network', () async {
    final service = answering(() => throw const FormatException('Ours'));

    await expectLater(service.renew('refresh-0'), throwsFormatException);
    await expectLater(service.end('refresh-0'), throwsFormatException);
  });

  group('ending a login', () {
    test('tells the server which one', () async {
      await saying(204, '').end('refresh-1');

      expectSent('logout', {'refresh_token': 'refresh-1'});
    });

    test('goes on if nobody hears', () async {
      final service = answering(() => throw http.ClientException('No network'));

      await expectLater(service.end('refresh-1'), completes);
    });
  });

  test('what goes to the log has nothing of the person', () async {
    final log = <String>[];
    final records = Logger.root.onRecord.listen((it) => log.add(it.message));
    addTearDown(records.cancel);

    await saying(500, '{"error":"ana@example.com"}').renew('refresh-1');
    await saying(200, 'ana@example.com').renew('refresh-1');
    await saying(200, login({'email': 'ana@example.com'})).renew('refresh-1');

    expect(log, [
      'The login was refused with 500',
      'The login answered 200, and not in JSON',
      'The login has a bad preferred_username',
    ]);
  });
}
