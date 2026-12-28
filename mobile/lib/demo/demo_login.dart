import 'dart:convert';

import 'package:soldout/data/services/login_page_service.dart';

/// The only account of the demo. It has no password, and never ends.
abstract final class DemoLogin {
  static const LoginCode code = (
    code: 'demo-code',
    verifier: 'demo-verifier',
    nonce: 'demo-nonce',
  );

  static const refreshToken = 'demo-refresh-token';
  static const email = 'cliente@example.com';

  /// How Keycloak answers to who comes in. To a renewal it says the same, but
  /// for the nonce.
  static Map<String, Object?> toJson({required bool isRenewal}) => {
    'access_token': 'demo-access-token',
    'expires_in': 900,
    'refresh_expires_in': 2592000,
    'refresh_token': refreshToken,
    'token_type': 'Bearer',
    'id_token': _token({
      if (!isRenewal) 'nonce': code.nonce,
      'name': 'Clara Cliente',
      'preferred_username': 'cliente',
      'email': email,
    }),
    'not-before-policy': 0,
    'session_state': 'demo-session',
    'scope': 'openid offline_access email profile',
  };

  static String _token(Map<String, Object?> claims) => [
    for (final part in [
      {'alg': 'none'},
      claims,
      'demo',
    ])
      base64Url.encode(utf8.encode(jsonEncode(part))).replaceAll('=', ''),
  ].join('.');
}
