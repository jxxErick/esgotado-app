import 'package:json_annotation/json_annotation.dart';

part 'event_details_api_model.g.dart';

/// An event as its own page shows it.
@JsonSerializable()
class const EventDetailsApiModel({
  required final String id,
  required final String title,
  required final DateTime startsAt,
  required final String venueName,
  required final String city,
  required final String address,
  required final int maxSeatsPerOrder,
  required final bool waitingRoomEnabled,
  required final List<SectorApiModel> sectors,
  final String? description,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$EventDetailsApiModelFromJson(json);
}

@JsonSerializable()
class const SectorApiModel({
  required final String id,
  required final String name,
  final double? price,
}) {
  factory fromJson(Map<String, Object?> json) => _$SectorApiModelFromJson(json);
}
