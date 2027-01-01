import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/models/token_api_model.dart';

import 'fake_keycloak.dart';

/// What the real API said to one request, kept by
/// `scripts/record-mobile-fixtures.mjs`.
class Recording({
  required final String name,
  required final String method,
  required final Uri address,

  /// The one that has to come before, for this to be the answer.
  required final String? after,

  /// Whether someone was in.
  required final bool isSigned,

  /// Whether that someone works at the gate.
  required final bool isOfTheGate,

  /// What made it safe to ask again.
  required final String? key,

  /// What the line gave to whoever got to the end of it.
  required final String? pass,

  /// What was filled in, when the question was a form.
  required final Map<String, String> form,

  /// What was sent, when it was JSON.
  required final Object? json,
  required final int status,

  /// Null when there was nothing to say.
  required final String? contentType,

  /// The JSON, or the text as it came if it was not one.
  required final Object? body,
}) {
  /// All of them, from test/fixtures/.
  static final List<Recording> all = [
    for (final file in Directory('test/fixtures').listSync().whereType<File>())
      _read(file),
  ];

  static Recording named(String name) => all.singleWhere(
    (one) => one.name == name,
    orElse: () => throw StateError('There is no recording of $name'),
  );

  static Recording _read(File file) {
    final name = file.uri.pathSegments.last.replaceFirst('.json', '');
    if (jsonDecode(file.readAsStringSync())
        case {
              'request': final String request,
              'status': final int status,
              'contentType': final String? contentType,
              'body': final Object? body,
            } &&
            final Map<String, Object?> recording) {
      final [method, address] = request.split(' ');
      return Recording(
        name: name,
        method: method,
        address: Uri.parse(address),
        after: _textOf(recording['after']),
        isSigned: recording['signed'] == true,
        isOfTheGate: recording['role'] == 'gate',
        key: _textOf(recording['key']),
        pass: _textOf(recording['pass']),
        form: switch (recording['form']) {
          final Map<String, Object?> form => form.cast(),
          _ => const {},
        },
        json: recording['json'],
        status: status,
        contentType: contentType,
        body: body,
      );
    }
    throw FormatException('$name is not a recording');
  }

  static String? _textOf(Object? value) => value is String ? value : null;

  String get text => switch (body) {
    null => '',
    final String text => text,
    {
          'access_token': final Map<String, Object?> access,
          'id_token': final Map<String, Object?> id,
        } &&
        final Map<String, Object?> login =>
      jsonEncode({
        ...login,
        'access_token': FakeKeycloak.tokenOf(access),
        'id_token': FakeKeycloak.tokenOf(id),
      }),
    final json => jsonEncode(json),
  };

  bool isOf(http.BaseRequest request) {
    final token = request.headers[HttpHeaders.authorizationHeader];
    return request.method == method &&
        request.url.path == address.path &&
        mapEquals(request.url.queryParameters, address.queryParameters) &&
        (token != null) == isSigned &&
        TokenApiModel(token ?? '').roles.contains('gate') == isOfTheGate &&
        request.headers['Idempotency-Key'] == key &&
        request.headers['X-Queue-Pass'] == pass &&
        _hasTheBodyOf(request);
  }

  bool _hasTheBodyOf(http.BaseRequest request) {
    final sent = request is http.Request ? request.body : '';
    if (json != null) return sent == jsonEncode(json);
    return mapEquals(
      sent.isEmpty ? const {} : Uri.splitQueryString(sent),
      form,
    );
  }
}

/// Answers what the real API answered to the same request, at that point of the
/// story.
class RecordedHttpClient extends http.BaseClient {
  final _told = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    int since(Recording one) => _told.indexOf(one.after ?? '');
    final possible = [
      for (final one in Recording.all)
        if (one.isOf(request) && (one.after == null || since(one) >= 0)) one,
    ]..sort((a, b) => since(b).compareTo(since(a)));
    // What happened last is what counts.
    final recording =
        possible.firstOrNull ??
        (throw StateError(
          'Nobody asked the API for ${request.method} ${request.url}: add it '
          'to scripts/record-mobile-fixtures.mjs',
        ));
    if (!_told.contains(recording.name)) _told.add(recording.name);
    return http.StreamedResponse(
      Stream.value(utf8.encode(recording.text)),
      recording.status,
      request: request,
      headers: {HttpHeaders.contentTypeHeader: ?recording.contentType},
    );
  }
}
