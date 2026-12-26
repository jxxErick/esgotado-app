import 'package:soldout/domain/models/result.dart';

/// Who keeps the token of the person that is in.
abstract interface class AccessTokenSource {
  /// A token with time to arrive, or why there is none.
  ///
  /// The server may refuse one that looked good: naming the [refused] asks for
  /// another.
  Future<Result<String>> freshToken({String? refused});
}
