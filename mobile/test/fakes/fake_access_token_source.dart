import 'package:soldout/data/services/http/access_token_source.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

/// Gives the first token until it is refused, and then the next. After the last
/// one, says why there is no other.
class FakeAccessTokenSource(
  List<String> tokens, {
  final Failure failure = const SessionEndedFailure(),
}) implements AccessTokenSource {
  final List<String> _tokens = [...tokens];

  @override
  Future<Result<String>> freshToken({String? refused}) async {
    if (refused != null) _tokens.remove(refused);
    return _tokens.isEmpty ? Failed(failure) : Ok(_tokens.first);
  }
}
