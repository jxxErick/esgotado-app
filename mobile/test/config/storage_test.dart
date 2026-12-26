import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/storage.dart';
import 'package:soldout/data/repositories/database_settings_repository.dart';
import 'package:soldout/data/services/vault_service.dart';

import '../fakes/fake_phone.dart';

void main() {
  late Directory phone;

  setUp(() async => phone = await emptyPhone());

  /// One visit to the app: opens it, does something, and closes it.
  Future<T> visit<T>(
    Future<T> Function(DatabaseSettingsRepository settings) doing,
  ) async {
    final database = await openStorage();
    final result = await doing(DatabaseSettingsRepository(database: database));
    await database.close();
    return result;
  }

  Future<String?> keyInTheSafe() => const VaultService().read('database-key');

  test('the first time, makes a key that nobody can guess', () async {
    await visit((settings) => settings.city());
    final one = await keyInTheSafe();
    FlutterSecureStorage.setMockInitialValues({});
    await visit((settings) => settings.city());

    expect(one, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await keyInTheSafe(), isNot(one));
  });

  test('the next time, opens what was there', () async {
    await visit((settings) => settings.rememberCity('Recife'));

    expect(await visit((settings) => settings.city()), 'Recife');
  });

  group('the login of the last time', () {
    const vault = VaultService();

    test('goes away with the app, even if the safe stays', () async {
      // On the iPhone, who installs it again finds the safe as it was.
      await vault.write('login', 'of who was here before');

      await visit((settings) => settings.city());

      expect(await vault.read('login'), isNull);
    });

    test('is there the next time', () async {
      await visit((settings) => settings.city());
      await vault.write('login', 'of who is here');

      await visit((settings) => settings.city());

      expect(await vault.read('login'), 'of who is here');
    });

    test('survives a database that has to start over', () async {
      await visit((settings) => settings.city());
      await vault.write('login', 'of who is here');
      phone.listSync().whereType<File>().single.writeAsStringSync('Broken');

      await visit((settings) => settings.city());

      expect(await vault.read('login'), 'of who is here');
    });
  });

  test('a safe that lost the key starts over', () async {
    await visit((settings) => settings.rememberCity('Recife'));
    // As in a phone that got the files of another, without its safe.
    FlutterSecureStorage.setMockInitialValues({});

    expect(await visit((settings) => settings.city()), isEmpty);
    expect(phone.listSync(), hasLength(1));
  });
}
