import 'dart:convert';

import 'package:json_annotation/json_annotation.dart';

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

  /// Reads the middle of the three parts of a token. The last one, the
  /// signature, is for tokens that come through others: this one comes straight
  /// from the server.
  factory fromToken(String token) {
    final [_, claims, _] = token.split('.');
    final bytes = base64Url.decode(base64Url.normalize(claims));
    return .fromJson(jsonDecode(utf8.decode(bytes)) as Map<String, Object?>);
  }
}
