import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/cached_event_repository.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sector.dart';
import 'package:soldout/domain/models/server_clock.dart';

void main() {
  final today = DateTime.utc(2027, 1, 10, 21, 2);
  late AppDatabase database;
  late List<Uri> asked;

  /// The server says the same to every question, or nothing at all.
  late http.Response Function()? answer;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    asked = [];
    answer = null;
  });

  CachedEventRepository events() => CachedEventRepository(
    database: database,
    clock: ServerClock(),
    catalog: CatalogApiService(
      http: ApiHttpClient(
        siteUrl: Uri.parse('https://esgotado.invalid'),
        inner: MockClient((request) async {
          asked.add(request.url);
          return answer?.call() ??
              (throw http.ClientException('No internet here'));
        }),
      ),
    ),
  );

  Map<String, Object?> event(int number, {String city = 'Recife'}) => {
    'id': 'e$number',
    'title': 'Noite $number',
    'category': 'SHOW',
    'startsAt': DateTime.utc(2027, 1, 10 + number).toIso8601String(),
    'venueName': 'Arena Recife',
    'city': city,
    'priceFrom': number == 1 ? 120.5 : null,
    'waitingRoomEnabled': number == 1,
  };

  http.Response page(
    List<Map<String, Object?>> events, {
    int page = 0,
    int pages = 1,
  }) => http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'events': events,
        'page': page,
        'size': 12,
        'totalEvents': events.length,
        'totalPages': pages,
      }),
    ),
    200,
  );

  T valueOf<T>(Result<T> result) => switch (result) {
    Ok(:final value) => value,
    Failed(:final failure) => fail('Got $failure'),
  };

  test('asks the catalog for what the filter says', () async {
    answer = () => page([]);

    await events().find(
      const EventFilter(text: ' rock ', category: .comedy, city: 'Recife'),
      page: 2,
    );

    expect(asked.single.queryParameters, {
      'q': 'rock',
      'category': 'COMEDY',
      'city': 'Recife',
      'page': '2',
      'size': '12',
    });
  });

  test('knows the name of every category', () async {
    answer = () => page([]);

    for (final category in EventCategory.values) {
      await events().find(EventFilter(category: category));
    }

    expect(
      [for (final url in asked) url.queryParameters['category']],
      ['SHOW', 'FESTIVAL', 'THEATER', 'COMEDY', 'SPORTS', 'OTHER'],
    );
  });

  test('gives each event as the app knows it', () async {
    answer = () => page([event(1), event(2)], pages: 3);

    final showcase = valueOf(
      await withClock(
        Clock.fixed(today),
        () => events().find(const EventFilter()),
      ),
    );

    final [first, second] = showcase.events;
    expect(first.title, 'Noite 1');
    expect(first.startsAt, DateTime.utc(2027, 1, 11));
    expect(first.priceFrom, const Money(12050));
    expect(first.hasWaitingRoom, isTrue);
    expect(second.priceFrom, isNull);
    expect(second.hasWaitingRoom, isFalse);
    expect(showcase.listedAt, today);
    expect(showcase.hasMore, isTrue);
  });

  test('remembers what a list told about each event', () async {
    answer = () => page([event(1)], pages: 2);
    final catalog = events();
    expect(catalog.listed('e1'), isNull);

    final first = valueOf(await catalog.find(const EventFilter()));
    answer = () => page([event(2)], page: 1, pages: 2);
    final next = valueOf(await catalog.find(const EventFilter(), page: 1));

    expect(catalog.listed('e1'), first.events.single);
    expect(catalog.listed('e2'), next.events.single);
    expect(catalog.listed('e3'), isNull);

    // So does the one that the phone kept.
    final later = events();
    final saved = await withClock(
      Clock.fixed(today),
      () => later.saved(const EventFilter()),
    );
    expect(later.listed('e1'), saved?.events.single);
  });

  test('the last page is the last', () async {
    answer = () => page([event(1)], page: 2, pages: 3);

    expect(valueOf(await events().find(const EventFilter())).hasMore, isFalse);
  });

  group('without internet', () {
    /// Lists with internet, at the hour of today, and then loses it.
    Future<void> list(EventFilter filter, {int page = 0}) async {
      await withClock(
        Clock.fixed(today),
        () => events().find(filter, page: page),
      );
      answer = null;
    }

    test('the list is a failure', () async {
      final result = await events().find(const EventFilter());

      expect((result as Failed).failure, isA<OfflineFailure>());
    });

    test('there is the last list, with its hour', () async {
      answer = () => page([event(1), event(2)], pages: 3);
      await list(const EventFilter());

      final saved = await withClock(
        Clock.fixed(today.add(const Duration(hours: 1))),
        () => events().saved(const EventFilter()),
      );

      expect(saved?.events, hasLength(2));
      expect(saved?.events.first.title, 'Noite 1');
      expect(saved?.events.first.startsAt, DateTime.utc(2027, 1, 11));
      expect(saved?.events.first.priceFrom, const Money(12050));
      expect(saved?.events.first.hasWaitingRoom, isTrue);
      expect(saved?.events.last.priceFrom, isNull);
      expect(saved?.listedAt, today);
      expect(saved?.hasMore, isFalse);
    });

    test('there is none before the first', () async {
      expect(await events().saved(const EventFilter()), isNull);
    });

    test('what has already happened is not on it', () async {
      answer = () => page([event(1), event(2)]);
      await list(const EventFilter());

      Future<List<String>?> savedOn(DateTime day) async {
        final saved = await withClock(
          Clock.fixed(day),
          () => events().saved(const EventFilter()),
        );
        return saved?.events.map((event) => event.id).toList();
      }

      expect(await savedOn(DateTime.utc(2027, 1, 11, 12)), ['e2']);
      expect(await savedOn(DateTime.utc(2027, 1, 13)), isNull);
    });

    test('the list of a city is only of that city', () async {
      answer = () => page([event(1)]);
      await list(const EventFilter(city: 'Recife'));

      await withClock(Clock.fixed(today), () async {
        expect(
          await events().saved(const EventFilter(city: 'Recife')),
          isNotNull,
        );
        expect(await events().saved(const EventFilter()), isNull);
        expect(await events().saved(const EventFilter(city: 'Olinda')), isNull);
      });
    });

    test('a search is not kept, and neither is the second page', () async {
      answer = () => page([event(1)]);
      await list(const EventFilter());
      answer = () => page([event(2)]);
      await list(const EventFilter(text: 'noite'));
      answer = () => page([event(3)]);
      await list(const EventFilter(), page: 1);

      await withClock(Clock.fixed(today), () async {
        final saved = await events().saved(const EventFilter());

        expect(saved?.events.single.id, 'e1');
        expect(await events().saved(const EventFilter(text: 'noite')), isNull);
      });
    });

    test('a new list takes the place of the old one', () async {
      answer = () => page([event(1), event(2)]);
      await list(const EventFilter());
      answer = () => page([event(2), event(3)]);
      await list(const EventFilter());

      final saved = await withClock(
        Clock.fixed(today),
        () => events().saved(const EventFilter()),
      );

      expect(saved?.events.map((event) => event.id), ['e2', 'e3']);
    });
  });

  test('a database that does not work costs only the saved list', () async {
    await database.customStatement('DROP TABLE cached_events');
    answer = () => page([event(1)]);

    final showcase = valueOf(await events().find(const EventFilter()));

    expect(showcase.events, hasLength(1));
    expect(await events().saved(const EventFilter()), isNull);
  });

  test('gives all about an event', () async {
    answer = () => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'id': 'e1',
          'title': 'Noite do Rock',
          'description': null,
          'category': 'SHOW',
          'startsAt': '2027-01-17T00:00:00Z',
          'venueName': 'Arena Recife',
          'city': 'Recife',
          'address': 'Av. do Cais, 500',
          'maxSeatsPerOrder': 4,
          'waitingRoomEnabled': true,
          'sectors': [
            {
              'id': 's1',
              'name': 'Camarote',
              'rowCount': 2,
              'seatsPerRow': 10,
              'price': 320.0,
            },
            {
              'id': 's2',
              'name': 'Arquibancada',
              'rowCount': 2,
              'seatsPerRow': 10,
              'price': null,
            },
          ],
        }),
      ),
      200,
    );

    final catalog = events();
    expect(catalog.seen('e1'), isNull);
    final event = valueOf(await catalog.details('e1'));

    expect(catalog.seen('e1'), event);
    expect(asked.single.path, '/api/catalog/events/e1');
    expect(event.title, 'Noite do Rock');
    expect(event.description, isNull);
    expect(event.startsAt, DateTime.utc(2027, 1, 17));
    expect(event.address, 'Av. do Cais, 500');
    expect(event.maxSeatsPerOrder, 4);
    expect(event.hasWaitingRoom, isTrue);
    expect(event.sectors, const [
      Sector(id: 's1', name: 'Camarote', price: Money(32000)),
      Sector(id: 's2', name: 'Arquibancada'),
    ]);
  });

  test('an event that does not exist is a failure', () async {
    answer = () => http.Response.bytes(
      utf8.encode(
        '{"title":"Não encontrado","detail":"Evento não encontrado."}',
      ),
      404,
    );

    final catalog = events();
    final result = await catalog.details('e1');

    expect((result as Failed).failure, isA<ServerFailure>());
    expect(catalog.seen('e1'), isNull);
  });

  group('the cities', () {
    test('come from the next events, each one once and in order', () async {
      answer = () => page([
        event(1),
        event(2, city: 'São Luís'),
        event(3, city: 'Águas Belas'),
        event(4),
        event(5, city: 'João Pessoa'),
      ]);

      expect(valueOf(await events().cities()), [
        'Águas Belas',
        'João Pessoa',
        'Recife',
        'São Luís',
      ]);
      expect(asked.single.queryParameters, {'page': '0', 'size': '50'});
    });

    test('without internet are a failure', () async {
      expect(await events().cities(), isA<Failed<List<String>>>());
    });
  });
}
