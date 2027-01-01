import 'package:freezed_annotation/freezed_annotation.dart';

part 'check_in_event.freezed.dart';

/// An event whose tickets can be read now.
@freezed
class const CheckInEvent({
  required final String id,
  required final String title,
  required final String venueName,
  required final String city,
  required final DateTime startsAt,
}) with _$CheckInEvent;
