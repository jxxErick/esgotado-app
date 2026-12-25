import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';

part 'seat_map_api_model.g.dart';

/// The photo of an event: each sector, with all of its seats.
@JsonSerializable()
class const SeatMapApiModel({
  required final List<SectorSeatsApiModel> sectors,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$SeatMapApiModelFromJson(json);
}

@JsonSerializable()
class const SectorSeatsApiModel({
  required final String sectorId,
  required final List<SeatApiModel> seats,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$SectorSeatsApiModelFromJson(json);
}

@JsonSerializable()
class const SeatApiModel({
  required final String seatId,
  required final String row,
  required final int number,
  @JsonKey(unknownEnumValue: SeatStatusApiModel.unknown)
  required final SeatStatusApiModel status,
}) {
  factory fromJson(Map<String, Object?> json) => _$SeatApiModelFromJson(json);
}
