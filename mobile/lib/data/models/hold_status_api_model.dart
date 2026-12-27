import 'package:json_annotation/json_annotation.dart';

/// How a hold is, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum HoldStatusApiModel(final String code) {
  active('ACTIVE'),
  converted('CONVERTED'),
  released('RELEASED'),
  expired('EXPIRED'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
