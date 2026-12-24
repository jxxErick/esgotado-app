import 'package:json_annotation/json_annotation.dart';
import 'package:soldout/data/models/showcase_event_api_model.dart';

part 'showcase_page_api_model.g.dart';

/// Some of the events on sale, and how many there are in all.
@JsonSerializable()
class const ShowcasePageApiModel({
  required final List<ShowcaseEventApiModel> events,
  required final int page,
  required final int size,
  required final int totalEvents,
  required final int totalPages,
}) {
  factory fromJson(Map<String, Object?> json) =>
      _$ShowcasePageApiModelFromJson(json);
}
