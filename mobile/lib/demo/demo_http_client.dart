import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_events.dart';

typedef _Answer = ({int status, Map<String, Object?> body});

/// The server of the demo, which lives inside the app: the routes and the JSON
/// of the API, and nothing ever leaves the phone.
///
/// The contract test asks it what the real API was asked, and compares.
class DemoHttpClient extends http.BaseClient {
  static const _categories = {
    'SHOW',
    'FESTIVAL',
    'THEATER',
    'COMEDY',
    'SPORTS',
    'OTHER',
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final answer = switch ((request.method, request.url.path)) {
      ('GET', '/api/catalog/events') => _showcase(request.url.queryParameters),
      _ => _problem(
        HttpStatus.notFound,
        type: 'not-found',
        title: 'Não encontrado',
        detail: 'Esse endereço não existe.',
      ),
    };
    final isProblem = answer.status >= 400;
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(answer.body))),
      answer.status,
      request: request,
      headers: {
        HttpHeaders.contentTypeHeader: isProblem
            ? 'application/problem+json'
            : 'application/json',
        HttpHeaders.dateHeader: HttpDate.format(clock.now()),
      },
    );
  }

  _Answer _showcase(Map<String, String> query) {
    final text = (query['q'] ?? '').trim();
    final city = (query['city'] ?? '').trim();
    final category = query['category'];
    final page = int.tryParse(query['page'] ?? '0');
    final size = int.tryParse(query['size'] ?? '12');
    if (page == null || page < 0 || page > 1000) return _refused;
    if (size == null || size < 1 || size > 50) return _refused;
    if (category != null && !_categories.contains(category)) return _refused;
    if (text.length > 100 || city.length > 80) return _refused;

    final today = clock.now();
    final found = [
      for (final event in demoEvents)
        if ((category == null || event.category == category) &&
            (city.isEmpty || _plain(event.city) == _plain(city)) &&
            _plain('${event.title} ${event.venueName} ${event.city}')
                .contains(_plain(text)))
          event,
    ]..sort((a, b) => a.startsAt(today).compareTo(b.startsAt(today)));
    return (
      status: HttpStatus.ok,
      body: {
        'events': [
          for (final event in found.skip(page * size).take(size))
            event.toShowcaseJson(today),
        ],
        'page': page,
        'size': size,
        'totalEvents': found.length,
        'totalPages': (found.length / size).ceil(),
      },
    );
  }

  static final _Answer _refused = _problem(
    HttpStatus.badRequest,
    type: 'bad-request',
    title: 'Dados inválidos',
    detail: 'Confira os dados enviados.',
  );

  static _Answer _problem(
    int status, {
    required String type,
    required String title,
    required String detail,
  }) => (
    status: status,
    body: {
      'type': 'urn:soldout:problem:$type',
      'title': title,
      'status': status,
      'detail': detail,
    },
  );

  static const _accents = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ü': 'u',
    'ç': 'c',
  };

  /// "João" and "joao" are the same to the search, as in the catalog.
  static String _plain(String text) => text.toLowerCase().replaceAllMapped(
    RegExp('[áàâãéêíóôõúüç]'),
    (letter) => _accents[letter[0]] ?? '',
  );
}
