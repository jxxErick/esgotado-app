import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// What the real API said to one request, kept by
/// `scripts/record-mobile-fixtures.mjs`.
class Recording({
  required final String name,
  required final String method,
  required final Uri address,
  required final int status,
  required final String contentType,
  required final Object? body,
}) {
  /// All of them, from test/fixtures/.
  static final List<Recording> all = [
    for (final file in Directory('test/fixtures').listSync().whereType<File>())
      _read(file),
  ];

  static Recording _read(File file) {
    final name = file.uri.pathSegments.last;
    if (jsonDecode(file.readAsStringSync()) case {
      'request': final String request,
      'status': final int status,
      'contentType': final String contentType,
      'body': final Object? body,
    }) {
      final [method, address] = request.split(' ');
      return Recording(
        name: name,
        method: method,
        address: Uri.parse(address),
        status: status,
        contentType: contentType,
        body: body,
      );
    }
    throw FormatException('$name is not a recording');
  }

  bool isOf(http.BaseRequest request) =>
      request.method == method &&
      request.url.path == address.path &&
      _sorted(request.url) == _sorted(address);

  static String _sorted(Uri url) =>
      '${url.queryParameters.entries.map((one) => '$one').toList()..sort()}';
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
      Stream.value(utf8.encode(jsonEncode(recording.body))),
      recording.status,
      request: request,
      headers: {HttpHeaders.contentTypeHeader: recording.contentType},
    );
  }
}
