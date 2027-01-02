import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/showcase.dart';

/// The events on sale.
abstract interface class EventRepository {
  /// The ones that the [filter] lets through, a [page] at a time.
  Future<Result<Showcase>> find(EventFilter filter, {int page = 0});

  /// What the phone kept of the last answer to the [filter], to show without
  /// internet. It only keeps the list that the app opens with.
  Future<Showcase?> saved(EventFilter filter);

  Future<Result<EventDetails>> details(String eventId);

  /// The last answer to [details] since the app opened, to show while the next
  /// one is on its way.
  EventDetails? seen(String eventId);

  /// What a list told about it since the app opened: enough for its poster,
  /// before the rest comes.
  Event? listed(String eventId);

  /// Where the next events are, in alphabetical order.
  Future<Result<List<String>>> cities();
}
