import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:json_annotation/json_annotation.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/services/http/deadline_client.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

typedef Json = Map<String, Object?>;

/// What an answer says or, when it makes no sense, what is wrong with it.
typedef _Reader<T> = ({T? value, String? wrong}) Function(Object? json);

/// Speaks JSON with the API, and turns all that goes wrong into a [Failure].
class ApiHttpClient({
  required final http.Client _inner,
  required final Uri _siteUrl,
}) {
  static final _log = Logger('ApiHttpClient');

  /// The map of a big event takes long enough to read for the scrolling to
  /// stumble. From this size on, another isolate does it; it is where Flutter
  /// draws the same line for its own files.
  static const int _large = 50 * 1024;

  /// The members of a problem that every problem has.
  static const _standard = {'type', 'title', 'status', 'detail', 'instance'};

  Future<Result<T>> get<T>(
    String path, {
    required T Function(Json json) read,
    Map<String, String> query = const {},
  }) => _send(
    http.Request(
      'GET',
      _siteUrl.replace(
        path: path,
        queryParameters: query.isEmpty ? null : query,
      ),
    ),
    _one(read),
  );

  /// Like [get], for the answers that are a list.
  Future<Result<List<T>>> getAll<T>(
    String path, {
    required T Function(Json json) read,
  }) => _send(http.Request('GET', _siteUrl.replace(path: path)), _many(read));

  Future<Result<T>> post<T>(
    String path, {
    required T Function(Json json) read,
    Json body = const {},
    Map<String, String> headers = const {},
  }) => _send(
    http.Request('POST', _siteUrl.replace(path: path))
      ..headers.addAll(headers)
      ..headers[HttpHeaders.contentTypeHeader] = 'application/json'
      ..body = jsonEncode(body),
    _one(read),
  );

  /// What is gone has nothing to say.
  Future<Result<void>> delete(String path) async => switch (await _ask(
    http.Request('DELETE', _siteUrl.replace(path: path)),
  )) {
    Ok() => const Ok(null),
    Failed(:final failure) => Failed(failure),
  };

  Future<Result<T>> _send<T>(http.Request request, _Reader<T> read) async =>
      switch (await _ask(request)) {
        Ok(:final value) => await _read(value, read, of: request),
        Failed(:final failure) => Failed(failure),
      };

  /// The answer as it came, once it is a good one.
  Future<Result<http.Response>> _ask(http.Request request) async {
    request
      ..headers[HttpHeaders.acceptHeader] =
          'application/json, application/problem+json'
      // The token would go along to wherever a redirect points.
      ..followRedirects = false;
    final isWrite = request.method != 'GET';
    final http.Response answer;
    try {
      answer = await http.Response.fromStream(await _inner.send(request));
    } on Failure catch (failure) {
      // It did not even leave, for lack of who signs it.
      return Failed(failure);
    } on Exception catch (error) {
      if (!isNetworkError(error)) rethrow;
      return Failed(isWrite ? const NoAnswerFailure() : const OfflineFailure());
    }
    return switch (answer.statusCode) {
      >= 200 && < 300 => Ok(answer),
      HttpStatus.unauthorized => const Failed(SessionEndedFailure()),
      // The gateway gave up on a service that may still be working on it.
      HttpStatus.badGateway ||
      HttpStatus.gatewayTimeout when isWrite => const Failed(NoAnswerFailure()),
      _ => Failed(_problemOf(answer)),
    };
  }

  Future<Result<T>> _read<T>(
    http.Response answer,
    _Reader<T> read, {
    required http.Request of,
  }) async {
    final body = answer.bodyBytes;
    final (:value, :wrong) = body.length < _large
        ? _parsed(body, read)
        : await Isolate.run(() => _parsed(body, read));
    if (wrong == null) return Ok(value as T);
    _log.severe('The answer to ${of.method} ${of.url.path} $wrong');
    return Failed(
      _wordless(
        answer,
        title: 'Erro inesperado',
        detail: 'Algo deu errado. Tente de novo em instantes.',
      ),
    );
  }

  static _Reader<T> _one<T>(T Function(Json json) read) => (json) {
    if (json is! Json) return (value: null, wrong: 'is not a JSON object');
    return (value: read(json), wrong: null);
  };

  static _Reader<List<T>> _many<T>(T Function(Json json) read) => (json) {
    if (json is! List<Object?>) {
      return (value: null, wrong: 'is not a JSON list');
    }
    return (
      value: [
        for (final item in json)
          // An empty one says what is missing in it.
          read(item is Json ? item : const {}),
      ],
      wrong: null,
    );
  };

  static ({T? value, String? wrong}) _parsed<T>(
    Uint8List body,
    _Reader<T> read,
  ) {
    try {
      return read(_jsonOf(body));
    } on CheckedFromJsonException catch (error) {
      // Only names: the values may be personal.
      return (value: null, wrong: 'has a bad ${error.className}.${error.key}');
    }
  }

  static ServerFailure _problemOf(http.Response answer) => switch (_jsonOf(
    answer.bodyBytes,
  )) {
    {'title': final String title, 'detail': final String detail} &&
        final Json problem =>
      ServerFailure(
        status: answer.statusCode,
        type: '${problem['type'] ?? 'about:blank'}',
        title: title,
        detail: detail,
        fields: {
          if (problem['fields'] case final Json fields)
            for (final MapEntry(key: name, :value) in fields.entries)
              name: '$value',
        },
        extras: {
          for (final MapEntry(key: name, :value) in problem.entries)
            if (name != 'fields' && !_standard.contains(name)) name: value,
        },
      ),
    _ when answer.statusCode >= 500 => _wordless(
      answer,
      title: 'Serviço indisponível',
      detail: 'O serviço está fora do ar agora. Tente de novo em instantes.',
    ),
    _ => _wordless(
      answer,
      title: 'Não foi possível atender',
      detail: 'Não foi possível atender o pedido.',
    ),
  };

  /// The answer came without words to show, from a proxy on the way perhaps.
  static ServerFailure _wordless(
    http.Response answer, {
    required String title,
    required String detail,
  }) => ServerFailure(
    status: answer.statusCode,
    type: 'about:blank',
    title: title,
    detail: detail,
  );

  static Object? _jsonOf(Uint8List body) {
    try {
      return jsonDecode(utf8.decode(body));
    } on FormatException {
      return null;
    }
  }
}
