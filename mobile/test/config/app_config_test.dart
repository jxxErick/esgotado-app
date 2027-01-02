import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/app_config.dart';

void main() {
  group('accepts', () {
    for (final site in [
      'https://esgotado.com.br',
      'https://esgotado.com.br:8443',
      'http://localhost:8040',
      'http://localhost',
    ]) {
      test(site, () => expect('${AppConfig(site: site).siteUrl}', site));
    }
  });

  group('refuses', () {
    for (final (site, why) in [
      ('http://esgotado.com.br', 'the ticket would travel in the open'),
      ('http://192.168.0.10:8040', 'the Wi-Fi of the house is a network too'),
      ('http://10.0.2.2:8040', 'the token is issued for localhost'),
      ('http://127.0.0.1:8040', 'same machine, another issuer'),
      ('http://localhost.esgotado.com.br', 'only looks like localhost'),
      ('http://localhost@esgotado.com.br', 'localhost is the user here'),
      ('HTTP://ESGOTADO.COM.BR', 'shouting changes nothing'),
      ('ftp://localhost', 'not http at all'),
      ('localhost:8040', 'no scheme'),
      ('https://', 'no server'),
      ('', 'nothing'),
      ('https://esgotado.com.br/app', 'the path would be lost'),
      ('https://eu:senha@esgotado.com.br', 'no password in an address'),
    ]) {
      test('$site: $why', () {
        expect(() => AppConfig(site: site), throwsArgumentError);
      });
    }
  });

  test('talks to the computer on the cable unless told otherwise', () {
    final config = AppConfig.fromEnvironment();

    expect(config.siteUrl, Uri.parse('http://localhost:8040'));
    expect(config.isDemo, isFalse);
    expect(config.demoInternet, isNull);
    expect(config.demoCrowd, isNull);
    expect(config.hurryDemoLines, isNull);
    expect(config.demoBank, isNull);
  });

  test('says the version that goes to the stores', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();

    expect(pubspec, contains(startsWith('version: ${AppConfig.version}+')));
  });

  test('the demo points at an address that cannot exist', () {
    final config = AppConfig.demo();

    expect(config.isDemo, isTrue);
    expect(config.demoInternet?.value, isTrue);
    expect(config.demoCrowd?.value, isFalse);
    expect(config.hurryDemoLines, isNull);
    expect(config.siteUrl.host, endsWith('.invalid'));
  });
}
