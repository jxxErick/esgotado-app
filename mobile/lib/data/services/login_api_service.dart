import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:json_annotation/json_annotation.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/models/login_api_model.dart';
import 'package:soldout/data/services/http/deadline_client.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

/// What the app and Keycloak say to each other with no page in between. It is
/// asked in forms, and has its own way of saying no.
class const LoginApiService({
  required final http.Client _http,
  required final Uri _siteUrl,
}) {
  static final _log = Logger('LoginApiService');

  /// Trades what the page gave for the login.
  Future<Result<LoginApiModel>> exchange(LoginCode code) => _ask({
    'grant_type': 'authorization_code',
    'code': code.code,
    'code_verifier': code.verifier,
    'redirect_uri': LoginPageService.returnAddress,
  });

  Future<Result<LoginApiModel>> renew(String refreshToken) =>
      _ask({'grant_type': 'refresh_token', 'refresh_token': refreshToken});

  /// Asks the server to forget the login. With no answer it forgets anyway, in
  /// 30 days without use.
  Future<void> end(String refreshToken) async {
    try {
      await _send('logout', {'refresh_token': refreshToken});
    } on Exception catch (error) {
      if (!isNetworkError(error)) rethrow;
      _log.info('The server was not told that the login is over');
    }
  }

  /// [SessionEndedFailure] is Keycloak saying that what it was given is worth
  /// nothing anymore. Any other trouble says nothing about the login.
  Future<Result<LoginApiModel>> _ask(Map<String, String> form) async {
    final http.Response answer;
    try {
      answer = await _send('token', form);
    } on Exception catch (error) {
      if (!isNetworkError(error)) rethrow;
      return const Failed(OfflineFailure());
    }
    try {
      switch (jsonDecode(utf8.decode(answer.bodyBytes))) {
        case final Map<String, Object?> json
            when answer.statusCode == HttpStatus.ok:
          return Ok(.fromJson(json));
        case {'error': 'invalid_grant'}:
          return const Failed(SessionEndedFailure());
      }
      _log.severe('The login was refused with ${answer.statusCode}');
    } on FormatException {
      _log.severe('The login answered ${answer.statusCode}, and not in JSON');
    } on CheckedFromJsonException catch (error) {
      _log.severe('The login has a bad ${error.key}');
    }
    return Failed(
      ServerFailure(
        status: answer.statusCode,
        type: 'about:blank',
        title: 'Login indisponível',
        detail: 'O login está fora do ar agora. Tente de novo em instantes.',
      ),
    );
  }

  Future<http.Response> _send(String end, Map<String, String> form) async {
    final request =
        http.Request('POST', _siteUrl.resolve('${LoginPageService.path}/$end'))
          ..followRedirects = false
          ..bodyFields = {'client_id': LoginPageService.clientId, ...form};
    return await http.Response.fromStream(await _http.send(request));
  }
}
