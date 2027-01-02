import 'package:drift/drift.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/event_details_api_model.dart';
import 'package:soldout/data/models/showcase_event_api_model.dart';
import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/plain_text.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sector.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/showcase.dart';

/// Asks the catalog, and keeps on the phone the list that the app opens with.
class CachedEventRepository({
  required final CatalogApiService _catalog,
  required final AppDatabase _database,
  required final ServerClock _clock,
}) implements EventRepository {
  static final _log = Logger('CachedEventRepository');

  /// The largest page that the catalog gives.
  static const _largestPage = 50;

  final _seen = <String, EventDetails>{};
  final _listed = <String, Event>{};

  @override
  Future<Result<Showcase>> find(EventFilter filter, {int page = 0}) async {
    final answer = await _catalog.showcase(
      text: filter.text.trim(),
      category: _codeOf(filter.category),
      city: filter.city,
      page: page,
    );
    switch (answer) {
      case Failed(:final failure):
        return Failed(failure);
      case Ok(:final value):
        final showcase = Showcase(
          filter: filter,
          events: _list([for (final event in value.events) _eventOf(event)]),
          listedAt: _clock.now(),
          hasMore: value.page + 1 < value.totalPages,
        );
        if (page == 0 && filter.isPlain) await _keep(showcase);
        return Ok(showcase);
    }
  }

  @override
  Future<Showcase?> saved(EventFilter filter) async {
    if (!filter.isPlain) return null;
    // The list may be days old, and some of it may have happened already.
    final now = _clock.now();
    final ahead = [
      for (final event in await _keptFor(filter.city))
        if (event.startsAt.isAfter(now)) event,
    ];
    if (ahead.isEmpty) return null;
    return Showcase(
      filter: filter,
      events: _list([for (final event in ahead) _eventFrom(event)]),
      listedAt: ahead.first.listedAt,
    );
  }

  @override
  Future<Result<EventDetails>> details(String eventId) async =>
      switch (await _catalog.details(eventId)) {
        Ok(:final value) => Ok(_seen[eventId] = _detailsOf(value)),
        Failed(:final failure) => Failed(failure),
      };

  @override
  EventDetails? seen(String eventId) => _seen[eventId];

  @override
  Event? listed(String eventId) => _listed[eventId];

  List<Event> _list(List<Event> events) {
    for (final event in events) {
      _listed[event.id] = event;
    }
    return events;
  }

  @override
  Future<Result<List<String>>> cities() async =>
      switch (await _catalog.showcase(size: _largestPage)) {
        Ok(:final value) => Ok(value.events.map((it) => it.city).inOrder),
        Failed(:final failure) => Failed(failure),
      };

  Future<List<CachedEvent>> _keptFor(String city) async {
    try {
      return await (_database.select(_database.cachedEvents)
            ..where((event) => event.listedFor.equals(city))
            ..orderBy([(event) => OrderingTerm(expression: event.position)]))
          .get();
    } on Exception catch (error) {
      _log.warning('The saved list was not read: ${error.runtimeType}');
      return const [];
    }
  }

  Future<void> _keep(Showcase showcase) async {
    final table = _database.cachedEvents;
    try {
      await _database.transaction(() async {
        await _database.delete(table).go();
        await _database.batch(
          (batch) => batch.insertAll(table, [
            for (final (position, event) in showcase.events.indexed)
              CachedEventsCompanion.insert(
                id: event.id,
                position: position,
                title: event.title,
                startsAt: event.startsAt,
                venueName: event.venueName,
                city: event.city,
                hasWaitingRoom: event.hasWaitingRoom,
                priceFromInCents: Value(event.priceFrom?.cents),
                listedFor: showcase.filter.city,
                listedAt: showcase.listedAt,
              ),
          ]),
        );
      });
    } on Exception catch (error) {
      // A full disk is no reason to hide the list that has just arrived.
      _log.warning('The list was not kept: ${error.runtimeType}');
    }
  }

  static EventCategoryApiModel? _codeOf(EventCategory? category) =>
      switch (category) {
        null => null,
        .show => .show,
        .festival => .festival,
        .theater => .theater,
        .comedy => .comedy,
        .sports => .sports,
        .other => .other,
      };

  static Event _eventOf(ShowcaseEventApiModel event) => Event(
    id: event.id,
    title: event.title,
    startsAt: event.startsAt.toUtc(),
    venueName: event.venueName,
    city: event.city,
    hasWaitingRoom: event.waitingRoomEnabled,
    priceFrom: _moneyOf(event.priceFrom),
  );

  static Event _eventFrom(CachedEvent row) => Event(
    id: row.id,
    title: row.title,
    startsAt: row.startsAt,
    venueName: row.venueName,
    city: row.city,
    hasWaitingRoom: row.hasWaitingRoom,
    priceFrom: switch (row.priceFromInCents) {
      final cents? => Money(cents),
      null => null,
    },
  );

  static EventDetails _detailsOf(EventDetailsApiModel event) => EventDetails(
    id: event.id,
    title: event.title,
    startsAt: event.startsAt.toUtc(),
    venueName: event.venueName,
    address: event.address,
    city: event.city,
    maxSeatsPerOrder: event.maxSeatsPerOrder,
    hasWaitingRoom: event.waitingRoomEnabled,
    description: event.description,
    sectors: [
      for (final sector in event.sectors)
        Sector(id: sector.id, name: sector.name, price: _moneyOf(sector.price)),
    ],
  );

  static Money? _moneyOf(double? reais) =>
      reais == null ? null : Money.fromReais(reais);
}
