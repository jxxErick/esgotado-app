import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/models/seats_changed_api_model.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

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
        final request = http.Request(
          real.method,
          _site.resolve(await _inTheDemo('${real.address}')),
        );
        if (real.form.isNotEmpty) request.bodyFields = _filledIn(real.form);
        final answer = await DemoHttpClient().send(request);
        final body = <int>[];
        final time = FakeTime()..run(() => answer.stream.listen(body.addAll));
        await time.pass(const Duration(seconds: 30));

        expect(answer.statusCode, real.status);
        expect(answer.headers['content-type'], real.contentType);
        final said = utf8.decode(body);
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

/// The same address in the demo, where the same events go by other ids.
Future<String> _inTheDemo(String address) async {
  final demo = await _idsIn(DemoHttpClient());
  final recorded = await _idsIn(RecordedHttpClient());
  var translated = address;
  for (final MapEntry(key: title, value: id) in recorded.entries) {
    final itsId = demo[title] ?? fail('The demo has no $title');
    translated = translated.replaceAll(id, itsId);
  }
  return translated;
}

/// The same form in the demo, that has the same login for everybody.
Map<String, String> _filledIn(Map<String, String> form) => form.map(
  (name, value) => MapEntry(
    name,
    value.replaceAll(RegExp(r'^refresh_token-[1-9]$'), DemoLogin.refreshToken),
  ),
);

Future<Map<String, String>> _idsIn(http.Client client) async {
  final page = _valueOf(await _catalogOf(client).showcase(city: 'joao pessoa'));
  return {for (final event in page.events) event.title: event.id};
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
  late SeatStreamService seatStream;
  late LoginApiService login;

  setUp(() {
    final server = client();
    catalog = _catalogOf(server);
    final api = ApiHttpClient(inner: server, siteUrl: _site);
    booking = BookingApiService(http: api, signed: api);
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
