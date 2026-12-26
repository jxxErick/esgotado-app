import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:soldout/data/services/http/access_token_source.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

/// Signs every request with the token of who is in. When the server refuses the
/// token, tries once more with another.
///
/// With no token to sign it, a request does not leave: the [Failure] that says
/// why is thrown in place of the answer.
class AuthenticatedClient({
  required final AccessTokenSource _tokens,
  required final http.Client _inner,
}) extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().toBytes();
    final token = await _token();
    final answer = await _inner.send(_signed(request, body, token));
    if (answer.statusCode != HttpStatus.unauthorized) return answer;
    await answer.stream.drain<void>();
    final other = await _token(refused: token);
    return await _inner.send(_signed(request, body, other));
  }

  Future<String> _token({String? refused}) async =>
      switch (await _tokens.freshToken(refused: refused)) {
        Ok(:final value) => value,
        Failed(:final failure) => throw failure,
      };

  /// A request can only be sent once, so each try has its own.
  static http.Request _signed(
    http.BaseRequest request,
    Uint8List body,
    String token,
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
          HttpHeaders.authorizationHeader: 'Bearer $token',
        })
        ..followRedirects = request.followRedirects
        ..bodyBytes = body;

  @override
  void close() => _inner.close();
}
