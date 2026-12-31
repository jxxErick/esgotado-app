import 'package:json_annotation/json_annotation.dart';

part 'waiting_room_api_model.g.dart';

/// How the line of an event goes for the person: one of two answers, each with
/// what only it has.
sealed class const WaitingRoomApiModel() {
  factory fromJson(Map<String, Object?> json) => switch (json['state']) {
    'ADMITTED' => AdmittedApiModel.fromJson(json),
    // One that the server learned after this app has nothing that this one asks
    // for, and is refused by it.
    _ => WaitingApiModel.fromJson(json),
  };
}

@JsonSerializable()
class const WaitingApiModel({
  required final int position,
  required final int estimatedWaitSeconds,
  required final int retryAfterSeconds,
}) extends WaitingRoomApiModel {
  factory fromJson(Map<String, Object?> json) =>
      _$WaitingApiModelFromJson(json);
}

@JsonSerializable()
class const AdmittedApiModel({
  required final String pass,
  required final DateTime passExpiresAt,
}) extends WaitingRoomApiModel {
  factory fromJson(Map<String, Object?> json) =>
      _$AdmittedApiModelFromJson(json);
}
