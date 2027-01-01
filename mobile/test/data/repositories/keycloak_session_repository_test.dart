import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:soldout/data/repositories/keycloak_session_repository.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/vault_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';

import '../../fakes/fake_keycloak.dart';
import '../../fakes/fake_login_page_service.dart';

void main() {
  const ana = Session(name: 'Ana Souza', email: 'ana@example.com');
  const vault = VaultService();
  late FakeKeycloak keycloak;
  late FakeLoginPageService page;
  late DateTime now;
  late KeycloakSessionRepository sessions;

  /// The app as it opens, with whatever the safe has.
  Future<KeycloakSessionRepository> openTheApp({
    VaultService vault = vault,
  }) async {
    final sessions = KeycloakSessionRepository(
      page: page,
      api: LoginApiService(
        http: keycloak,
        siteUrl: Uri.https('esgotado.invalid'),
      ),
      vault: vault,
      clock: ServerClock(),
    );
    await sessions.restore();
    return sessions;
  }

  /// With the time of the test in every clock.
  void testInTime(String name, Future<void> Function() body) =>
      test(name, () => withClock(Clock(() => now), body));

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    keycloak = FakeKeycloak();
    page = FakeLoginPageService();
    now = DateTime.utc(2027, 1, 16, 20);

    final log = <String>[];
    final records = Logger.root.onRecord.listen((it) => log.add('$it'));
    addTearDown(() async {
      await records.cancel();
      // Whatever the test was about, nothing of the person goes to the log.
      expect(
        log.join('\n'),
        isNot(
          matches(
            RegExp('ana|souza|access-|refresh-|the-', caseSensitive: false),
          ),
        ),
      );
    });
    sessions = await openTheApp();
  });

  Future<Object?> whatIsInTheSafe() async =>
      jsonDecode(await vault.read('login') ?? 'null');

  Object? outcomeOf(Result<Object?> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => failure.runtimeType,
  };

  group('signing in', () {
    testInTime('knows who came in', () async {
      expect(sessions.session.value, isNull);

      expect(outcomeOf(await sessions.signIn(.signIn)), isTrue);

      expect(sessions.session.value, ana);
      expect(page.opened, [SignInPage.signIn]);
      expect(keycloak.asked, ['exchange the-code']);
    });

    testInTime('may start by making the account', () async {
      await sessions.signIn(.createAccount);

      expect(page.opened, [SignInPage.createAccount]);
      expect(sessions.session.value, ana);
    });

    testInTime('an account with no name goes by its login', () async {
      keycloak.claims = {'preferred_username': 'ana'};

      await sessions.signIn(.signIn);

      expect(sessions.session.value, const Session(name: 'ana'));
    });

    testInTime('tells who reads the tickets at the gate', () async {
      keycloak.roles = ['default-roles-soldout', 'gate'];

      await sessions.signIn(.signIn);

      expect(sessions.session.value, ana.copyWith(worksAtGate: true));
    });

    testInTime('whoever sells the tickets does not read them', () async {
      keycloak.roles = ['default-roles-soldout', 'organizer', 'admin'];

      await sessions.signIn(.signIn);

      expect(sessions.session.value, ana);
    });

    testInTime('may be given up on the way', () async {
      page.answer = const Ok(null);

      expect(outcomeOf(await sessions.signIn(.signIn)), isFalse);

      expect(sessions.session.value, isNull);
      expect(keycloak.asked, isEmpty);
    });

    testInTime('says when the page did not open', () async {
      page.answer = const Failed(SignInFailure());

      expect(outcomeOf(await sessions.signIn(.signIn)), SignInFailure);
    });

    testInTime('says when the internet falls at the last step', () async {
      keycloak.isUnreachable = true;

      expect(outcomeOf(await sessions.signIn(.signIn)), OfflineFailure);

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('does not take the answer to another request', () async {
      page.answer = const Ok((
        code: 'the-code',
        verifier: 'the-verifier',
        nonce: 'another',
      ));

      expect(outcomeOf(await sessions.signIn(.signIn)), SignInFailure);

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('a code that came too late is only a new try', () async {
      keycloak.refusal = http.Response('{"error":"invalid_grant"}', 400);

      expect(outcomeOf(await sessions.signIn(.signIn)), SignInFailure);
    });
  });

  group('the token', () {
    testInTime('is not for who is out', () async {
      expect(outcomeOf(await sessions.freshToken()), SessionEndedFailure);
      expect(keycloak.asked, isEmpty);
    });

    testInTime('serves while it has time to arrive', () async {
      await sessions.signIn(.signIn);

      now = now.add(const Duration(minutes: 13, seconds: 59));
      expect(outcomeOf(await sessions.freshToken()), 'access-1');

      now = now.add(const Duration(seconds: 1));
      expect(outcomeOf(await sessions.freshToken()), 'access-2');
      expect(keycloak.asked, ['exchange the-code', 'renew refresh-1']);
    });

    testInTime('is changed for another when the server refuses it', () async {
      await sessions.signIn(.signIn);

      expect(
        outcomeOf(await sessions.freshToken(refused: 'access-1')),
        'access-2',
      );
      // Another request, refused with the same one, comes after.
      expect(
        outcomeOf(await sessions.freshToken(refused: 'access-1')),
        'access-2',
      );
      expect(keycloak.asked, ['exchange the-code', 'renew refresh-1']);
    });

    testInTime('is renewed once, no matter how many ask for it', () async {
      await sessions.signIn(.signIn);
      now = now.add(const Duration(hours: 1));

      final tokens = await Future.wait([
        for (var i = 0; i < 5; i++) sessions.freshToken(),
      ]);

      expect(tokens.map(outcomeOf), everyElement('access-2'));
      expect(keycloak.asked, ['exchange the-code', 'renew refresh-1']);

      // And the next time, from the last one that was given.
      now = now.add(const Duration(hours: 1));
      expect(outcomeOf(await sessions.freshToken()), 'access-3');
      expect(keycloak.asked.last, 'renew refresh-2');
    });

    testInTime('with no internet there is none, and nobody is out', () async {
      await sessions.signIn(.signIn);
      now = now.add(const Duration(hours: 1));
      keycloak.isUnreachable = true;

      expect(outcomeOf(await sessions.freshToken()), OfflineFailure);
      expect(sessions.session.value, ana);

      keycloak.isUnreachable = false;
      expect(outcomeOf(await sessions.freshToken()), 'access-3');
    });

    testInTime('nor does a Keycloak in trouble put anyone out', () async {
      await sessions.signIn(.signIn);
      now = now.add(const Duration(hours: 1));

      for (final trouble in [
        http.Response('Bad Gateway', 502),
        http.Response('{"error":"unknown_error"}', 500),
        http.Response('{"error":"invalid_client"}', 401),
      ]) {
        keycloak.refusal = trouble;
        expect(outcomeOf(await sessions.freshToken()), ServerFailure);
      }

      expect(sessions.session.value, ana);
      expect(await whatIsInTheSafe(), isNotNull);
    });

    testInTime('asked for again tells of a role that is gone', () async {
      keycloak.roles = const ['customer', 'gate'];
      await sessions.signIn(.signIn);
      expect(sessions.session.value?.worksAtGate, isTrue);
      keycloak.roles = const ['customer'];

      await sessions.renew();

      expect(sessions.session.value, ana);
      expect(keycloak.asked, ['exchange the-code', 'renew refresh-1']);
    });

    testInTime('of a login that is over, puts the person out', () async {
      await sessions.signIn(.signIn);
      now = now.add(const Duration(hours: 1));
      keycloak.endEveryLogin();

      expect(outcomeOf(await sessions.freshToken()), SessionEndedFailure);

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
      expect(outcomeOf(await sessions.freshToken()), SessionEndedFailure);
      expect(keycloak.asked, ['exchange the-code', 'renew refresh-1']);
    });
  });

  group('the next day', () {
    setUp(() => withClock(Clock(() => now), () => sessions.signIn(.signIn)));

    testInTime('the person is still in, and the 30 days start over', () async {
      now = now.add(const Duration(days: 1));

      final nextDay = await openTheApp();

      expect(nextDay.session.value, ana);
      await pumpEventQueue();
      expect(keycloak.asked.last, 'renew refresh-1');
      expect(
        await whatIsInTheSafe(),
        containsPair('refreshToken', 'refresh-2'),
      );
      expect(outcomeOf(await nextDay.freshToken()), 'access-2');
      expect(page.opened, hasLength(1));
    });

    testInTime('even with no internet', () async {
      keycloak.isUnreachable = true;

      final nextDay = await openTheApp();
      await pumpEventQueue();

      expect(nextDay.session.value, ana);
      expect(
        await whatIsInTheSafe(),
        containsPair('refreshToken', 'refresh-1'),
      );
    });

    testInTime('with the name that the account has now', () async {
      keycloak.claims['name'] = 'Ana Lima';

      final nextDay = await openTheApp();
      expect(nextDay.session.value, ana);
      await pumpEventQueue();

      expect(nextDay.session.value?.name, 'Ana Lima');
    });

    testInTime('who worked at the gate still does, with no internet', () async {
      keycloak.roles = ['gate'];
      await sessions.signIn(.signIn);
      keycloak.isUnreachable = true;

      final nextDay = await openTheApp();

      expect(nextDay.session.value?.worksAtGate, isTrue);
    });

    testInTime('the one who was taken from there does not', () async {
      keycloak.roles = ['gate'];
      await sessions.signIn(.signIn);
      keycloak.roles = ['default-roles-soldout'];

      final nextDay = await openTheApp();
      await pumpEventQueue();

      expect(nextDay.session.value, ana);
    });

    testInTime('a login from before there was a gate is still one', () async {
      await vault.write(
        'login',
        jsonEncode({
          'refreshToken': 'refresh-1',
          'name': 'Ana Souza',
          'email': 'ana@example.com',
        }),
      );
      keycloak.isUnreachable = true;

      expect((await openTheApp()).session.value, ana);
    });

    testInTime('is told if the login is over', () async {
      keycloak.endEveryLogin();

      final nextDay = await openTheApp();
      await pumpEventQueue();

      expect(nextDay.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('what opens the API was never in the safe', () async {
      expect(await vault.read('login'), isNot(contains('access-')));
    });

    for (final (what, junk) in [
      ('of another version', '{"token":"refresh-1"}'),
      ('that is not even JSON', 'refresh-1'),
    ]) {
      testInTime('a login $what is none', () async {
        await vault.write('login', junk);

        final nextDay = await openTheApp();

        expect(nextDay.session.value, isNull);
      });
    }
  });

  group('signing out', () {
    setUp(() => withClock(Clock(() => now), () => sessions.signIn(.signIn)));

    testInTime('leaves nothing on the phone, nor on the server', () async {
      await sessions.signOut();
      await pumpEventQueue();

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
      expect(keycloak.asked.last, 'end refresh-1');
      expect(outcomeOf(await sessions.freshToken()), SessionEndedFailure);
      expect((await openTheApp()).session.value, isNull);
    });

    testInTime('does not wait for the server', () async {
      keycloak
        ..delay = Completer<void>().future
        ..isUnreachable = true;

      await sessions.signOut();

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('works with no internet', () async {
      keycloak.isUnreachable = true;

      await sessions.signOut();
      await pumpEventQueue();

      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('is for good, even with a renewal on the way', () async {
      now = now.add(const Duration(hours: 1));
      final answer = Completer<void>();
      keycloak.delay = answer.future;
      final token = sessions.freshToken();

      await sessions.signOut();
      answer.complete();

      expect(outcomeOf(await token), SessionEndedFailure);
      await pumpEventQueue();
      expect(sessions.session.value, isNull);
      expect(await whatIsInTheSafe(), isNull);
    });

    testInTime('whoever comes in next does not wait for who left', () async {
      now = now.add(const Duration(hours: 1));
      keycloak.delay = Completer<void>().future;
      unawaited(sessions.freshToken());
      await sessions.signOut();

      keycloak.delay = null;
      keycloak.claims['name'] = 'Bia Lima';
      await sessions.signIn(.signIn);
      now = now.add(const Duration(hours: 1));

      expect(outcomeOf(await sessions.freshToken()), 'access-4');
      expect(sessions.session.value?.name, 'Bia Lima');
    });

    testInTime('twice is the same as once', () async {
      await sessions.signOut();
      await sessions.signOut();
      await pumpEventQueue();

      expect(keycloak.asked.where((it) => it.startsWith('end')), hasLength(1));
    });
  });

  group('when Android closes the app behind the page', () {
    testInTime('the login goes on when it opens again', () async {
      page.late = const Ok(FakeKeycloak.code);

      final again = await openTheApp();
      await pumpEventQueue();

      expect(again.session.value, ana);
      expect(page.opened, isEmpty);
    });

    testInTime('and a login that did not work is no news', () async {
      page.late = const Failed(SignInFailure());

      final again = await openTheApp();
      await pumpEventQueue();

      expect(again.session.value, isNull);
    });
  });

  group('with a safe that does not work', () {
    testInTime('the login lasts until the app closes', () async {
      final broken = await openTheApp(vault: const _BrokenVault());

      await broken.signIn(.signIn);
      expect(broken.session.value, ana);
      expect(outcomeOf(await broken.freshToken()), 'access-1');

      await broken.signOut();
      expect(broken.session.value, isNull);
    });
  });
}

/// It happens: some phones lose the key of their own safe.
class const _BrokenVault() implements VaultService {
  static Never _fail() => throw PlatformException(code: 'KeyStoreException');

  @override
  Future<String?> read(String name) async => _fail();

  @override
  Future<void> write(String name, String secret) async => _fail();

  @override
  Future<void> erase(String name) async => _fail();

  @override
  Future<void> eraseAll() async => _fail();
}
