/// How the person left things the last time.
abstract interface class SettingsRepository {
  /// The city of the events, or an empty text for all of them.
  Future<String> city();

  Future<void> rememberCity(String city);
}
