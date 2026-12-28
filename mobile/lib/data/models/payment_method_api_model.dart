import 'package:json_annotation/json_annotation.dart';

/// The ways to pay, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum PaymentMethodApiModel(final String code) {
  pix('PIX'),
  card('CARD'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
