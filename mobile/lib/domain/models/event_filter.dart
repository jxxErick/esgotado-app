import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event_category.dart';

part 'event_filter.freezed.dart';

/// Which events the person wants to see.
@freezed
class const EventFilter({
  /// A piece of the title, the place or the city, as it was typed.
  final String text = '',
  final EventCategory? category,

  /// The whole name of it, or nothing for all of them.
  final String city = '',
}) with _$EventFilter {
  /// The list that the app opens with: at most, of a city.
  bool get isPlain => text.trim().isEmpty && category == null;

  bool get isEmpty => isPlain && city.isEmpty;
}
