import 'package:soldout/data/services/http/access_token_source.dart';

/// Gives the first token until it is refused, and then the next.
class FakeAccessTokenSource(List<String?> tokens) implements AccessTokenSource {
  final List<String?> _tokens = [...tokens];

  @override
  Future<String?> freshToken({String? refused}) async {
    if (refused != null && refused == _tokens.first && _tokens.length > 1) {
      _tokens.removeAt(0);
    }
    return _tokens.first;
  }
}
