import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:soldout/data/services/http/access_token_source.dart';

/// Signs every request with the token of who is in, if there is someone. When
/// the server refuses the token, tries once more with another.
class AuthenticatedClient({
  required final AccessTokenSource _tokens,
  required final http.Client _inner,
}) extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().toBytes();
    final token = await _tokens.freshToken();
    final answer = await _inner.send(_signed(request, body, token));
    if (token == null || answer.statusCode != HttpStatus.unauthorized) {
      return answer;
    }
    final other = await _tokens.freshToken(refused: token);
    if (other == token) return answer;
    await answer.stream.drain<void>();
    return await _inner.send(_signed(request, body, other));
  }

  /// A request can only be sent once, so each try has its own.
  static http.Request _signed(
    http.BaseRequest request,
    Uint8List body,
    String? token,
  ) =>
      http.AbortableRequest(
          request.method,
          request.url,
          abortTrigger: switch (request) {
            http.Abortable(:final abortTrigger) => abortTrigger,
            _ => null,
          },
        )
        ..headers.addAll({
          ...request.headers,
          if (token != null) 'authorization': 'Bearer $token',
        })
        ..followRedirects = request.followRedirects
        ..bodyBytes = body;

  @override
  void close() => _inner.close();
}
