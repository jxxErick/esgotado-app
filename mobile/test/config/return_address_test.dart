import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/login_page_service.dart';

/// The way back from the login page is written in files that no compiler
/// compares: when they disagree, the person never comes back to the app.
void main() {
  const address = LoginPageService.returnAddress;

  test('Keycloak goes back to it, and to nowhere else', () {
    final file = File('../infra/keycloak/realm-soldout.json');
    final realm = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final clients = (realm['clients'] as List?)?.cast<Map<String, Object?>>();
    final app = clients?.firstWhere(
      (client) => client['clientId'] == LoginPageService.clientId,
    );

    expect(app?['redirectUris'], [address]);
  });

  group('Android', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('knows that the address is of the app', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      final scheme = Uri.parse(address).scheme;

      expect(gradle, contains('["appAuthRedirectScheme"] = "$scheme"\n'));
    });

    test('goes back to the window that opened the page', () {
      expect(manifest, isNot(contains('android:taskAffinity')));
    });

    test('wakes up nothing else until the answer is delivered', () {
      final back = manifest.split('RedirectUriReceiverActivity"').last;

      expect(
        back.trimLeft(),
        startsWith('android:theme="@style/BackFromLoginTheme"'),
      );
    });
  });
}
