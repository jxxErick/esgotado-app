import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

void main() {
  late http.Request sent;

  ApiHttpClient answering(Future<http.Response> Function() answer) =>
      ApiHttpClient(
        siteUrl: Uri.parse('https://esgotado.invalid'),
        inner: MockClient((request) {
          sent = request;
          return answer();
        }),
      );

  ApiHttpClient saying(int status, String body) => answering(
    // With no charset, as the API does: JSON is always UTF-8.
    () async => http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'application/json'},
    ),
  );

  Object? title(Json json) => json['title'];

  Future<Failure> failureOf(Future<Result<Object?>> call) async =>
      switch (await call) {
        Failed(:final failure) => failure,
        Ok(:final value) => fail('Got $value'),
      };

  test('reads JSON', () async {
    final result = await saying(200, '{"title":"Sarau de São João"}').get(
      '/api/catalog/events',
      query: {'city': 'São Luís', 'page': '0'},
      read: title,
    );

    expect(result, isA<Ok<Object?>>());
    expect((result as Ok<Object?>).value, 'Sarau de São João');
    expect(sent.method, 'GET');
    expect(sent.url.path, '/api/catalog/events');
    expect(sent.url.queryParameters, {'city': 'São Luís', 'page': '0'});
    expect(sent.headers['accept'], contains('application/problem+json'));
  });

  test('reads a list', () async {
    final result = await saying(
      200,
      '[{"title":"Sarau"},{"title":"Forró"}]',
    ).getAll('/api/booking/orders', read: title);

    expect((result as Ok<List<Object?>>).value, ['Sarau', 'Forró']);
    expect(sent.method, 'GET');
    expect(sent.url.toString(), 'https://esgotado.invalid/api/booking/orders');
  });

  test('an answer may have nothing to tell', () async {
    final result = await saying(200, '{}').get('/', read: title);

    expect((result as Ok<Object?>).value, isNull);
  });

  test('writes JSON', () async {
    await saying(
      201,
      '{"title":"ok"}',
    ).post('/api/booking/holds', body: {'eventId': 'e1'}, read: title);

    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'https://esgotado.invalid/api/booking/holds');
    expect(sent.headers['content-type'], startsWith('application/json'));
    expect(jsonDecode(sent.body), {'eventId': 'e1'});
  });

  test('a write may carry more than its body', () async {
    await saying(201, '{"title":"ok"}').post(
      '/api/booking/holds',
      headers: {'Idempotency-Key': 'k1'},
      read: title,
    );

    expect(sent.headers['idempotency-key'], 'k1');
    expect(sent.headers['content-type'], startsWith('application/json'));
  });

  test('what was deleted has nothing to say', () async {
    final result = await saying(204, '').delete('/api/booking/holds/h1');

    expect(result, isA<Ok<void>>());
    expect(sent.method, 'DELETE');
    expect(
      sent.url.toString(),
      'https://esgotado.invalid/api/booking/holds/h1',
    );
  });

  test('a redirect is not followed, or the token would go with it', () async {
    final failure = await failureOf(saying(302, '').get('/', read: title));

    expect(sent.followRedirects, isFalse);
    expect(failure, isA<ServerFailure>());
  });

  group('a problem', () {
    test('comes with its words, and with what it carries', () async {
      final failure = await failureOf(
        saying(
          409,
          jsonEncode({
            'type': 'urn:soldout:problem:active-hold',
            'title': 'Conflito',
            'status': 409,
            'detail': 'Você já tem uma reserva.',
            'instance': '/holds',
            'holdId': 'h1',
          }),
        ).post('/', read: title),
      );

      expect(
        failure,
        isA<ServerFailure>()
            .having((it) => it.status, 'status', 409)
            .having((it) => it.isA('active-hold'), 'active-hold', isTrue)
            .having((it) => it.title, 'title', 'Conflito')
            .having((it) => it.detail, 'detail', 'Você já tem uma reserva.')
            .having((it) => it.fields, 'fields', isEmpty)
            .having((it) => it.extras, 'extras', {'holdId': 'h1'}),
      );
    });

    test('says what is wrong with each field', () async {
      final failure = await failureOf(
        saying(
          400,
          jsonEncode({
            'type': 'urn:soldout:problem:validation',
            'title': 'Dados inválidos',
            'detail': 'Confira os campos.',
            'fields': {'gate': 'não pode ser vazio'},
          }),
        ).post('/', read: title),
      );

      expect(
        failure,
        isA<ServerFailure>()
            .having((it) => it.fields, 'fields', {'gate': 'não pode ser vazio'})
            .having((it) => it.extras, 'extras', isEmpty),
      );
    });

    for (final (status, body, words) in [
      (500, '<h1>Error</h1>', 'Serviço indisponível'),
      (503, '', 'Serviço indisponível'),
      (404, '{"error":"not found"}', 'Não foi possível atender'),
      (400, '[]', 'Não foi possível atender'),
    ]) {
      test('without words gets some: $status $body', () async {
        final failure = await failureOf(
          saying(status, body).get('/', read: title),
        );

        expect(
          failure,
          isA<ServerFailure>()
              .having((it) => it.status, 'status', status)
              .having((it) => it.title, 'title', words),
        );
      });
    }
  });

  test('401 means that the login is over', () async {
    final failure = await failureOf(saying(401, '{}').get('/', read: title));

    expect(failure, isA<SessionEndedFailure>());
  });

  group('without an answer', () {
    for (final error in <Exception>[
      TimeoutException('35 s'),
      http.ClientException('Connection closed'),
      const HandshakeException('A hotel in the middle'),
    ]) {
      test(
        '${error.runtimeType}: a read is offline, a write is a doubt',
        () async {
          final client = answering(() => Future.error(error));

          expect(
            await failureOf(client.get('/', read: title)),
            isA<OfflineFailure>(),
          );
          expect(
            await failureOf(client.post('/', read: title)),
            isA<NoAnswerFailure>(),
          );
          expect(await failureOf(client.delete('/')), isA<NoAnswerFailure>());
        },
      );
    }

    test('half an answer is none', () async {
      final client = ApiHttpClient(
        siteUrl: Uri.parse('https://esgotado.invalid'),
        inner: MockClient.streaming(
          (_, _) async => http.StreamedResponse(_halfAnAnswer(), 200),
        ),
      );

      expect(
        await failureOf(client.get('/', read: title)),
        isA<OfflineFailure>(),
      );
    });

    for (final status in [502, 504]) {
      test(
        '$status: the gateway did not wait, but the write may work',
        () async {
          final client = saying(
            status,
            '{"title":"Demorou","detail":"Demorou."}',
          );

          expect(
            await failureOf(client.post('/', read: title)),
            isA<NoAnswerFailure>(),
          );
          expect(
            await failureOf(client.get('/', read: title)),
            isA<ServerFailure>(),
          );
        },
      );
    }
  });

  test('a request that did not leave says so, even a write', () async {
    for (final why in const <Failure>[
      OfflineFailure(),
      SessionEndedFailure(),
    ]) {
      final client = answering(() => throw why);

      expect(await failureOf(client.get('/', read: title)), why);
      expect(await failureOf(client.post('/', read: title)), why);
    }
  });

  group('an answer that the app cannot read', () {
    late List<String> log;

    setUp(() {
      log = [];
      final records = Logger.root.onRecord.listen((it) => log.add(it.message));
      addTearDown(records.cancel);
    });

    test('becomes a failure, and the log tells which field', () async {
      final failure = await failureOf(
        saying(200, '{"buyer":"ana@exemplo.com"}').get(
          '/api/orders',
          query: {'email': 'ana@exemplo.com'},
          read: (json) => throw CheckedFromJsonException(
            json,
            'buyer',
            'OrderApiModel',
            'Invalid: ana@exemplo.com',
          ),
        ),
      );

      expect(
        failure,
        isA<ServerFailure>().having(
          (it) => it.title,
          'title',
          'Erro inesperado',
        ),
      );
      expect(log, [
        'The answer to GET /api/orders has a bad OrderApiModel.buyer',
      ]);
    });

    test('is anything that is not a JSON object', () async {
      for (final body in ['<h1>Bem-vindo ao Wi-Fi</h1>', '[]', '']) {
        expect(
          await failureOf(saying(200, body).get('/', read: title)),
          isA<ServerFailure>(),
        );
      }
      expect(log, everyElement('The answer to GET / is not a JSON object'));
    });

    test('is anything that is not a list, when there should be one', () async {
      for (final body in ['<h1>Bem-vindo ao Wi-Fi</h1>', '{}', '']) {
        expect(
          await failureOf(saying(200, body).getAll('/', read: title)),
          isA<ServerFailure>(),
        );
      }
      expect(log, everyElement('The answer to GET / is not a JSON list'));
    });

    test('is a list with something else in it', () async {
      await failureOf(saying(200, '[1]').getAll('/', read: _titleOf));

      expect(log, ['The answer to GET / has a bad EventApiModel.title']);
    });
  });

  group('a large answer, read away from the screen,', () {
    // Outside of the test, or the other isolate would get all that is around.
    test('comes out the same', () async {
      final result = await saying(
        200,
        _large({'title': 'Sarau de São João'}),
      ).get('/', read: _titleOf);

      expect((result as Ok<String>).value, 'Sarau de São João');
    });

    test('still tells the log what is wrong with it', () async {
      final log = <String>[];
      final records = Logger.root.onRecord.listen((it) => log.add(it.message));
      addTearDown(records.cancel);

      await failureOf(saying(200, _large({})).get('/', read: _titleOf));

      expect(log, ['The answer to GET / has a bad EventApiModel.title']);
    });
  });

  test('a bug is not a failure: it goes up', () async {
    await expectLater(
      saying(200, '{}').get<void>('/', read: (_) => throw StateError('bug')),
      throwsStateError,
    );
  });
}

String _large(Json json) =>
    jsonEncode({...json, 'seats': List.filled(20000, 'A1')});

String _titleOf(Json json) => switch (json['title']) {
  final String title => title,
  _ => throw CheckedFromJsonException(json, 'title', 'EventApiModel', 'None'),
};

Stream<List<int>> _halfAnAnswer() async* {
  yield utf8.encode('{"tit');
  throw const SocketException('Connection reset by peer');
}
