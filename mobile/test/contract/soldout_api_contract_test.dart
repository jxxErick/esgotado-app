import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/hold_api_model.dart';
import 'package:soldout/data/models/hold_status_api_model.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/models/seats_changed_api_model.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/http/authenticated_client.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

import '../fakes/fake_access_token_source.dart';
import '../fakes/fake_time.dart';
import '../fakes/recorded_http_client.dart';
import 'json_shape.dart';

void main() {
  group('the real API, as recorded,', () {
    soldoutApiContract(
      RecordedHttpClient.new,
      code: (code: 'code-1', verifier: 'code_verifier-1', nonce: 'nonce-1'),
    );
  });

  group('the demo', () {
    soldoutApiContract(DemoHttpClient.new, code: DemoLogin.code);

    for (final real in Recording.all) {
      test('answers like the real API: ${real.name}', () async {
        final demo = await _TheSameInTheDemo.open();
        final (:answer, :said) = await demo.ask(real);

        expect(answer.statusCode, real.status);
        expect(answer.headers['content-type'], real.contentType);
        if (real.contentType == null) return expect(said, real.text);
        final read = real.contentType == 'text/event-stream'
            ? messagesIn
            : jsonDecode;
        final expected = read(real.text);
        expect(expected, isNotEmpty);
        expect(shapeOf(read(said)), shapeOf(expected));
      });
    }
  });
}

final _site = Uri.https('esgotado.invalid');

/// Asks the demo what the real API was asked. There the same things go by other
/// ids.
class _TheSameInTheDemo._(
  final http.Client _demo,
  final Map<String, String> _ids,
) {
  static Future<_TheSameInTheDemo> open() async {
    final demo = DemoHttpClient();
    final real = await _namesIn(RecordedHttpClient());
    final same = await _namesIn(demo);
    return _TheSameInTheDemo._(demo, {
      for (final MapEntry(key: name, value: id) in real.entries)
        id: same[name] ?? fail('The demo has no $name'),
    });
  }

  Future<({http.StreamedResponse answer, String said})> ask(
    Recording real,
  ) async {
    if (real.after case final before?) {
      final recording = Recording.named(before);
      final (answer: _, :said) = await ask(recording);
      _learn(recording.text, said);
    }
    final request = http.Request(
      real.method,
      _site.resolve(_translated('${real.address}')),
    );
    if (real.isSigned) request.headers['Authorization'] = 'Bearer of-the-demo';
    if (real.key case final key?) request.headers['Idempotency-Key'] = key;
    if (real.form.isNotEmpty) request.bodyFields = _filledIn(real.form);
    if (real.json != null) request.body = _translated(jsonEncode(real.json));
    final answer = await _demo.send(request);
    final body = <int>[];
    final time = FakeTime()..run(() => answer.stream.listen(body.addAll));
    await time.pass(const Duration(seconds: 30));
    return (answer: answer, said: utf8.decode(body));
  }

  /// A hold gets its id when it is made.
  void _learn(String real, String demo) {
    if ((_holdIn(real), _holdIn(demo)) case (final id?, final same?)) {
      _ids[id] = same;
    }
  }

  static String? _holdIn(String text) =>
      RegExp('"holdId":"([^"]+)"').firstMatch(text)?[1];

  String _translated(String text) =>
      _ids.entries.fold(text, (text, id) => text.replaceAll(id.key, id.value));

  /// The demo has the same login for everybody.
  static Map<String, String> _filledIn(Map<String, String> form) => form.map(
    (name, value) => MapEntry(
      name,
      value.replaceAll(
        RegExp(r'^refresh_token-[1-9]$'),
        DemoLogin.refreshToken,
      ),
    ),
  );

  /// The events by their titles, and the seats of one of them by how they are:
  /// the first free one, the second free one, the first taken one…
  static Future<Map<String, String>> _namesIn(http.Client client) async {
    final page = _valueOf(
      await _catalogOf(client).showcase(city: 'joao pessoa'),
    );
    final api = ApiHttpClient(inner: client, siteUrl: _site);
    final event = page.events.firstWhere((it) => it.title.contains('Sertão'));
    final (:free, :taken) = await _seatsIn(
      BookingApiService(http: api, signed: api),
      event.id,
    );
    return {
      for (final event in page.events) event.title: event.id,
      for (final (index, id) in free.take(5).indexed) 'free ${index + 1}': id,
      'taken': taken.first,
    };
  }
}

Future<({List<String> free, List<String> taken})> _seatsIn(
  BookingApiService booking,
  String eventId,
) async {
  final map = _valueOf(await booking.seatMap(eventId));
  final seats = [for (final sector in map.sectors) ...sector.seats];
  return (
    free: [
      for (final seat in seats)
        if (seat.status == .available) seat.seatId,
    ],
    taken: [
      for (final seat in seats)
        if (seat.status == .sold) seat.seatId,
    ],
  );
}

CatalogApiService _catalogOf(http.Client client) => CatalogApiService(
  http: ApiHttpClient(inner: client, siteUrl: _site),
);

/// What the app counts on, no matter who answers. The [code] is one that the
/// login page of that server gave.
void soldoutApiContract(
  http.Client Function() client, {
  required LoginCode code,
}) {
  late CatalogApiService catalog;
  late BookingApiService booking;

  /// The same, with nobody in.
  late BookingApiService nobody;
  late SeatStreamService seatStream;
  late LoginApiService login;

  setUp(() {
    final server = client();
    catalog = _catalogOf(server);
    final open = ApiHttpClient(inner: server, siteUrl: _site);
    booking = BookingApiService(
      http: open,
      signed: ApiHttpClient(
        inner: AuthenticatedClient(
          tokens: FakeAccessTokenSource(['a-token']),
          inner: server,
        ),
        siteUrl: _site,
      ),
    );
    nobody = BookingApiService(http: open, signed: open);
    seatStream = SeatStreamService(http: server, siteUrl: _site);
    login = LoginApiService(http: server, siteUrl: _site);
  });

  Future<String> anEvent() async =>
      _valueOf(await catalog.showcase(text: 'sertao')).events.first.id;

  test('gives each event all that the list shows', () async {
    final page = _valueOf(await catalog.showcase(city: 'joao pessoa'));

    expect(page.events, hasLength(greaterThan(2)));
    for (final event in page.events) {
      expect(event.id, isNotEmpty);
      expect(event.title, isNotEmpty);
      expect(event.venueName, isNotEmpty);
      expect(event.city, 'João Pessoa');
      expect(event.category, isNot(EventCategoryApiModel.unknown));
      expect(event.startsAt.isUtc, isTrue);
      expect(event.priceFrom, greaterThan(0));
    }
  });

  test('gives the soonest event first', () async {
    final page = _valueOf(await catalog.showcase(city: 'joao pessoa'));

    final dates = [for (final event in page.events) event.startsAt];
    expect(dates, [...dates]..sort());
  });

  test('gives one page at a time, and says how many there are', () async {
    final all = _valueOf(await catalog.showcase(city: 'joao pessoa'));
    final second = _valueOf(
      await catalog.showcase(city: 'joao pessoa', page: 1, size: 2),
    );

    expect(
      second.events.map((event) => event.id),
      all.events.map((event) => event.id).skip(2).take(2),
    );
    expect(second.page, 1);
    expect(second.size, 2);
    expect(second.totalEvents, all.totalEvents);
    expect(second.totalPages, (all.totalEvents / 2).ceil());
  });

  test('finds by a piece of the title, with no accents', () async {
    final page = _valueOf(await catalog.showcase(text: 'sertao'));

    expect(page.events, isNotEmpty);
    expect(
      page.events.map((event) => event.title),
      everyElement(contains('Sertão')),
    );
  });

  test('keeps to one category', () async {
    final page = _valueOf(
      await catalog.showcase(
        category: EventCategoryApiModel.theater,
        city: 'joao pessoa',
      ),
    );

    expect(page.events, isNotEmpty);
    expect(
      page.events.map((event) => event.category),
      everyElement(EventCategoryApiModel.theater),
    );
  });

  test('finding nothing is an answer, not an error', () async {
    final page = _valueOf(await catalog.showcase(text: 'nenhum tem este nome'));

    expect(page.events, isEmpty);
    expect(page.totalEvents, 0);
    expect(page.totalPages, 0);
  });

  test('refuses in words that can be shown', () async {
    final failure = _failureOf(await catalog.showcase(size: 51));

    expect(failure, isA<ServerFailure>());
    failure as ServerFailure;
    expect(failure.status, 400);
    expect(failure.isA('bad-request'), isTrue);
    expect(failure.title, 'Dados inválidos');
    expect(failure.detail, 'Confira os dados enviados.');
  });

  test('gives the event all that its page shows', () async {
    final id = await anEvent();
    final event = _valueOf(await catalog.details(id));

    expect(event.id, id);
    expect(event.title, 'Forró do Sertão');
    expect(event.venueName, isNotEmpty);
    expect(event.address, isNotEmpty);
    expect(event.city, 'João Pessoa');
    expect(event.startsAt.isUtc, isTrue);
    expect(event.maxSeatsPerOrder, greaterThan(0));
    expect(event.waitingRoomEnabled, isFalse);
    expect(event.sectors, isNotEmpty);
    for (final sector in event.sectors) {
      expect(sector.name, isNotEmpty);
      expect(sector.price, greaterThan(0));
    }
  });

  test('says in words that there is no such event', () async {
    final failure = _failureOf(
      await catalog.details('00000000-0000-4000-8000-000000000000'),
    );

    expect(failure, isA<ServerFailure>());
    failure as ServerFailure;
    expect(failure.status, 404);
    expect(failure.isA('not-found'), isTrue);
    expect(failure.title, 'Não encontrado');
    expect(failure.detail, 'Evento não encontrado.');
  });

  test('gives each seat of each sector, as it is', () async {
    final id = await anEvent();
    final event = _valueOf(await catalog.details(id));
    final map = _valueOf(await booking.seatMap(id));

    expect(
      map.sectors.map((sector) => sector.sectorId),
      unorderedEquals(event.sectors.map((sector) => sector.id)),
    );
    for (final sector in map.sectors) {
      expect(sector.seats, isNotEmpty);
      for (final seat in sector.seats) {
        expect(seat.row, isNotEmpty);
        expect(seat.number, greaterThan(0));
        expect(seat.status, isNot(SeatStatusApiModel.unknown));
      }
    }
  });

  test('tells which seats changed, and how they are now', () async {
    final id = await anEvent();
    final map = _valueOf(await booking.seatMap(id));
    final changes = <SeatChangeApiModel>[];
    final time = FakeTime()
      ..run(
        () => seatStream
            .open(id, until: Completer<void>().future)
            .asStream()
            .asyncExpand((messages) => messages)
            .listen((message) => changes.addAll(message.seats)),
      );
    await time.pass(const Duration(seconds: 30));

    final seats = {
      for (final sector in map.sectors)
        for (final seat in sector.seats) seat.seatId,
    };
    expect(changes, isNotEmpty);
    for (final change in changes) {
      expect(seats, contains(change.seatId));
      expect(change.status, isNot(SeatStatusApiModel.unknown));
    }
  });

  group('holding seats', () {
    late String event;
    late List<String> free;
    late List<String> taken;

    setUp(() async {
      event = await anEvent();
      (:free, :taken) = await _seatsIn(booking, event);
    });

    Future<Result<HoldApiModel>> hold(
      List<String> seats, {
      String key = 'first',
    }) async => await booking.hold(event, seats, key: key);

    /// The first ones, always with the same key.
    Future<HoldApiModel> twoSeats() async {
      final held = await hold(free.take(2).toList());
      return _valueOf<HoldApiModel>(held);
    }

    ServerFailure refusalOf(Result<Object?> result) =>
        switch (_failureOf(result)) {
          final ServerFailure failure => failure,
          final other => fail('Got $other'),
        };

    test('gives them by name, and says until when', () async {
      final held = await twoSeats();

      expect(held.holdId, isNotEmpty);
      expect(held.eventId, event);
      expect(held.status, HoldStatusApiModel.active);
      expect(held.expiresAt.isUtc, isTrue);
      expect(held.expiresAt.isAfter(DateTime.now()), isTrue);
      expect(held.seats.map((seat) => seat.seatId), free.take(2));
      for (final seat in held.seats) {
        expect(seat.sectorName, isNotEmpty);
        expect(seat.row, isNotEmpty);
        expect(seat.number, greaterThan(0));
        expect(seat.price, greaterThan(0));
      }
    });

    test('with the same key gives the same hold', () async {
      final first = await twoSeats();
      final again = await twoSeats();

      expect(again.holdId, first.holdId);
      expect(again.seats, hasLength(2));
    });

    test('is one at a time, and says which one is there', () async {
      final first = await twoSeats();

      final refusal = refusalOf(await hold([free[2]], key: 'second'));

      expect(refusal.status, 409);
      expect(refusal.isA('active-hold'), isTrue);
      expect(refusal.extras, {'holdId': first.holdId});
    });

    test('lasts until somebody lets it go', () async {
      final HoldApiModel(:holdId) = await twoSeats();
      final found = _valueOf(await booking.findHold(holdId));
      expect(found.status, HoldStatusApiModel.active);
      expect(found.seats, hasLength(2));

      expect(await booking.release(holdId), isA<Ok<void>>());

      final after = _valueOf(await booking.findHold(holdId));
      expect(after.status, HoldStatusApiModel.released);
      expect(after.seats, isEmpty);
      final refusal = refusalOf(await booking.release(holdId));
      expect(refusal.status, 409);
      expect(refusal.isA('conflict'), isTrue);
    });

    test('is refused when one of them is taken', () async {
      final refusal = refusalOf(await hold([taken.first], key: 'taken'));

      expect(refusal.status, 409);
      expect(refusal.isA('seat-unavailable'), isTrue);
      expect(refusal.detail, contains('Escolha outros.'));
    });

    test('is refused beyond what one person can buy', () async {
      final refusal = refusalOf(await hold(free.take(5).toList(), key: 'many'));

      expect(refusal.status, 422);
      expect(refusal.isA('business-rule'), isTrue);
      expect(refusal.detail, contains('até 4 assentos'));
    });

    test('is for who is in', () async {
      final result = await nobody.hold(
        event,
        free.take(2).toList(),
        key: 'first',
      );

      expect(_failureOf(result), isA<SessionEndedFailure>());
    });

    test('says when there is no such hold', () async {
      final refusal = refusalOf(
        await booking.findHold('00000000-0000-4000-8000-000000000000'),
      );

      expect(refusal.status, 404);
      expect(refusal.isA('not-found'), isTrue);
    });
  });

  test('gives a login for the code, and says who came in', () async {
    final given = _valueOf(await login.exchange(code));

    expect(given.accessToken, isNotEmpty);
    expect(given.expiresIn, 900);
    expect(given.refreshToken, isNotEmpty);
    expect(given.idToken.nonce, code.nonce);
    expect(given.idToken.name, 'Clara Cliente');
    expect(given.idToken.email, 'cliente@example.com');
  });

  test('gives another login for the one before', () async {
    final given = _valueOf(await login.exchange(code));
    final renewed = _valueOf(await login.renew(given.refreshToken));

    expect(renewed.accessToken, isNotEmpty);
    expect(renewed.expiresIn, 900);
    expect(renewed.idToken.name, 'Clara Cliente');
    expect(renewed.idToken.email, 'cliente@example.com');

    await login.end(renewed.refreshToken);
  });

  test('says when a login is worth nothing', () async {
    final failure = _failureOf(await login.renew('refresh_token-0'));

    expect(failure, isA<SessionEndedFailure>());
  });
}

T _valueOf<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Failed(:final failure) => fail('Got $failure'),
};

Failure _failureOf(Result<Object?> result) => switch (result) {
  Failed(:final failure) => failure,
  Ok(:final value) => fail('Got $value'),
};
