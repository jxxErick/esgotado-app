import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/event_category_api_model.dart';

part 'showcase_event_api_model.g.dart';

/// An event as the list shows it.
@JsonSerializable()
class const ShowcaseEventApiModel({
  required final String id,
  required final String title,
  @JsonKey(unknownEnumValue: EventCategoryApiModel.unknown)
  required final EventCategoryApiModel category,
  required final DateTime startsAt,
  required final String venueName,
  required final String city,
  required final bool waitingRoomEnabled,
  final double? priceFrom,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$ShowcaseEventApiModelFromJson(json);
}
