import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/token_api_model.dart';

part 'identity_api_model.g.dart';

/// Who came in, as Keycloak says it inside the `id_token`.
@JsonSerializable(fieldRename: .snake)
class const IdentityApiModel({
  required final String preferredUsername,
  final String? name,
  final String? email,

  /// The one that went with the request. A renewal has none.
  final String? nonce,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$IdentityApiModelFromJson(json);

  factory fromToken(String token) => switch (TokenApiModel(token).claims) {
    final claims? => .fromJson(claims),
    null => throw const FormatException('The id_token is not a token'),
  };
}
