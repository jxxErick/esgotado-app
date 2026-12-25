import 'package:json_annotation/json_annotation.dart';

/// How a seat is, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum SeatStatusApiModel(final String code) {
  available('AVAILABLE'),
  held('HELD'),
  sold('SOLD'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
