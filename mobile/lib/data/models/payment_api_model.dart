import 'package:json_annotation/json_annotation.dart';

part 'payment_api_model.g.dart';

/// The payment of an order. Until the bank answers there is no charge in it,
/// and only a Pix has a code.
@JsonSerializable()
class const PaymentApiModel({
  final String? chargeId,
  final String? pixCopyPaste,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$PaymentApiModelFromJson(json);
}
