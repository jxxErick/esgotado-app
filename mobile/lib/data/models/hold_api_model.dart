import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/hold_status_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';

part 'hold_api_model.g.dart';

/// Seats kept for someone. The ones of a hold that ended are gone from it.
@JsonSerializable()
class const HoldApiModel({
  required final String holdId,
  required final String eventId,
  @JsonKey(unknownEnumValue: HoldStatusApiModel.unknown)
  required final HoldStatusApiModel status,
  required final DateTime expiresAt,
  required final List<HeldSeatApiModel> seats,

  /// The one that the prices were asked with.
  final CouponApiModel? coupon,
}) {
  factory fromJson(Map<String, Object?> json) => _$HoldApiModelFromJson(json);
}

@JsonSerializable()
class const HeldSeatApiModel({
  required final String seatId,
  required final String sectorName,
  required final String row,
  required final int number,
  required final double price,

  /// What it costs as each type of ticket.
  required final List<TicketOptionApiModel> options,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$HeldSeatApiModelFromJson(json);
}

/// The coupon already counts in the price, and the fee is on top of it.
@JsonSerializable()
class const TicketOptionApiModel({
  @JsonKey(unknownEnumValue: TicketTypeApiModel.unknown)
  required final TicketTypeApiModel type,
  required final double unitPrice,
  required final double serviceFee,
  required final double total,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$TicketOptionApiModelFromJson(json);
}

@JsonSerializable()
class const CouponApiModel({
  required final String code,
  required final int percentOff,
}) {
  factory fromJson(Map<String, Object?> json) => _$CouponApiModelFromJson(json);
}
