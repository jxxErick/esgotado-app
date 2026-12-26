import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_seats.dart';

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

  /// Slow enough to be read, and fast enough to be noticed.
  static const _pace = Duration(seconds: 5);

  final Map<String, DemoEvent> _events = {
    for (final event in demoEvents) event.id: event,
  };
  final _seats = <String, DemoSeats>{};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final http.BaseRequest(:method, :url) = request;
    final answer = switch ((method, url.pathSegments)) {
      ('GET', ['api', 'catalog', 'events']) => _showcase(url.queryParameters),
      ('GET', ['api', 'catalog', 'events', final id]) => _of(
        id,
        (event) => _ok(event.toDetailsJson(clock.now())),
      ),
      ('GET', ['api', 'booking', 'events', final id, 'seats']) => _of(
        id,
        (event) => _ok(_seatsOf(event).toMapJson(clock.now())),
      ),
      ('GET', ['api', 'booking', 'events', final id, 'seats', 'stream']) => _of(
        id,
        (event) => _live(_seatsOf(event)),
      ),
      ('POST', ['auth', 'realms', 'soldout', ..., 'token']) => _login(
        Uri.splitQueryString(await request.finalize().bytesToString()),
      ),
      ('POST', ['auth', 'realms', 'soldout', ..., 'logout']) => _nothing,
      _ => _notFound('Esse endereço não existe.'),
    };
    return http.StreamedResponse(
      answer.body,
      answer.status,
      request: request,
      headers: {
        HttpHeaders.contentTypeHeader: ?answer.type,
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
        if (event.isFoundBy(text: text, city: city, category: category)) event,
    ]..sort((a, b) => a.startsAt(today).compareTo(b.startsAt(today)));
    return _ok({
      'events': [
        for (final event in found.skip(page * size).take(size))
          event.toShowcaseJson(today),
      ],
      'page': page,
      'size': size,
      'totalEvents': found.length,
      'totalPages': (found.length / size).ceil(),
    });
  }

  _Answer _of(String eventId, _Answer Function(DemoEvent event) answer) =>
      switch (_events[eventId]) {
        final event? => answer(event),
        null => _notFound('Evento não encontrado.'),
      };

  _Answer _login(Map<String, String> form) => switch (form) {
    {'grant_type': 'authorization_code'} => _ok(
      DemoLogin.toJson(isRenewal: false),
    ),
    {'grant_type': 'refresh_token', 'refresh_token': DemoLogin.refreshToken} =>
      _ok(DemoLogin.toJson(isRenewal: true)),
    _ => _say(HttpStatus.badRequest, 'application/json', {
      'error': 'invalid_grant',
      'error_description': 'Invalid refresh token',
    }),
  };

  _Answer get _nothing =>
      (status: HttpStatus.noContent, type: null, body: const Stream.empty());

  DemoSeats _seatsOf(DemoEvent event) =>
      _seats.putIfAbsent(event.id, () => DemoSeats(event));

  /// Things only happen while there is somebody to see them.
  _Answer _live(DemoSeats seats) => (
    status: HttpStatus.ok,
    type: 'text/event-stream',
    body: Stream.periodic(
      _pace,
      (_) => utf8.encode(switch (seats.change()) {
        final change? => 'event:seats-changed\ndata: ${jsonEncode(change)}\n\n',
        null => ':keep-alive\n\n',
      }),
    ),
  );

  _Answer _ok(Map<String, Object?> json) =>
      _say(HttpStatus.ok, 'application/json', json);

  _Answer _notFound(String detail) => _problem(
    HttpStatus.notFound,
    type: 'not-found',
    title: 'Não encontrado',
    detail: detail,
  );

  _Answer get _refused => _problem(
    HttpStatus.badRequest,
    type: 'bad-request',
    title: 'Dados inválidos',
    detail: 'Confira os dados enviados.',
  );

  _Answer _problem(
    int status, {
    required String type,
    required String title,
    required String detail,
  }) => _say(status, 'application/problem+json', {
    'type': 'urn:soldout:problem:$type',
    'title': title,
    'status': status,
    'detail': detail,
  });

  _Answer _say(int status, String type, Map<String, Object?> json) => (
    status: status,
    type: type,
    body: Stream.value(utf8.encode(jsonEncode(json))),
  );
}

typedef _Answer = ({int status, String? type, Stream<List<int>> body});
