import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/demo/demo_account.dart';
import 'package:soldout/demo/demo_answer.dart';
import 'package:soldout/demo/demo_bank.dart';
import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_gate.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_memory.dart';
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

  /// While it is on, everybody wants a seat at the same time.
  final ValueNotifier<bool>? _crowd,
}) extends http.BaseClient {
  this {
    final memory = _memory?.read();
    if (memory case {'hasInternet': false}) _internet?.value = false;
    _internet?.addListener(_remember);
    if (memory case {
      'accounts': final Map<String, Object?> accounts,
      'gate': final Map<String, Object?> entries,
    }) {
      for (final account in _accounts) {
        account.recall(accounts[account.who.username], seatsOf: _seatsIn);
      }
      _gate.recall(entries);
    } else {
      final buyer = _accountOf(.customer);
      for (final event in demoEvents.where((it) => it.bought.isNotEmpty)) {
        buyer.orders.remember(
          event,
          _seatsOf(event).withIds(event.boughtSeatIds),
        );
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
  final List<DemoAccount> _accounts = [
    for (final who in DemoLogin.values) DemoAccount(who),
  ];
  late final _gate = DemoGate(
    issued: () => _accounts.expand((account) => account.orders.issued),
    seatsOf: _seatsOf,
  );

  /// Where what this server charges is paid.
  late final bank = DemoBank(
    orderOf: (chargeId) => _accounts
        .map((account) => account.orders.withCharge(chargeId))
        .nonNulls
        .firstOrNull,
    onPaid: _remember,
  );

  /// For whoever does not want to wait to see how a line ends.
  void hurryLines() {
    for (final account in _accounts) {
      account.lines.hurry();
    }
    _remember();
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_internet?.value == false) {
      throw const SocketException('Network is unreachable');
    }
    final http.BaseRequest(:method, :url) = request;
    _catchUp();
    final token = request.headers[HttpHeaders.authorizationHeader];
    final me = _accountOf(.ofToken(token));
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
              'waiting-room' || 'holds' || 'orders' || 'tickets' || 'check-ins',
              ...,
            ] ||
            ['api', 'payments', ...],
      )
          when token == null =>
        _nobody,
      ('POST', ['api', 'booking', 'waiting-room', final id, 'join']) => _of(
        id,
        me.lines.join,
      ),
      ('GET', ['api', 'booking', 'waiting-room', final id]) => _of(
        id,
        me.lines.find,
      ),
      ('POST', ['api', 'booking', 'holds']) => _hold(
        jsonDecode(await request.finalize().bytesToString()),
        by: me,
        key: request.headers['Idempotency-Key'],
        pass: request.headers['X-Queue-Pass'],
      ),
      ('GET', ['api', 'booking', 'holds', final id]) => me.holds.find(
        id,
        coupon: url.queryParameters['coupon'],
      ),
      ('DELETE', ['api', 'booking', 'holds', final id]) => me.holds.release(id),
      ('POST', ['api', 'booking', 'orders']) => me.orders.place(
        jsonDecode(await request.finalize().bytesToString()),
      ),
      ('GET', ['api', 'booking', 'orders']) => me.orders.all(),
      ('GET', ['api', 'booking', 'orders', final id]) => me.orders.find(id),
      ('GET', ['api', 'booking', 'tickets']) => me.orders.tickets(
        entryOf: _gate.entryOf,
      ),
      ('GET', ['api', 'payments', 'orders', final id]) => me.orders.paymentOf(
        id,
      ),
      (_, ['api', 'booking', 'check-ins', ...]) when me.who != .gate =>
        _notTheirs,
      ('GET', ['api', 'booking', 'check-ins', 'events']) => _gateEvents(),
      ('POST', ['api', 'booking', 'check-ins']) => _checkIn(
        jsonDecode(await request.finalize().bytesToString()),
      ),
      ('POST', ['auth', 'realms', 'soldout', ..., 'token']) => _login(
        Uri.splitQueryString(await request.finalize().bytesToString()),
      ),
      ('POST', ['auth', 'realms', 'soldout', ..., 'logout']) =>
        const DemoAnswer(HttpStatus.noContent),
      _ => DemoAnswer.notFound('Esse endereço não existe.'),
    };
    _remember();
    if (answer.isLost) {
      throw http.ClientException('The connection was closed', url);
    }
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
    'accounts': {
      for (final account in _accounts) account.who.username: account.toMemory(),
    },
    'gate': _gate.toMemory(),
    'hasInternet': _internet?.value ?? true,
  });

  DemoAccount _accountOf(DemoLogin who) =>
      _accounts.firstWhere((account) => account.who == who);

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
      for (final event in _soonestFirst(today))
        if (event.isFoundBy(text: text, city: city, category: category)) event,
    ];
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

  static List<DemoEvent> _soonestFirst(DateTime today) =>
      [...demoEvents]
        ..sort((a, b) => a.startsAt(today).compareTo(b.startsAt(today)));

  /// Nothing in the demo is over, so the gate could work at all of them.
  DemoAnswer _gateEvents() {
    final today = clock.now();
    return DemoAnswer.json([
      for (final event in _soonestFirst(today)) event.toGateJson(today),
    ]);
  }

  DemoAnswer _checkIn(Object? body) => switch (body) {
    {
      'eventId': final String eventId,
      'gate': final String gate,
      'code': final String code,
    } =>
      switch (_events[eventId]) {
        final event? => _gate.checkIn(code, event: event, gate: gate),
        null => DemoAnswer.notFound('Não há vendas abertas para esse evento.'),
      },
    _ => DemoAnswer.refused(),
  };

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
      late Timer pace;
      var isOver = false;
      void goOn() {
        final isCrowded = _crowd?.value ?? false;
        pace = Timer(isCrowded && !isOver ? seats.rush : _pace, () {
          _catchUp();
          isOver = !seats.change(isCrowded: isCrowded);
          if (isOver) say(':keep-alive');
          goOn();
        });
      }

      goOn();
      watcher.onCancel = () {
        pace.cancel();
        return changes.cancel();
      };
    }),
  );

  void _catchUp() {
    for (final account in _accounts) {
      account.catchUp();
    }
  }

  DemoAnswer _hold(
    Object? body, {
    required DemoAccount by,
    required String? key,
    required String? pass,
  }) => switch (body) {
    {'eventId': final String eventId, 'seatIds': final List<Object?> seatIds}
        when key != null =>
      _of(
        eventId,
        // The key comes first: what was held once does not take another pass.
        (event) =>
            by.holds.again(key) ??
            by.lines.stop(event, pass: pass) ??
            by.holds.hold(_seatsOf(event), seatIds.cast(), key: key),
      ),
    _ => DemoAnswer.refused(),
  };

  DemoAnswer _login(Map<String, String> form) {
    final isRenewal = form['grant_type'] == 'refresh_token';
    final who = isRenewal
        ? DemoLogin.withRefreshToken(form['refresh_token'])
        : DemoLogin.withCode(form['code']);
    return who == null
        ? DemoAnswer.json(status: HttpStatus.badRequest, {
            'error': 'invalid_grant',
            'error_description': 'Invalid refresh token',
          })
        : DemoAnswer.json(who.toJson(isRenewal: isRenewal));
  }

  DemoAnswer get _nobody => DemoAnswer.problem(
    HttpStatus.unauthorized,
    type: 'unauthenticated',
    title: 'Não autenticado',
    detail: 'Entre na sua conta para continuar.',
  );

  DemoAnswer get _notTheirs => DemoAnswer.problem(
    HttpStatus.forbidden,
    type: 'forbidden',
    title: 'Acesso negado',
    detail: 'Sua conta não tem permissão para isso.',
  );
}
