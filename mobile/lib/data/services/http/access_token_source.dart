/// Who keeps the token of the person that is in.
abstract interface class AccessTokenSource {
  /// A token with time to arrive, or null when nobody is in.
  ///
  /// The server may refuse one that looked good: naming the [refused] asks for
  /// another.
  Future<String?> freshToken({String? refused});
}
