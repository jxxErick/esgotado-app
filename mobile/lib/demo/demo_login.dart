import 'dart:convert';

import 'package:soldout/data/models/token_api_model.dart';
import 'package:soldout/data/services/login_page_service.dart';

/// The accounts of the demo. They have no password, and never end.
enum DemoLogin({
  required final String username,
  required final String fullName,
  required final List<String> roles,
}) {
  customer(username: 'cliente', fullName: 'Clara Cliente', roles: ['customer']),
  gate(
    username: 'portaria',
    fullName: 'Paula Portaria',
    roles: ['customer', 'gate'],
  );

  /// Who sent this token. One that says nothing is of whoever buys.
  static DemoLogin ofToken(String? authorization) =>
      TokenApiModel(authorization ?? '').roles.contains('gate')
      ? .gate
      : .customer;

  /// What a login page would give. Any other code is of whoever buys.
  static DemoLogin withCode(String? code) =>
      values.firstWhere((it) => it.code.code == code, orElse: () => .customer);

  static DemoLogin? withRefreshToken(String? token) =>
      values.where((it) => it.refreshToken == token).firstOrNull;

  LoginCode get code => (
    code: 'demo-code-$username',
    verifier: 'demo-verifier',
    nonce: 'demo-nonce',
  );

  String get refreshToken => 'demo-refresh-token-$username';
  String get email => '$username@example.com';

  /// How Keycloak answers to who comes in. To a renewal it says the same, but
  /// for the nonce.
  Map<String, Object?> toJson({required bool isRenewal}) => {
    'access_token': _token({
      'realm_access': {'roles': roles},
    }),
    'expires_in': 900,
    'refresh_expires_in': 2592000,
    'refresh_token': refreshToken,
    'token_type': 'Bearer',
    'id_token': _token({
      if (!isRenewal) 'nonce': code.nonce,
      'name': fullName,
      'preferred_username': username,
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
