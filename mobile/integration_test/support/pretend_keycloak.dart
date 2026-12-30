import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:soldout/data/services/login_page_service.dart';

/// Plays the part of Keycloak on the phone itself. Its page has nothing to fill
/// in: it knocks until it is let in, and takes the same way back as the real
/// one.
class PretendKeycloak(final HttpServer _server) {
  this {
    _server.listen((request) async {
      await _answer(request);
      await request.response.close();
    });
  }

  static const email = 'ana@example.com';

  static const _knock = '/bater';
  static const _door = '/entrar';

  /// One every half a second. A page that has knocked this much is drawn, and
  /// the window of the system has stopped moving.
  static const _enoughKnocks = 8;

  static Future<PretendKeycloak> open() async =>
      PretendKeycloak(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final _isOnScreen = Completer<void>();
  Map<String, String> _asked = const {};
  var _knocks = 0;
  var _isOpen = false;

  int get port => _server.port;

  /// The page is there to be looked at, and stays until [letIn].
  Future<void> get isOnScreen => _isOnScreen.future;

  void letIn() => _isOpen = true;

  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final HttpRequest(:response, :uri) = request;
    switch (uri.path) {
      case '${LoginPageService.path}/auth':
        _asked = uri.queryParameters;
        response.headers.contentType = .html;
        response.write(_page);
      case _knock:
        if (++_knocks == _enoughKnocks) _isOnScreen.complete();
        response.statusCode = _isOpen ? HttpStatus.ok : HttpStatus.accepted;
      case _door:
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

  static const _page =
      '''
<!doctype html>
<html lang="pt-BR">
  <meta name="viewport" content="width=device-width">
  <title>Entrar</title>
  <body style="font: 20px system-ui; margin: 24px; background: #f3f2ed">
    <h1>Página de mentira</h1>
    <p>Ela faz o papel do Keycloak e volta sozinha para o app.</p>
    <script>
      const knock = async () => {
        const { status } = await fetch('$_knock');
        if (status === ${HttpStatus.ok}) location = '$_door';
        else setTimeout(knock, 500);
      };
      knock();
    </script>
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
