import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'fake_keycloak.dart';

/// What the real API said to one request, kept by
/// `scripts/record-mobile-fixtures.mjs`.
class Recording({
  required final String name,
  required final String method,
  required final Uri address,

  /// What was filled in, when the question was a form.
  required final Map<String, String> form,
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

  static Recording _read(File file) {
    final name = file.uri.pathSegments.last;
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
        form: switch (recording['form']) {
          final Map<String, Object?> form => form.cast(),
          _ => const {},
        },
        status: status,
        contentType: contentType,
        body: body,
      );
    }
    throw FormatException('$name is not a recording');
  }

  String get text => switch (body) {
    null => '',
    final String text => text,
    {'id_token': final Map<String, Object?> claims} &&
        final Map<String, Object?> login =>
      jsonEncode({...login, 'id_token': FakeKeycloak.tokenOf(claims)}),
    final json => jsonEncode(json),
  };

  bool isOf(http.BaseRequest request) =>
      request.method == method &&
      request.url.path == address.path &&
      mapEquals(request.url.queryParameters, address.queryParameters) &&
      mapEquals(_formOf(request), form);

  static Map<String, String> _formOf(http.BaseRequest request) =>
      switch (request) {
        http.Request(:final body) when body.isNotEmpty => Uri.splitQueryString(
          body,
        ),
        _ => const {},
      };
}

/// Answers what the real API answered to the same request.
class RecordedHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final recording = Recording.all.firstWhere(
      (one) => one.isOf(request),
      orElse: () => throw StateError(
        'Nobody asked the API for ${request.method} ${request.url}: add it to '
        'scripts/record-mobile-fixtures.mjs',
      ),
    );
    return http.StreamedResponse(
      Stream.value(utf8.encode(recording.text)),
      recording.status,
      request: request,
      headers: {HttpHeaders.contentTypeHeader: ?recording.contentType},
    );
  }
}
