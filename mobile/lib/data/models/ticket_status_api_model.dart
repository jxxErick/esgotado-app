import 'package:json_annotation/json_annotation.dart';

/// Whether the gate has read a ticket, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum TicketStatusApiModel(final String code) {
  valid('VALID'),
  used('USED'),

  /// One that the server learned after this app was built.
  unknown('?'),
}
