import 'package:json_annotation/json_annotation.dart';

part 'check_in_event_api_model.g.dart';

/// An event that the gate can work now.
@JsonSerializable()
class const CheckInEventApiModel({
  required final String eventId,
  required final String title,
  required final String venueName,
  required final String city,
  required final DateTime startsAt,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$CheckInEventApiModelFromJson(json);
}
