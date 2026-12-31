import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/ticket_status_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';

part 'ticket_api_model.g.dart';

/// A seat of a confirmed order, with the event that it is for.
@JsonSerializable()
class const TicketApiModel({
  required final String ticketId,
  required final String eventId,
  required final String eventTitle,
  required final String venueName,
  required final String city,
  required final DateTime startsAt,
  required final String sectorName,
  required final String row,
  required final int number,
  @JsonKey(unknownEnumValue: TicketTypeApiModel.unknown)
  required final TicketTypeApiModel ticketType,

  /// Signed by the server, which is how the gate knows that it is not a fake.
  required final String code,
  @JsonKey(unknownEnumValue: TicketStatusApiModel.unknown)
  required final TicketStatusApiModel status,
  final DateTime? checkedInAt,
}) {
  factory fromJson(Map<String, Object?> json) => _$TicketApiModelFromJson(json);
}
