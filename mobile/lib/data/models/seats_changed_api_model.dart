import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';

part 'seats_changed_api_model.g.dart';

/// The seats that changed since the last message, and how they are now.
@JsonSerializable()
class const SeatsChangedApiModel({
  required final List<SeatChangeApiModel> seats,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$SeatsChangedApiModelFromJson(json);
}

@JsonSerializable()
class const SeatChangeApiModel({
  required final String seatId,
  @JsonKey(unknownEnumValue: SeatStatusApiModel.unknown)
  required final SeatStatusApiModel status,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$SeatChangeApiModelFromJson(json);
}
