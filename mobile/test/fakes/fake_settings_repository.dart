import 'package:soldout/data/repositories/settings_repository.dart';

/// Remembers for as long as the test lasts.
class FakeSettingsRepository({var String _city = ''})
    implements SettingsRepository {
  @override
  Future<String> city() async => _city;

  @override
  Future<void> rememberCity(String city) async => _city = city;
}
