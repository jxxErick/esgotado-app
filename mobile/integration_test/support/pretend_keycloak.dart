import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:soldout/data/services/login_page_service.dart';

/// Plays the part of Keycloak on the phone itself. Its page lets in whoever
/// comes, after the time to look at it, by the same way back as the real one.
class PretendKeycloak(final HttpServer _server) {
  this {
    _server.listen((request) async {
      await _answer(request);
      await request.response.close();
    });
  }

  static const email = 'ana@example.com';

  /// How long the page stays before it lets anybody in. After ten seconds with
  /// no touch, a browser may not let it open the app by itself.
  static const timeToLook = Duration(seconds: 8);
  static const _doorbell = '/entrar';

  static Future<PretendKeycloak> open() async =>
      PretendKeycloak(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final _seen = Completer<void>();
  Map<String, String> _asked = const {};

  int get port => _server.port;

  /// Somebody opened the page.
  Future<void> get hasBeenSeen => _seen.future;

  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final HttpRequest(:response, :uri) = request;
    switch (uri.path) {
      case '${LoginPageService.path}/auth':
        _asked = uri.queryParameters;
        response.headers.contentType = .html;
        response.write(_page);
        if (!_seen.isCompleted) _seen.complete();
      case _doorbell:
        await response.redirect(
          Uri.parse('${_asked['redirect_uri']}').replace(
            queryParameters: {'code': 'the-code', 'state': _asked['state']},
          ),
        );
      case '${LoginPageService.path}/token':
        final form = Uri.splitQueryString(await utf8.decodeStream(request));
        final isRight =
            form['code'] == 'the-code' &&
            (form['code_verifier'] ?? '').isNotEmpty;
        response
          ..statusCode = isRight ? HttpStatus.ok : HttpStatus.badRequest
          ..headers.contentType = .json
          ..write(jsonEncode(isRight ? _login : {'error': 'invalid_grant'}));
      default:
        response.statusCode = HttpStatus.notFound;
    }
  }

  static final _page =
      '''
<!doctype html>
<html lang="pt-BR">
  <meta name="viewport" content="width=device-width">
  <meta http-equiv="refresh" content="${timeToLook.inSeconds};url=$_doorbell">
  <title>Entrar</title>
  <body style="font: 20px system-ui; margin: 24px; background: #f3f2ed">
    <h1>Página de mentira</h1>
    <p>Ela faz o papel do Keycloak e volta sozinha para o app.</p>
  </body>
</html>
''';

  Map<String, Object?> get _login => {
    'access_token': 'an-access-token',
    'expires_in': 900,
    'refresh_token': 'a-refresh-token',
    'id_token': [
      {'alg': 'none'},
      {
        'nonce': _asked['nonce'],
        'preferred_username': 'ana',
        'name': 'Ana Souza',
        'email': email,
      },
      'signature',
    ].map((it) => base64Url.encode(utf8.encode(jsonEncode(it)))).join('.'),
  };
}
