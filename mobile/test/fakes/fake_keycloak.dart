import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:soldout/data/services/login_page_service.dart';

/// A Keycloak with one account. It remembers what it gave and to whom it said
/// goodbye, and the internet in between may fall.
class FakeKeycloak() extends http.BaseClient {
  static const LoginCode code = (
    code: 'the-code',
    verifier: 'the-verifier',
    nonce: 'the-nonce',
  );

  /// Everything it was asked, as `renew refresh-1`.
  final asked = <String>[];

  /// Who the account says that the person is.
  Map<String, Object?> claims = {
    'preferred_username': 'ana',
    'name': 'Ana Souza',
    'email': 'ana@example.com',
  };

  /// What the account does besides buying. With no role at all its token says
  /// nothing, and is only a name.
  List<String> roles = const [];

  /// What to answer in place of a login.
  http.Response? refusal;

  /// Holds the next answers until it completes.
  Future<void>? delay;
  bool isUnreachable = false;

  final _over = <String>{};
  var _given = 0;

  /// Somebody else ended the login: the account was closed, or left idle.
  void endEveryLogin() =>
      _over.addAll([for (var i = 1; i <= _given; i++) 'refresh-$i']);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final form = Uri.splitQueryString(await request.finalize().bytesToString());
    final answer = _answerTo(request.url.pathSegments.last, form);
    await delay;
    if (isUnreachable) throw http.ClientException('No network');
    return http.StreamedResponse(
      Stream.value(answer.bodyBytes),
      answer.statusCode,
      request: request,
    );
  }

  http.Response _answerTo(String path, Map<String, String> form) {
    switch ((path, form)) {
      case ('token', {'grant_type': 'authorization_code', 'code': final code}):
        asked.add('exchange $code');
        return refusal ?? _login({'nonce': FakeKeycloak.code.nonce});
      case ('token', {'refresh_token': final token}):
        asked.add('renew $token');
        return refusal ??
            (_over.contains(token)
                ? http.Response('{"error":"invalid_grant"}', 400)
                : _login(const {}));
      case ('logout', {'refresh_token': final token}):
        asked.add('end $token');
        _over.add(token);
        return http.Response('', 204);
    }
    throw StateError('Keycloak has no $path for $form');
  }

  http.Response _login(Map<String, Object?> more) {
    final number = ++_given;
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'access_token': roles.isEmpty
              ? 'access-$number'
              : tokenOf({
                  'realm_access': {'roles': roles},
                }),
          'expires_in': 900,
          'refresh_token': 'refresh-$number',
          'id_token': tokenOf({...claims, ...more}),
        }),
      ),
      200,
    );
  }

  /// Three parts, and only the one in the middle says something.
  static String tokenOf(Map<String, Object?> claims) => [
    for (final part in ['{}', jsonEncode(claims), 'signature'])
      base64Url.encode(utf8.encode(part)).replaceAll('=', ''),
  ].join('.');
}
