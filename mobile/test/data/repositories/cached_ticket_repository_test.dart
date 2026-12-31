import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/cached_ticket_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/models/wallet.dart';

void main() {
  final today = DateTime.utc(2027, 1, 10, 21, 2);
  final rock = DateTime.utc(2027, 1, 17);
  final comedy = DateTime.utc(2027, 1, 29, 23, 30);

  late AppDatabase database;

  /// What the server says, one for each question. After the last one there is
  /// no internet.
  late List<FutureOr<http.Response>> answers;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    answers = [];
  });

  /// As the app has it each time that it opens.
  CachedTicketRepository tickets() {
    final api = ApiHttpClient(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      inner: MockClient((request) async {
        expect('${request.method} ${request.url.path}', _question);
        if (answers.isEmpty) throw http.ClientException('No internet here');
        return await answers.removeAt(0);
      }),
    );
    return CachedTicketRepository(
      booking: BookingApiService(http: api, signed: api),
      database: database,
      clock: ServerClock(),
    );
  }

  Map<String, Object?> ticket(
    String id, {
    String event = 'Noite do Rock',
    DateTime? startsAt,
    String type = 'FULL',
    String status = 'VALID',
    DateTime? checkedInAt,
  }) => {
    'ticketId': id,
    'orderId': 'order-1',
    'eventId': event.toLowerCase(),
    'eventTitle': event,
    'venueName': 'Arena Recife',
    'city': 'Recife',
    'startsAt': (startsAt ?? rock).toIso8601String(),
    'sectorName': 'Cadeira Inferior',
    'row': id[0],
    'number': int.parse(id.substring(1)),
    'ticketType': type,
    'code': 'code-of-$id',
    'status': status,
    'checkedInAt': checkedInAt?.toIso8601String(),
  };

  http.Response all(List<Map<String, Object?>> tickets) =>
      http.Response.bytes(utf8.encode(jsonEncode(tickets)), 200);

  Future<Wallet> kept() => tickets().watch().first;

  List<String> codesIn(Wallet wallet) => [
    for (final event in wallet.events)
      for (final ticket in event.tickets) ticket.code,
  ];

  test('before the first answer there is nothing, nor an hour', () async {
    expect(await kept(), const Wallet());
  });

  test('keeps all that the screen of a ticket shows', () async {
    final at = DateTime.utc(2027, 1, 16, 23, 14);
    answers = [
      all([ticket('C8', type: 'HALF', status: 'USED', checkedInAt: at)]),
    ];

    await withClock(Clock.fixed(today), () => tickets().refresh());

    expect(
      await kept(),
      Wallet(
        updatedAt: today,
        events: [
          EventTickets(
            eventId: 'noite do rock',
            title: 'Noite do Rock',
            venueName: 'Arena Recife',
            city: 'Recife',
            startsAt: rock,
            tickets: [
              Ticket(
                id: 'C8',
                sector: 'Cadeira Inferior',
                row: 'C',
                number: 8,
                type: .half,
                status: .used,
                code: 'code-of-C8',
                usedAt: at,
              ),
            ],
          ),
        ],
      ),
    );
  });

  test('puts together the ones of each event, the soonest first', () async {
    answers = [
      all([
        ticket('A1', event: 'Riso Solto', startsAt: comedy),
        ticket('C7'),
        ticket('B2', event: 'Riso Solto', startsAt: comedy),
        // At the same hour as another event, and bought in between.
        ticket('D1', event: 'Sarau'),
        ticket('C8'),
      ]),
    ];

    await tickets().refresh();

    final wallet = await kept();
    expect(
      {
        for (final event in wallet.events)
          event.title: [
            for (final ticket in event.tickets) '${ticket.row}${ticket.number}',
          ],
      },
      {
        'Noite do Rock': ['C7', 'C8'],
        'Sarau': ['D1'],
        'Riso Solto': ['A1', 'B2'],
      },
    );
  });

  test('what only the server knows of is nothing that it is not', () async {
    answers = [
      all([ticket('C7', type: 'COURTESY', status: 'SUSPENDED')]),
    ];

    await tickets().refresh();

    final kept = (await tickets().watch().first).events.single.tickets.single;
    expect(kept.type, TicketType.unknown);
    expect(kept.status, TicketStatus.unknown);
  });

  test('having none is an answer too, and has its hour', () async {
    answers = [all(const [])];

    await withClock(Clock.fixed(today), () => tickets().refresh());

    expect(await kept(), Wallet(updatedAt: today));
  });

  test('without internet, the ones of before are still there', () async {
    answers = [
      all([ticket('C7')]),
    ];
    await withClock(Clock.fixed(today), () => tickets().refresh());

    final answer = await withClock(
      Clock.fixed(today.add(const Duration(days: 6))),
      () => tickets().refresh(),
    );

    expect(answer, isA<Failed<void>>());
    expect((answer as Failed).failure, isA<OfflineFailure>());
    final wallet = await kept();
    expect(codesIn(wallet), ['code-of-C7']);
    expect(wallet.updatedAt, today);
  });

  test('tells whoever watches when something changes', () async {
    final repository = tickets();
    final seen = <List<String>>[];
    final watching = repository.watch().listen(
      (wallet) => seen.add(codesIn(wallet)),
    );
    addTearDown(watching.cancel);
    answers = [
      all([ticket('C7')]),
      all([ticket('C7'), ticket('C8')]),
    ];

    await repository.watch().first;
    await repository.refresh();
    await repository.refresh();
    await repository.watch().first;

    expect(seen, [
      isEmpty,
      ['code-of-C7'],
      ['code-of-C7', 'code-of-C8'],
    ]);
  });

  test('an answer that comes after a newer one is too late', () async {
    final slow = Completer<http.Response>();
    answers = [
      slow.future,
      all([ticket('C7'), ticket('C8')]),
    ];
    final repository = tickets();

    final first = repository.refresh();
    await repository.refresh();
    slow.complete(all([ticket('C7')]));
    await first;

    expect(codesIn(await kept()), ['code-of-C7', 'code-of-C8']);
  });

  group('when the person leaves', () {
    test('there is nothing left, nor an hour', () async {
      answers = [
        all([ticket('C7')]),
      ];
      final repository = tickets();
      await repository.refresh();

      await repository.forget();

      expect(await kept(), const Wallet());
    });

    test('an answer on its way finds nobody', () async {
      final slow = Completer<http.Response>();
      answers = [slow.future];
      final repository = tickets();

      final asking = repository.refresh();
      await repository.forget();
      slow.complete(all([ticket('C7')]));
      await asking;

      expect(await kept(), const Wallet());
    });

    test('the city that they chose is of the phone', () async {
      await database
          .into(database.settings)
          .insert(SettingsCompanion.insert(name: 'city', value: 'Recife'));

      await tickets().forget();

      expect(await database.select(database.settings).get(), hasLength(1));
    });
  });

  group('a database that does not work', () {
    setUp(() => database.customStatement('DROP TABLE cached_tickets'));

    test('is told, and is not an empty wallet for good', () async {
      answers = [
        all([ticket('C7')]),
      ];

      final answer = await tickets().refresh();

      expect((answer as Failed).failure, isA<NotKeptFailure>());
      expect(await kept(), const Wallet());
    });

    test('does not keep anybody from leaving', () async {
      await expectLater(tickets().forget(), completes);
    });
  });
}

const _question = 'GET /api/booking/tickets';
