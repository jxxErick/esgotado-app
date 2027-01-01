import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:soldout/data/models/check_in_api_model.dart';
import 'package:soldout/data/models/check_in_event_api_model.dart';
import 'package:soldout/data/models/check_in_result_api_model.dart';
import 'package:soldout/data/models/event_category_api_model.dart';
import 'package:soldout/data/models/hold_api_model.dart';
import 'package:soldout/data/models/hold_status_api_model.dart';
import 'package:soldout/data/models/order_api_model.dart';
import 'package:soldout/data/models/order_status_api_model.dart';
import 'package:soldout/data/models/payment_method_api_model.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/models/seats_changed_api_model.dart';
import 'package:soldout/data/models/ticket_status_api_model.dart';
import 'package:soldout/data/models/ticket_type_api_model.dart';
import 'package:soldout/data/models/waiting_room_api_model.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/catalog_api_service.dart';
import 'package:soldout/data/services/check_in_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/http/authenticated_client.dart';
import 'package:soldout/data/services/login_api_service.dart';
import 'package:soldout/data/services/login_page_service.dart';
import 'package:soldout/data/services/payment_api_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_sample.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';

import '../fakes/fake_access_token_source.dart';
import '../fakes/fake_keycloak.dart';
import '../fakes/fake_time.dart';
import '../fakes/recorded_http_client.dart';
import 'json_shape.dart';

void main() {
  group('the real API, as recorded,', () {
    soldoutApiContract(
      RecordedHttpClient.new,
      code: (code: 'code-1', verifier: 'code_verifier-1', nonce: 'nonce-1'),
      gateCode: (code: 'code-3', verifier: 'code_verifier-2', nonce: 'nonce-2'),
      atTheGate: _recordedTickets,
    );
  });

  group('the demo', () {
    soldoutApiContract(
      DemoHttpClient.new,
      code: DemoLogin.customer.code,
      gateCode: DemoLogin.gate.code,
      atTheGate: _demoTickets,
    );

    for (final real in Recording.all) {
      test('answers like the real API: ${real.name}', () async {
        final demo = await _TheSameInTheDemo.open();
        final (:answer, :said) = await demo.ask(real);

        expect(answer.statusCode, real.status);
        // JSON is always in the same charset, and only some say which.
        expect(
          answer.headers['content-type'],
          real.contentType?.split(';').first,
        );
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

/// What the QR of each ticket says, at the gate of [_gated].
typedef TicketsAtTheGate = ({String whole, String half, String ofAnotherEvent});

const TicketsAtTheGate _recordedTickets = (
  whole: 'code-4',
  half: 'code-5',
  ofAnotherEvent: 'code-2',
);
final TicketsAtTheGate _demoTickets = (
  whole: DemoSample.whole.code,
  half: DemoSample.half.code,
  ofAnotherEvent: DemoSample.ofAnotherEvent.code,
);

/// The token of somebody who works there.
final String _gateToken = FakeKeycloak.tokenOf({
  'realm_access': {
    'roles': ['gate'],
  },
});

/// Asks the demo what the real API was asked. There the same things go by other
/// ids.
class _TheSameInTheDemo._(
  final http.Client _demo,
  final Map<String, String> _ids,
) {
  static Future<_TheSameInTheDemo> open() async {
    final demo = DemoHttpClient();
    final real = await _namesIn(RecordedHttpClient(), _recordedTickets);
    final same = await _namesIn(demo, _demoTickets);
    return _TheSameInTheDemo._(demo, {
      for (final MapEntry(key: name, value: id) in real.entries)
        id: same[name] ?? fail('The demo has no $name'),
    });
  }

  var _now = DateTime.now();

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
    if (real.isSigned) {
      final token = real.isOfTheGate ? _gateToken : 'of-the-demo';
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (real.key case final key?) request.headers['Idempotency-Key'] = key;
    if (real.pass case final pass?) {
      request.headers['X-Queue-Pass'] = _translated(pass);
    }
    if (real.form.isNotEmpty) request.bodyFields = _filledIn(real.form);
    if (real.json != null) request.body = _translated(jsonEncode(real.json));
    _now = _now.add(_waitUntil(real));
    final answer = await withClock(
      Clock.fixed(_now),
      () => _demo.send(request),
    );
    final body = <int>[];
    final time = FakeTime()..run(() => answer.stream.listen(body.addAll));
    await time.pass(const Duration(seconds: 30));
    return (answer: answer, said: utf8.decode(body));
  }

  /// Some seconds after the question before: the bank takes a moment to answer.
  /// The line of the demo takes much longer than that.
  static Duration _waitUntil(Recording real) => switch (real.body) {
    {'state': 'ADMITTED'} => _wholeLine,
    _ => const Duration(seconds: 2),
  };

  /// Holds and orders get their ids when they are made, and a pass is of who
  /// waited for it.
  void _learn(String real, String demo) {
    for (final name in ['holdId', 'orderId', 'pass']) {
      if ((_idIn(real, name), _idIn(demo, name)) case (
        final id?,
        final same?,
      )) {
        _ids[id] = same;
      }
    }
  }

  static String? _idIn(String text, String name) =>
      RegExp('"$name":"([^"]+)"').firstMatch(text)?[1];

  String _translated(String text) =>
      _ids.entries.fold(text, (text, id) => text.replaceAll(id.key, id.value));

  /// The demo has the same login for everybody.
  static Map<String, String> _filledIn(Map<String, String> form) => form.map(
    (name, value) => MapEntry(
      name,
      value.replaceAll(
        RegExp(r'^refresh_token-[1-9]$'),
        DemoLogin.customer.refreshToken,
      ),
    ),
  );

  /// The events by their titles, the seats of three of them by how they are
  /// (the first free one, the second free one, the first taken one…), what the
  /// person had already bought, and what the gate reads.
  static Future<Map<String, String>> _namesIn(
    http.Client client,
    TicketsAtTheGate tickets,
  ) async {
    final booking = _bookingOf(client);
    final catalog = _catalogOf(client);
    final names = {
      for (final page in [
        await catalog.showcase(city: 'joao pessoa'),
        await catalog.showcase(text: 'varanda'),
      ])
        for (final event in _valueOf(page).events) event.title: event.id,
    };
    for (final title in [_held, _ordered, _lined]) {
      final (:free, :taken) = await _seatsIn(booking, names[title] ?? title);
      names.addAll({
        for (final (index, id) in free.take(5).indexed)
          'free ${index + 1} in $title': id,
        if (title == _held) 'taken in $title': taken.first,
      });
    }
    final [bought] = _valueOf(await booking.orders());
    final gated = await _gatedIn(_gateOf(client));
    return names..addAll({
      'bought': bought.orderId,
      'gated': gated.eventId,
      'whole': tickets.whole,
      'half': tickets.half,
      'of another event': tickets.ofAnotherEvent,
    });
  }
}

/// The events whose seats are held, the ones that are paid for, the ones that
/// have a line before them, and the ones whose tickets are read.
const _held = 'Forró do Sertão';
const _ordered = 'Clássico da Praia';
const _lined = 'Festival da Varanda';
const _gated = 'Riso Solto';

/// More than the whole line of the demo, and less than a pass lasts.
const _wholeLine = Duration(minutes: 17);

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

BookingApiService _bookingOf(http.Client client) => BookingApiService(
  http: ApiHttpClient(inner: client, siteUrl: _site),
  signed: _signedOf(client),
);

CheckInApiService _gateOf(http.Client client, {String? token}) {
  final signed = _signedOf(client, token: token ?? _gateToken);
  return CheckInApiService(signed: signed, once: signed);
}

Future<CheckInEventApiModel> _gatedIn(CheckInApiService gate) async =>
    _valueOf(await gate.events()).firstWhere((it) => it.title == _gated);

/// With someone in.
ApiHttpClient _signedOf(http.Client client, {String token = 'a-token'}) =>
    ApiHttpClient(
      inner: AuthenticatedClient(
        tokens: FakeAccessTokenSource([token]),
        inner: client,
      ),
      siteUrl: _site,
    );

/// What the app counts on, no matter who answers. The [code] is one that the
/// login page of that server gave to a customer, and the [gateCode] to somebody
/// who works at the gate.
void soldoutApiContract(
  http.Client Function() client, {
  required LoginCode code,
  required LoginCode gateCode,
  required TicketsAtTheGate atTheGate,
}) {
  late CatalogApiService catalog;
  late BookingApiService booking;

  /// The same, with nobody in.
  late BookingApiService nobody;
  late PaymentApiService payments;
  late SeatStreamService seatStream;
  late LoginApiService login;
  late http.Client server;

  setUp(() {
    server = client();
    catalog = _catalogOf(server);
    final open = ApiHttpClient(inner: server, siteUrl: _site);
    booking = _bookingOf(server);
    nobody = BookingApiService(http: open, signed: open);
    payments = PaymentApiService(signed: _signedOf(server));
    seatStream = SeatStreamService(http: server, siteUrl: _site);
    login = LoginApiService(http: server, siteUrl: _site);
  });

  Future<String> anEvent() async =>
      _valueOf(await catalog.showcase(text: 'sertao')).events.first.id;

  ServerFailure refusalOf(Result<Object?> result) =>
      switch (_failureOf(result)) {
        final ServerFailure failure => failure,
        final other => fail('Got $other'),
      };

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

    test('says that nothing is left to pay for in one that is over', () async {
      final HoldApiModel(:holdId) = await twoSeats();
      await booking.release(holdId);

      final refusal = refusalOf(
        await booking.placeOrder(
          holdId,
          tickets: {free.first: .full},
          method: .pix,
        ),
      );

      expect(refusal.status, 409);
      expect(refusal.detail, 'Essa reserva já foi encerrada.');
    });
  });

  group('the line of an event', () {
    late String event;

    setUp(() async {
      event = _valueOf(await catalog.showcase(text: 'varanda')).events.first.id;
    });

    /// By then everybody ahead has gone in.
    Future<AdmittedApiModel> theTurn() async {
      await booking.joinLine(event);
      await booking.findInLine(event);
      final later = clock.now().add(_wholeLine);
      final answer = await withClock(
        Clock.fixed(later),
        () => booking.findInLine(event),
      );
      return _valueOf(answer) as AdmittedApiModel;
    }

    test('is told by the page of the event', () async {
      final details = _valueOf(await catalog.details(event));

      expect(details.title, _lined);
      expect(details.waitingRoomEnabled, isTrue);
    });

    test('gives a place, and says when to ask about it', () async {
      for (final answer in [
        await booking.joinLine(event),
        await booking.findInLine(event),
      ]) {
        final place = _valueOf(answer) as WaitingApiModel;
        expect(place.position, greaterThan(0));
        expect(place.estimatedWaitSeconds, greaterThan(0));
        expect(place.retryAfterSeconds, inInclusiveRange(1, 30));
      }
    });

    test('ends with a pass, and says until when', () async {
      final AdmittedApiModel(:pass, :passExpiresAt) = await theTurn();

      expect(pass, isNotEmpty);
      expect(passExpiresAt.isUtc, isTrue);
      expect(passExpiresAt.isAfter(DateTime.now()), isTrue);
    });

    test('lets nobody take seats without the pass', () async {
      final (:free, taken: _) = await _seatsIn(booking, event);

      final refusal = refusalOf(
        await booking.hold(event, [free.first], key: 'no-pass'),
      );

      expect(refusal.status, 403);
      expect(refusal.isA('queue-pass'), isTrue);
      expect(refusal.title, 'Fila virtual');
      expect(refusal.detail, startsWith('Este evento tem fila virtual'));
    });

    test('leads to the seats, for who has it', () async {
      final (:free, taken: _) = await _seatsIn(booking, event);
      final AdmittedApiModel(pass: code) = await theTurn();

      final held = _valueOf(
        await withClock(
          Clock.fixed(clock.now().add(_wholeLine)),
          () => booking.hold(event, [free.first], key: 'pass', pass: code),
        ),
      );

      expect(held.status, HoldStatusApiModel.active);
      expect(held.seats.single.seatId, free.first);
    });

    test('says when the person is not in it', () async {
      final refusal = refusalOf(await booking.findInLine(event));

      expect(refusal.status, 404);
      expect(refusal.isA('not-found'), isTrue);
    });

    test('is not there when the event has none', () async {
      final refusal = refusalOf(await booking.joinLine(await anEvent()));

      expect(refusal.status, 422);
      expect(refusal.isA('business-rule'), isTrue);
      expect(refusal.detail, contains('não tem fila'));
    });

    test('is for who is in', () async {
      expect(
        _failureOf(await nobody.joinLine(event)),
        isA<SessionEndedFailure>(),
      );
    });
  });

  group('paying for seats', () {
    late HoldApiModel held;

    setUp(() async {
      final page = _valueOf(await catalog.showcase(city: 'joao pessoa'));
      final event = page.events.firstWhere((it) => it.title == _ordered).id;
      final (:free, taken: _) = await _seatsIn(booking, event);
      held = _valueOf(
        await booking.hold(event, free.take(2).toList(), key: 'to-order'),
      );
    });

    int centsOf(double reais) => (reais * 100).round();

    /// One whole and one half, with the coupon, by Pix.
    Future<OrderApiModel> place() async => _valueOf<OrderApiModel>(
      await booking.placeOrder(
        held.holdId,
        tickets: {
          held.seats.first.seatId: .full,
          held.seats.last.seatId: .half,
        },
        method: .pix,
        coupon: 'ROCK10',
      ),
    );

    void expectToAddUp(TicketOptionApiModel option) {
      expect(
        centsOf(option.total),
        centsOf(option.unitPrice) + centsOf(option.serviceFee),
      );
    }

    test('starts with what each seat costs, whole and half', () {
      expect(held.coupon, isNull);
      for (final seat in held.seats) {
        final [whole, half] = seat.options;
        expect(whole.type, TicketTypeApiModel.full);
        expect(whole.unitPrice, seat.price);
        expect(half.type, TicketTypeApiModel.half);
        expect(half.unitPrice, seat.price / 2);
        seat.options.forEach(expectToAddUp);
      }
    });

    test('costs less with a coupon, however it is written', () async {
      final found = _valueOf(
        await booking.findHold(held.holdId, coupon: 'rock10'),
      );

      expect(found.coupon?.code, 'ROCK10');
      expect(found.coupon?.percentOff, 10);
      for (final (index, seat) in found.seats.indexed) {
        expect(seat.price, held.seats[index].price);
        for (final (type, option) in seat.options.indexed) {
          final before = held.seats[index].options[type];
          expect(option.type, before.type);
          expect(
            centsOf(option.unitPrice),
            closeTo(centsOf(before.unitPrice) * 0.9, 1),
          );
          expectToAddUp(option);
        }
      }
    });

    test('says in words that the coupon is worth nothing', () async {
      final refusal = refusalOf(
        await booking.findHold(held.holdId, coupon: 'NAOEXISTE'),
      );

      expect(refusal.status, 422);
      expect(refusal.isA('business-rule'), isTrue);
      expect(refusal.detail, 'O cupom NAOEXISTE não vale para este evento.');
    });

    test('gives an order with all that was asked for', () async {
      final order = await place();

      expect(order.holdId, held.holdId);
      expect(order.eventId, held.eventId);
      expect(order.eventTitle, _ordered);
      expect(order.startsAt.isUtc, isTrue);
      expect(order.status, OrderStatusApiModel.pendingPayment);
      expect(order.paymentMethod, PaymentMethodApiModel.pix);
      expect(order.expiresAt.isAfter(order.createdAt), isTrue);
      expect(order.ticketEmail, 'cliente@example.com');
      expect(order.items.map((item) => (item.seatId, item.ticketType)), [
        (held.seats.first.seatId, TicketTypeApiModel.full),
        (held.seats.last.seatId, TicketTypeApiModel.half),
      ]);
      expect(
        centsOf(order.totalAmount),
        order.items.fold(0, (sum, item) => sum + centsOf(item.total)),
      );
      expect(
        order.totalAmount,
        lessThan(held.seats.first.options.first.total * 1.5),
      );
    });

    test('gives the same order again, whatever is asked for', () async {
      final first = await place();
      final again = _valueOf(
        await booking.placeOrder(
          held.holdId,
          tickets: {for (final seat in held.seats) seat.seatId: .full},
          method: .card,
        ),
      );

      expect(again.orderId, first.orderId);
      expect(again.paymentMethod, PaymentMethodApiModel.pix);
      expect(again.totalAmount, first.totalAmount);
    });

    test('keeps the seats: from then on nobody lets them go', () async {
      await place();

      final refusal = refusalOf(await booking.release(held.holdId));

      expect(refusal.status, 409);
      expect(refusal.isA('conflict'), isTrue);
      expect(refusal.detail, 'Essa reserva já virou um pedido.');
    });

    test('puts the order on top of the others', () async {
      final before = _valueOf(await booking.orders());
      expect(before.map((it) => it.status), [OrderStatusApiModel.confirmed]);

      final order = await place();

      final after = _valueOf(await booking.orders());
      expect(after.map((it) => it.orderId), [
        order.orderId,
        before.single.orderId,
      ]);
    });

    test('says how an order is', () async {
      final order = await place();
      final [bought] = _valueOf(await booking.orders()).skip(1).toList();

      final waiting = _valueOf(await booking.findOrder(order.orderId));
      expect(waiting.status, OrderStatusApiModel.pendingPayment);
      final paid = _valueOf(await booking.findOrder(bought.orderId));
      expect(paid.status, OrderStatusApiModel.confirmed);
    });

    test('gives, a moment later, the code of the Pix', () async {
      final order = await place();

      final payment = _valueOf(
        await withClock(
          Clock(() => DateTime.now().add(const Duration(seconds: 2))),
          () => payments.paymentOf(order.orderId),
        ),
      );

      expect(payment.chargeId, isNotEmpty);
      expect(payment.pixCopyPaste, startsWith('000201'));
      expect(
        payment.pixCopyPaste,
        contains(order.totalAmount.toStringAsFixed(2)),
      );
    });

    test('says when there is no such order', () async {
      const nothing = '00000000-0000-4000-8000-000000000000';

      final order = refusalOf(await booking.findOrder(nothing));
      expect(order.status, 404);
      expect(order.detail, 'Pedido não encontrado.');
      final payment = refusalOf(await payments.paymentOf(nothing));
      expect(payment.status, 404);
      expect(payment.detail, 'Pagamento não encontrado.');
    });

    test('is for who is in', () async {
      expect(_failureOf(await nobody.orders()), isA<SessionEndedFailure>());
    });
  });

  group('the tickets', () {
    test('say all that the wallet and the gate need', () async {
      final tickets = _valueOf(await booking.tickets());

      expect(tickets, isNotEmpty);
      for (final ticket in tickets) {
        expect(ticket.eventId, isNotEmpty);
        expect(ticket.eventTitle, isNotEmpty);
        expect(ticket.venueName, isNotEmpty);
        expect(ticket.city, isNotEmpty);
        expect(ticket.startsAt.isUtc, isTrue);
        expect(ticket.sectorName, isNotEmpty);
        expect(ticket.row, isNotEmpty);
        expect(ticket.number, greaterThan(0));
        expect(ticket.ticketType, isNot(TicketTypeApiModel.unknown));
        expect(ticket.status, TicketStatusApiModel.valid);
        expect(ticket.checkedInAt, isNull);
        expect(ticket.code, isNotEmpty);
      }
    });

    test('are one for each seat that was bought', () async {
      final [bought] = _valueOf(await booking.orders());
      final tickets = _valueOf(await booking.tickets());

      expect({for (final it in tickets) it.eventTitle}, {bought.eventTitle});
      expect(
        {for (final it in tickets) (it.row, it.number, it.ticketType)},
        {for (final it in bought.items) (it.row, it.number, it.ticketType)},
      );
      expect({
        for (final it in tickets) it.ticketId,
      }, hasLength(tickets.length));
      expect({for (final it in tickets) it.code}, hasLength(tickets.length));
    });

    test('are for who is in', () async {
      expect(_failureOf(await nobody.tickets()), isA<SessionEndedFailure>());
    });
  });

  group('the gate', () {
    late CheckInApiService gate;
    late String event;

    setUp(() async {
      gate = _gateOf(server);
      event = (await _gatedIn(gate)).eventId;
    });

    Future<CheckInApiModel> read(String code, {String by = 'Portão A'}) async =>
        _valueOf<CheckInApiModel>(
          await gate.checkIn(code, eventId: event, gate: by),
        );

    test('has the events to work at, the soonest first', () async {
      final events = _valueOf(await gate.events());

      expect(events, isNotEmpty);
      for (final event in events) {
        expect(event.eventId, isNotEmpty);
        expect(event.venueName, isNotEmpty);
        expect(event.city, isNotEmpty);
        expect(event.startsAt.isUtc, isTrue);
      }
      final dates = [for (final event in events) event.startsAt];
      expect(dates, [...dates]..sort());
    });

    test('lets somebody in, and says to which seat', () async {
      final answer = await read(atTheGate.whole) as CheckedInApiModel;

      expect(answer.result, CheckInResultApiModel.valid);
      expect(answer.sectorName, isNotEmpty);
      expect(answer.row, isNotEmpty);
      expect(answer.number, greaterThan(0));
      expect(answer.ticketType, TicketTypeApiModel.full);
      expect(answer.checkedInAt.isUtc, isTrue);
      expect(answer.checkedInGate, 'Portão A');
    });

    test('says which ones need a document', () async {
      final answer = await read(atTheGate.half) as CheckedInApiModel;

      expect(answer.result, CheckInResultApiModel.valid);
      expect(answer.ticketType, TicketTypeApiModel.half);
    });

    test('lets nobody in twice, and says when and where it was', () async {
      final first = await read(atTheGate.whole) as CheckedInApiModel;

      final second =
          await read(atTheGate.whole, by: 'Portão B') as CheckedInApiModel;

      expect(second.result, CheckInResultApiModel.alreadyUsed);
      expect(second.checkedInAt, first.checkedInAt);
      expect(second.checkedInGate, 'Portão A');
      expect((second.row, second.number), (first.row, first.number));
    });

    test('tells the wallet who is in', () async {
      final entry = await read(atTheGate.whole) as CheckedInApiModel;

      final tickets = _valueOf(await booking.tickets());

      final used = tickets.singleWhere((ticket) => ticket.status == .used);
      expect(used.eventTitle, _gated);
      expect((used.row, used.number), (entry.row, entry.number));
      expect(used.checkedInAt, entry.checkedInAt);
      final valid = tickets.singleWhere((ticket) => ticket.status == .valid);
      expect(valid.checkedInAt, isNull);
    });

    test('says which event a ticket is for, when it is another', () async {
      final answer =
          await read(atTheGate.ofAnotherEvent) as NotCheckedInApiModel;

      expect(answer.reason, 'Este ingresso é de outro evento.');
      expect(answer.eventTitle, allOf(isNotEmpty, isNot(_gated)));
      expect(answer.startsAt?.isUtc, isTrue);
    });

    test('says that something else is no ticket', () async {
      final answer = await read('code-0') as NotCheckedInApiModel;

      expect(answer.reason, startsWith('Este QR não é um ingresso'));
      expect(answer.eventTitle, isNull);
    });

    test('says when there is no such event', () async {
      const nowhere = '00000000-0000-4000-8000-000000000000';
      final refusal = refusalOf(
        await gate.checkIn('code-0', eventId: nowhere, gate: 'Portão A'),
      );

      expect(refusal.status, 404);
      expect(refusal.isA('not-found'), isTrue);
    });

    test('is for who works there', () async {
      final customer = _gateOf(server, token: 'a-token');

      final refusals = [
        await customer.events(),
        await customer.checkIn(
          atTheGate.whole,
          eventId: event,
          gate: 'Portão A',
        ),
      ].map(refusalOf);

      expect(refusals.map((refusal) => refusal.status), [403, 403]);
      expect(refusals.every((refusal) => refusal.isA('forbidden')), isTrue);
    });

    test('is for who is in', () async {
      final open = ApiHttpClient(inner: server, siteUrl: _site);
      final nobody = CheckInApiService(signed: open, once: open);

      expect(_failureOf(await nobody.events()), isA<SessionEndedFailure>());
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

  test('says in the login who works at the gate', () async {
    final customer = _valueOf(await login.exchange(code));
    final worker = _valueOf(await login.exchange(gateCode));

    expect(customer.roles, isNot(contains('gate')));
    expect(worker.roles, contains('gate'));
    expect(worker.idToken.nonce, gateCode.nonce);
    expect(worker.idToken.name, 'Paula Portaria');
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
