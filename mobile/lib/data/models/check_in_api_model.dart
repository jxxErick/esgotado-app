import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/check_in_result_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';

part 'check_in_api_model.g.dart';

/// What the server says of a QR that was read at a gate: one of two answers,
/// each with what only it has.
sealed class const CheckInApiModel() {
  factory fromJson(Map<String, Object?> json) => switch (json['result']) {
    'VALID' || 'ALREADY_USED' => CheckedInApiModel.fromJson(json),
    // One that the server learned after this app lets nobody in either.
    _ => NotCheckedInApiModel.fromJson(json),
  };
}

/// A ticket of the event, and the reading that let it in: this one or, when it
/// was used already, the one before.
@JsonSerializable()
class const CheckedInApiModel({
  required final CheckInResultApiModel result,
  required final String sectorName,
  required final String row,
  required final int number,
  @JsonKey(unknownEnumValue: TicketTypeApiModel.unknown)
  required final TicketTypeApiModel ticketType,
  required final DateTime checkedInAt,
  required final String checkedInGate,
}) extends CheckInApiModel {
  factory fromJson(Map<String, Object?> json) =>
      _$CheckedInApiModelFromJson(json);
}

/// Not a ticket, or one of another event: then it says which.
@JsonSerializable()
class const NotCheckedInApiModel({
  final String? reason,
  final String? eventTitle,
  final DateTime? startsAt,
}) extends CheckInApiModel {
  factory fromJson(Map<String, Object?> json) =>
      _$NotCheckedInApiModelFromJson(json);
}
