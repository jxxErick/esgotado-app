import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

import '../fakes/recorded_http_client.dart';
import 'json_shape.dart';

void main() {
  group('the real API, as recorded,', () {
    soldoutApiContract(RecordedHttpClient.new);
  });

  group('the demo', () {
    soldoutApiContract(DemoHttpClient.new);

    for (final real in Recording.all) {
      test('answers like the real API: ${real.name}', () async {
        final request = http.Request(
          real.method,
          _site.resolveUri(real.address),
        );
        final answer = await http.Response.fromStream(
          await DemoHttpClient().send(request),
        );

        expect(answer.statusCode, real.status);
        expect(answer.headers['content-type'], real.contentType);
        expect(
          shapeOf(jsonDecode(utf8.decode(answer.bodyBytes))),
          shapeOf(real.body),
        );
      });
    }
  });
}

final _site = Uri.https('esgotado.invalid');

/// What the app counts on, no matter who answers.
void soldoutApiContract(http.Client Function() client) {
  late CatalogApiService catalog;

  setUp(() {
    catalog = CatalogApiService(
      http: ApiHttpClient(inner: client(), siteUrl: _site),
    );
  });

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
}

T _valueOf<T>(Result<T> result) => switch (result) {
  Ok(:final value) => value,
  Failed(:final failure) => fail('Got $failure'),
};

Failure _failureOf(Result<Object?> result) => switch (result) {
  Failed(:final failure) => failure,
  Ok(:final value) => fail('Got $value'),
};
