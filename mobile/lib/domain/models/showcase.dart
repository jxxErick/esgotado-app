import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_filter.dart';

part 'showcase.freezed.dart';

/// Some of the events on sale, the soonest first.
@freezed
class const Showcase({
  /// What it is the answer to.
  required final EventFilter filter,
  required final List<Event> events,

  /// When the server gave it.
  required final DateTime listedAt,

  /// How many pages of the server are in it.
  final int pages = 1,

  /// There is another page after these.
  final bool hasMore = false,
}) with _$Showcase {
  /// With the [next] page at the end. An event published in between pushes the
  /// others down, and the last one of a page comes again in the next.
  Showcase followedBy(Showcase next) {
    final known = {for (final event in events) event.id};
    return copyWith(
      events: [
        ...events,
        for (final event in next.events)
          if (known.add(event.id)) event,
      ],
      pages: pages + 1,
      hasMore: next.hasMore,
    );
  }
}
