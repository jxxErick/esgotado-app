import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/network.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/data/services/login_page_service.dart';

import 'support/on_the_phone.dart';
import 'support/pretend_keycloak.dart';

/// The page of the login opens over the app, and what it gives comes back.
///
/// Not on Android. There the way back belongs to the real app, and the journeys
/// run with the demo. It is seen by hand, with the real Keycloak.
void loginOnIphone() => testWidgets(
  'the login page opens on the iPhone, and comes back to the app',
  skip: !Platform.isIOS,
  (tester) async {
    await cleanPhone();
    final keycloak = await PretendKeycloak.open();
    addTearDown(keycloak.close);
    final config = AppConfig(site: 'http://localhost:${keycloak.port}');
    await startApp(
      config,
      network: openNetwork(),
      loginPage: LoginPageService(siteUrl: config.siteUrl),
    );

    await touch(tester, find.text('Conta'));
    await touch(tester, find.text('Entrar'));
    await keycloak.hasBeenSeen.timeout(const Duration(minutes: 5));
    // It was asked for, and is still to be drawn.
    await Future<void>.delayed(PretendKeycloak.timeToLook ~/ 2);
    await photo('login');

    await waitFor(find.text(PretendKeycloak.email));
    await photo('login-de-volta');
    expect(find.text('Sair deste aparelho'), findsOneWidget);
  },
  timeout: const Timeout(Duration(minutes: 10)),
);
