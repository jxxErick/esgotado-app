import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

void main() {
  const channel = MethodChannel('crossingthestreams.io/flutter_appauth');
  const answer = {
    'authorizationCode': 'the-code',
    'codeVerifier': 'the-verifier',
    'nonce': 'the-nonce',
  };
  const code = (code: 'the-code', verifier: 'the-verifier', nonce: 'the-nonce');
  final page = LoginPageService(siteUrl: Uri.parse('http://localhost:8040'));
  late List<MethodCall> asked;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    asked = [];
  });

  /// The half of the login that lives in the phone, and opens the browser.
  void phone(Object? Function() answer) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(channel, (call) async {
            asked.add(call);
            return answer();
          });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  PlatformException trouble({required bool isGivenUp}) => PlatformException(
    code: 'authorize_failed',
    message: 'Failed to authorize',
    details: {'user_did_cancel': '$isGivenUp', 'error': 'invalid_scope'},
  );

  Object? outcomeOf(Result<Object?> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => failure.runtimeType,
  };

  test('opens the login of the site, and brings back the code', () async {
    phone(() => answer);

    expect(outcomeOf(await page.open(.signIn)), code);

    final MethodCall(:method, :arguments) = asked.single;
    expect(method, 'authorize');
    arguments as Map;
    expect(arguments['clientId'], 'soldout-mobile');
    expect(arguments['redirectUrl'], 'br.dev.erick.soldout:/login');
    expect(arguments['serviceConfiguration'], {
      'authorizationEndpoint': 'http://localhost:8040/auth/realms/soldout/protocol/openid-connect/auth',
      'tokenEndpoint': 'http://localhost:8040/auth/realms/soldout/protocol/openid-connect/token',
      'endSessionEndpoint': null,
    });
    expect(arguments['scopes'], ['openid', 'offline_access']);
  });

  for (final (door, prompt) in [
    (SignInPage.signIn, 'login'),
    (SignInPage.createAccount, 'create'),
  ]) {
    test('to ${door.name}, asks for the $prompt page', () async {
      phone(() => answer);

      await page.open(door);

      expect((asked.single.arguments as Map)['promptValues'], [prompt]);
    });
  }

  test('closing the page is no error', () async {
    phone(() => throw trouble(isGivenUp: true));

    expect(outcomeOf(await page.open(.signIn)), isNull);
  });

  for (final (what, phoneDoes) in <(String, Object? Function())>[
    ('Keycloak said no', () => throw trouble(isGivenUp: false)),
    (
      'there is no browser',
      () => throw PlatformException(code: 'no_browser_available'),
    ),
    ('half of the answer is missing', () => {'nonce': 'the-nonce'}),
  ]) {
    test('when $what, nobody comes in', () async {
      phone(phoneDoes);

      expect(outcomeOf(await page.open(.signIn)), SignInFailure);
    });
  }

  group('what came while the app was closed', () {
    setUp(() {
      final report = FlutterError.onError;
      // Of what breaks while the app comes to the front, Flutter only tells.
      FlutterError.onError = (details) => fail('${details.exception}');
      addTearDown(() => FlutterError.onError = report);
    });

    test('is there when it opens again', () async {
      phone(() => answer);

      expect(outcomeOf(await page.resume()), code);
      expect(asked.single.method, 'resumePendingAuthorization');
    });

    Future<void> comeToTheFront() async {
      await pumpEventQueue();
      const [AppLifecycleState.inactive, AppLifecycleState.resumed].forEach(
        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged,
      );
      await pumpEventQueue();
    }

    test('may take until the app is in front', () async {
      Object? here;
      phone(() => here);
      final late = page.resume();
      await pumpEventQueue();

      here = answer;
      await comeToTheFront();

      expect(outcomeOf(await late), code);
    });

    test('is nothing, most of the time', () async {
      phone(() => null);
      final late = page.resume();

      await comeToTheFront();
      expect(outcomeOf(await late), isNull);

      await comeToTheFront();
      expect(asked, hasLength(2));
    });

    test('may be somebody who gave up', () async {
      phone(() => throw trouble(isGivenUp: true));
      final late = page.resume();

      await comeToTheFront();

      expect(outcomeOf(await late), isNull);
    });
  });
}
