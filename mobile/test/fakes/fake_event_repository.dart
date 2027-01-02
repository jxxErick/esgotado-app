import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/plain_text.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/showcase.dart';

import 'some_events.dart';

/// A catalog that has what the test puts in it.
class FakeEventRepository({
  final List<Event> events = const [],
  final int pageSize = 12,
}) implements EventRepository {
  final asked = <({EventFilter filter, int page})>[];

  /// While there is one, there is no other answer.
  Failure? failure;

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  /// What the phone kept from another day.
  Showcase? kept;

  EventDetails event = someDetails();

  @override
  Future<Result<Showcase>> find(EventFilter filter, {int page = 0}) {
    asked.add((filter: filter, page: page));
    final found = [
      for (final event in events)
        if (event.title.plain.contains(filter.text.plain) &&
            (filter.city.isEmpty || event.city == filter.city))
          event,
    ];
    return _answer(
      Showcase(
        filter: filter,
        events: found.skip(page * pageSize).take(pageSize).toList(),
        listedAt: DateTime.utc(2027, 1, 10, 21, 2),
        hasMore: found.length > (page + 1) * pageSize,
      ),
    );
  }

  @override
  Future<Showcase?> saved(EventFilter filter) async =>
      kept?.filter == filter ? kept : null;

  /// What came before the test.
  EventDetails? seenBefore;
  Event? listedBefore;

  @override
  Future<Result<EventDetails>> details(String eventId) => _answer(event);

  @override
  EventDetails? seen(String eventId) => seenBefore;

  @override
  Event? listed(String eventId) => listedBefore;

  @override
  Future<Result<List<String>>> cities() =>
      _answer(events.map((it) => it.city).inOrder);

  Future<Result<T>> _answer<T>(T value) async {
    final problem = failure;
    await delay;
    return problem == null ? Ok(value) : Failed(problem);
  }
}
