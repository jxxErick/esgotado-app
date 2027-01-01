import 'package:json_annotation/json_annotation.dart';

/// Whether a ticket goes in, by the names that the API gives.
@JsonEnum(valueField: 'code')
enum CheckInResultApiModel(final String code) {
  valid('VALID'),
  alreadyUsed('ALREADY_USED'),
}
