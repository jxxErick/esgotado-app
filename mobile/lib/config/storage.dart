import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/vault_service.dart';

/// Opens the database of the app, with a key that only the safe of this phone
/// has.
Future<AppDatabase> openStorage({
  VaultService vault = const VaultService(),
}) async {
  final folder = await getApplicationSupportDirectory();
  final file = File('${folder.path}/soldout.db');
  // On the iPhone the safe outlives the app. Whoever installs it again would
  // find the login of the last time still there.
  if (!file.existsSync()) await vault.eraseAll();
  return await AppDatabase.open(file, key: await _databaseKey(vault));
}

Future<String> _databaseKey(VaultService vault) async {
  const name = 'database-key';
  if (await vault.read(name) case final key?) return key;
  final key = _newKey();
  await vault.write(name, key);
  return key;
}

/// 32 bytes that nobody can guess, in hexadecimal.
String _newKey() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
