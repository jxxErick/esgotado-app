import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:logging/logging.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

/// What the page gives to who comes in. The code is worth one login, and only
/// to who has the verifier too.
typedef LoginCode = ({String code, String verifier, String nonce});

/// The page of the login, in the browser of the phone. The password is typed
/// there, and the app never sees it.
class const LoginPageService({required final Uri _siteUrl}) {
  /// How Keycloak knows the app (infra/keycloak/realm-soldout.json).
  static const clientId = 'soldout-mobile';
  static const returnAddress = 'br.dev.erick.soldout:/login';

  /// Where the addresses of the login are, on the site.
  static const path = '/auth/realms/soldout/protocol/openid-connect';

  static const _browser = FlutterAppAuth();
  static final _log = Logger('LoginPageService');

  /// Null when the person closes the page.
  Future<Result<LoginCode?>> open(SignInPage page) => _codeOf(
    _browser.authorize(
      AuthorizationRequest(
        clientId,
        returnAddress,
        serviceConfiguration: AuthorizationServiceConfiguration(
          authorizationEndpoint: '${_siteUrl.resolve('$path/auth')}',
          tokenEndpoint: '${_siteUrl.resolve('$path/token')}',
        ),
        scopes: const ['openid', 'offline_access'],
        promptValues: [
          switch (page) {
            // Whoever is on the site in the same browser would come in with
            // that account, with no chance to pick another.
            .signIn => 'login',
            .createAccount => 'create',
          },
        ],
        externalUserAgent: .ephemeralAsWebAuthenticationSession,
      ),
    ),
  );

  /// What the page gave when there was no app to receive it: with the browser
  /// in front, Android may have closed it. While the app opens again the answer
  /// may still be on its way, but never after the app is back in front.
  Future<Result<LoginCode?>> resume() async {
    final answer = await _late();
    if (answer case Ok(value: null)) {
      await _toTheFront();
      return await _late();
    }
    return answer;
  }

  static Future<Result<LoginCode?>> _late() =>
      _codeOf(_browser.resumePendingAuthorization().then(_answerIn));

  static Future<void> _toTheFront() {
    final inFront = Completer<void>();
    final listener = AppLifecycleListener(onResume: inFront.complete);
    return inFront.future.whenComplete(listener.dispose);
  }

  static AuthorizationResponse? _answerIn(AuthorizationResumeResponse? late) =>
      switch (late) {
        AuthorizationResumeResponseAuthorize(:final response) => response,
        AuthorizationResumeResponseToken() || null => null,
      };

  static Future<Result<LoginCode?>> _codeOf(
    Future<AuthorizationResponse?> answer,
  ) async {
    try {
      return switch (await answer) {
        AuthorizationResponse(
          authorizationCode: final code?,
          codeVerifier: final verifier?,
          nonce: final nonce?,
        ) =>
          Ok((code: code, verifier: verifier, nonce: nonce)),
        AuthorizationResponse() => const Failed(SignInFailure()),
        null => const Ok(null),
      };
    } on FlutterAppAuthUserCancelledException {
      return const Ok(null);
    } on PlatformException catch (error) {
      _log.warning('The login page did not work: ${error.message}');
      return const Failed(SignInFailure());
    }
  }
}
