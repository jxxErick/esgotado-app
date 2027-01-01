import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/identity_api_model.dart';
import 'package:soldout/data/models/token_api_model.dart';

part 'login_api_model.g.dart';

/// What Keycloak gives to who comes in, and again at each renewal.
@JsonSerializable(fieldRename: .snake)
class const LoginApiModel({
  required final String accessToken,

  /// How many seconds the [accessToken] lasts.
  required final int expiresIn,

  /// Good for another login like this one, for as long as it is used.
  required final String refreshToken,
  @JsonKey(fromJson: IdentityApiModel.fromToken)
  required final IdentityApiModel idToken,
}) {
  factory fromJson(Map<String, Object?> json) => _$LoginApiModelFromJson(json);

  /// They come only in the [accessToken], which is for the API to read. To the
  /// app they say what to show, and with none of them there is a login still.
  Set<String> get roles => TokenApiModel(accessToken).roles;
}
