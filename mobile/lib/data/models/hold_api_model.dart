import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/hold_status_api_model.dart';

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
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$HeldSeatApiModelFromJson(json);
}
