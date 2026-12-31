import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_holds.dart';
import 'package:soldout/demo/demo_lines.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_memory.dart';
import 'package:soldout/demo/demo_orders.dart';
import 'package:soldout/demo/demo_seats.dart';

/// The server of the demo, which lives inside the app: the routes and the JSON
/// of the API, and nothing ever leaves the phone.
///
/// The contract test asks it what the real API was asked, and compares.
class DemoHttpClient({
  /// Without it, everything starts over when the app does.
  final DemoMemory? _memory,

  /// The switch that puts this server out of reach, as if the phone had no
  /// internet. Without it, there always is.
  final ValueNotifier<bool>? _internet,
}) extends http.BaseClient {
  this {
    final memory = _memory?.read();
    if (memory case {'hasInternet': false}) _internet?.value = false;
    if (memory case {'lines': final Map<String, Object?> lines}) {
      _lines.recall(lines);
    }
    _internet?.addListener(_remember);
    if (memory case {
      'holds': final List<Object?> holds,
      'orders': final List<Object?> orders,
    }) {
      _holds.recall(holds, seatsOf: _seatsIn);
      _orders.recall(orders, seatsOf: _seatsIn);
    } else {
      for (final event in demoEvents.where((it) => it.bought.isNotEmpty)) {
        _orders.remember(event, _seatsOf(event).withIds(event.boughtSeatIds));
      }
    }
  }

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
  final _lines = DemoLines();
  final _holds = DemoHolds();
  late final _orders = DemoOrders(_holds);

  /// For whoever does not want to wait to see how a line ends.
  void hurryLines() {
    _lines.hurry();
    _remember();
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_internet?.value == false) {
      throw const SocketException('Network is unreachable');
    }
    final http.BaseRequest(:method, :url) = request;
    _catchUp();
    final answer = switch ((method, url.pathSegments)) {
      ('GET', ['api', 'catalog', 'events']) => _showcase(url.queryParameters),
      ('GET', ['api', 'catalog', 'events', final id]) => _of(
        id,
        (event) => DemoAnswer.json(event.toDetailsJson(clock.now())),
      ),
      ('GET', ['api', 'booking', 'events', final id, 'seats']) => _of(
        id,
        (event) => DemoAnswer.json(_seatsOf(event).toMapJson(clock.now())),
      ),
      ('GET', ['api', 'booking', 'events', final id, 'seats', 'stream']) => _of(
        id,
        (event) => _live(_seatsOf(event)),
      ),
      (
        _,
        [
              'api',
              'booking',
              'waiting-room' || 'holds' || 'orders' || 'tickets',
              ...,
            ] ||
            ['api', 'payments', ...],
      )
          when !request.headers.containsKey(HttpHeaders.authorizationHeader) =>
        _nobody,
      ('POST', ['api', 'booking', 'waiting-room', final id, 'join']) => _of(
        id,
        _lines.join,
      ),
      ('GET', ['api', 'booking', 'waiting-room', final id]) => _of(
        id,
        _lines.find,
      ),
      ('POST', ['api', 'booking', 'holds']) => _hold(
        jsonDecode(await request.finalize().bytesToString()),
        key: request.headers['Idempotency-Key'],
        pass: request.headers['X-Queue-Pass'],
      ),
      ('GET', ['api', 'booking', 'holds', final id]) => _holds.find(
        id,
        coupon: url.queryParameters['coupon'],
      ),
      ('DELETE', ['api', 'booking', 'holds', final id]) => _holds.release(id),
      ('POST', ['api', 'booking', 'orders']) => _orders.place(
        jsonDecode(await request.finalize().bytesToString()),
      ),
      ('GET', ['api', 'booking', 'orders']) => _orders.all(),
      ('GET', ['api', 'booking', 'orders', final id]) => _orders.find(id),
      ('GET', ['api', 'booking', 'tickets']) => _orders.tickets(),
      ('GET', ['api', 'payments', 'orders', final id]) => _orders.paymentOf(id),
      ('POST', ['auth', 'realms', 'soldout', ..., 'token']) => _login(
        Uri.splitQueryString(await request.finalize().bytesToString()),
      ),
      ('POST', ['auth', 'realms', 'soldout', ..., 'logout']) =>
        const DemoAnswer(HttpStatus.noContent),
      _ => DemoAnswer.notFound('Esse endereço não existe.'),
    };
    _remember();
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

  void _remember() => _memory?.write({
    'lines': _lines.toMemory(),
    'holds': _holds.toMemory(),
    'orders': _orders.toMemory(),
    'hasInternet': _internet?.value ?? true,
  });

  DemoAnswer _showcase(Map<String, String> query) {
    final text = (query['q'] ?? '').trim();
    final city = (query['city'] ?? '').trim();
    final category = query['category'];
    final page = int.tryParse(query['page'] ?? '0');
    final size = int.tryParse(query['size'] ?? '12');
    if (page == null || page < 0 || page > 1000) return DemoAnswer.refused();
    if (size == null || size < 1 || size > 50) return DemoAnswer.refused();
    if (category != null && !_categories.contains(category)) {
      return DemoAnswer.refused();
    }
    if (text.length > 100 || city.length > 80) return DemoAnswer.refused();

    final today = clock.now();
    final found = [
      for (final event in demoEvents)
        if (event.isFoundBy(text: text, city: city, category: category)) event,
    ]..sort((a, b) => a.startsAt(today).compareTo(b.startsAt(today)));
    return DemoAnswer.json({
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

  DemoAnswer _of(String eventId, DemoAnswer Function(DemoEvent event) answer) =>
      switch (_events[eventId]) {
        final event? => answer(event),
        null => DemoAnswer.notFound('Evento não encontrado.'),
      };

  DemoSeats _seatsOf(DemoEvent event) =>
      _seats.putIfAbsent(event.id, () => DemoSeats(event));

  /// Null for an event that only an older version of the app had.
  DemoSeats? _seatsIn(String eventId) => switch (_events[eventId]) {
    final event? => _seatsOf(event),
    null => null,
  };

  /// Things only happen while there is somebody to see them.
  DemoAnswer _live(DemoSeats seats) => DemoAnswer(
    HttpStatus.ok,
    type: 'text/event-stream',
    body: Stream.multi((watcher) {
      void say(String text) => watcher.add(utf8.encode('$text\n\n'));
      final changes = seats.changes.listen(
        (change) => say('event:seats-changed\ndata: ${jsonEncode(change)}'),
      );
      final pace = Timer.periodic(_pace, (_) {
        _catchUp();
        if (!seats.change()) say(':keep-alive');
      });
      watcher.onCancel = () {
        pace.cancel();
        return changes.cancel();
      };
    }),
  );

  /// What was bound to happen since somebody last asked.
  void _catchUp() {
    _orders.settle();
    _holds.endLate();
  }

  DemoAnswer _hold(
    Object? body, {
    required String? key,
    required String? pass,
  }) => switch (body) {
    {'eventId': final String eventId, 'seatIds': final List<Object?> seatIds}
        when key != null =>
      _of(
        eventId,
        // The key comes first: what was held once does not take another pass.
        (event) =>
            _holds.again(key) ??
            _lines.stop(event, pass: pass) ??
            _holds.hold(_seatsOf(event), seatIds.cast(), key: key),
      ),
    _ => DemoAnswer.refused(),
  };

  DemoAnswer _login(Map<String, String> form) => switch (form) {
    {'grant_type': 'authorization_code'} => DemoAnswer.json(
      DemoLogin.toJson(isRenewal: false),
    ),
    {'grant_type': 'refresh_token', 'refresh_token': DemoLogin.refreshToken} =>
      DemoAnswer.json(DemoLogin.toJson(isRenewal: true)),
    _ => DemoAnswer.json(status: HttpStatus.badRequest, {
      'error': 'invalid_grant',
      'error_description': 'Invalid refresh token',
    }),
  };

  DemoAnswer get _nobody => DemoAnswer.problem(
    HttpStatus.unauthorized,
    type: 'unauthenticated',
    title: 'Não autenticado',
    detail: 'Entre na sua conta para continuar.',
  );
}
