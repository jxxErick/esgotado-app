import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The safe of the phone, for what may never leave it.
class const VaultService({
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      // Open since the first time the phone was unlocked, for what runs with
      // the screen off, and not copied to another iPhone.
      accessibility: .first_unlock_this_device,
    ),
  ),
}) {
  Future<String?> read(String name) => _storage.read(key: name);

  Future<void> write(String name, String secret) =>
      _storage.write(key: name, value: secret);

  Future<void> erase(String name) => _storage.delete(key: name);

  Future<void> eraseAll() => _storage.deleteAll();
}
