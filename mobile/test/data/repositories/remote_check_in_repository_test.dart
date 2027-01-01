import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/remote_check_in_repository.dart';
import 'package:soldout/data/services/check_in_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';

import '../../fakes/fake_time.dart';

void main() {
  late DateTime now;
  late _Server server;
  late RemoteCheckInRepository checkIns;

  /// Somebody at a gate, with a phone.
  RemoteCheckInRepository aPhone() {
    ApiHttpClient client(Future<http.Response> Function(http.Request) answer) =>
        ApiHttpClient(
          siteUrl: Uri.parse('https://esgotado.invalid'),
          inner: MockClient(answer),
        );
    return RemoteCheckInRepository(
      clock: ServerClock(),
      api: CheckInApiService(
        signed: client(server.list),
        once: client(server.read),
      ),
    );
  }

  setUp(() {
    now = DateTime.utc(2027, 1, 16, 23, 14);
    server = _Server();
    checkIns = aPhone();
  });

  Object outcomeOf<T>(Result<T> result) => switch (result) {
    Ok(:final value) => value as Object,
    Failed(:final failure) => failure,
  };

  Future<Object> read(
    String code, {
    RemoteCheckInRepository? phone,
    String gate = 'Portão B',
  }) => withClock(
    Clock(() => now),
    () async => outcomeOf(
      await (phone ?? checkIns).checkIn(code, eventId: 'rock', gate: gate),
    ),
  );

  group('reading a ticket', () {
    test('says which seat it opens, the first time', () async {
      expect(await read('c8'), const ValidCheckIn(ticket: c8));

      expect(server.asked, [
        {'eventId': 'rock', 'gate': 'Portão B', 'code': 'c8'},
      ]);
    });

    test('says when and where it was used, the second time', () async {
      await read('c8', gate: 'Portão A');
      now = now.add(const Duration(minutes: 1));

      expect(
        await read('c8'),
        AlreadyUsedCheckIn(
          ticket: c8,
          enteredAt: DateTime.utc(2027, 1, 16, 23, 14),
          gate: 'Portão A',
        ),
      );
    });

    test('says which event it is for, when it is another', () async {
      server.answers['forro'] = {
        'result': 'INVALID',
        'reason': 'Este ingresso é de outro evento.',
        'eventTitle': 'Forró do Sertão',
        'startsAt': '2027-01-24T01:00:00Z',
      };

      expect(
        await read('forro'),
        InvalidCheckIn(
          reason: 'Este ingresso é de outro evento.',
          otherEvent: (
            title: 'Forró do Sertão',
            startsAt: DateTime.utc(2027, 1, 24, 1),
          ),
        ),
      );
    });

    test('says why, when it is no ticket', () async {
      server.answers['menu'] = {'result': 'INVALID', 'reason': 'É falso.'};

      expect(await read('menu'), const InvalidCheckIn(reason: 'É falso.'));
    });

    test('an answer that the app never heard of lets nobody in', () async {
      server.answers['c8'] = {'result': 'BLOCKED', 'reason': 'Foi cancelado.'};

      expect(await read('c8'), const InvalidCheckIn(reason: 'Foi cancelado.'));
    });

    test('what is too long to be a ticket is not one', () async {
      server.refusal = (400, {'code': 'tamanho deve ser entre 0 e 4096'});

      expect(await read('9' * 4097), const InvalidCheckIn());
    });
  });

  group('with no answer', () {
    for (final (what, loss) in <(String, _Loss)>[
      ('lost on the way there', .before),
      ('lost on the way back', .after),
      ('that the gateway gave up on', .badGateway),
    ]) {
      test('a reading $what is known by nobody', () async {
        server.loss = loss;

        expect(await read('c8'), const UnansweredCheckIn());
      });
    }

    test('a server in trouble says so itself', () async {
      server.loss = .trouble;

      expect(
        await read('c8'),
        const UnansweredCheckIn(reason: 'Algo deu errado do nosso lado.'),
      );
    });

    test('an answer that makes no sense is none', () async {
      server.loss = .nonsense;

      expect(await read('c8'), isA<UnansweredCheckIn>());
    });

    test('an event that is not on sale has no ticket to read', () async {
      server.refusal = (404, const {});

      expect(
        await read('c8'),
        const UnansweredCheckIn(reason: 'Não deu: 404.'),
      );
    });

    test('nobody waits more than 8 seconds at a door', () async {
      server.loss = .silence;
      final time = FakeTime();
      final outcome = time.run(
        () => Outcome(checkIns.checkIn('c8', eventId: 'rock', gate: 'B')),
      );

      await time.pass(const Duration(milliseconds: 7900));
      expect(outcome.value, isNull);

      await time.pass(const Duration(milliseconds: 100));
      expect(outcomeOf(outcome.value!), const UnansweredCheckIn());
    });
  });

  group('the next reading of one that got no answer', () {
    /// The ticket got to the server, and its answer did not get here.
    Future<void> goInUnheard({String gate = 'Portão B'}) async {
      server.loss = .after;
      await read('c8', gate: gate);
      server.loss = null;
      now = now.add(const Duration(minutes: 1));
    }

    test('is for a person to judge, when it did count', () async {
      final firstTime = now;
      await goInUnheard();

      expect(await read('c8'), DoubtfulCheckIn(ticket: c8, readAt: firstTime));
    });

    test('is valid, when it did not', () async {
      server.loss = .before;
      await read('c8');
      server.loss = null;

      expect(await read('c8'), const ValidCheckIn(ticket: c8));
    });

    test('is used, when it went in before the phone had read it', () async {
      await read('c8', phone: aPhone());
      now = now.add(const Duration(minutes: 5));
      server.loss = .after;
      await read('c8');
      server.loss = null;

      expect(await read('c8'), isA<AlreadyUsedCheckIn>());
    });

    test('is used, when it went in by another gate', () async {
      server.loss = .before;
      await read('c8');
      server.loss = null;
      await read('c8', phone: aPhone(), gate: 'Portão A');

      expect(await read('c8'), isA<AlreadyUsedCheckIn>());
    });

    test('has the name that the gate had then', () async {
      await goInUnheard(gate: 'Portão A');

      expect(await read('c8'), isA<DoubtfulCheckIn>());
    });

    test('the hour of the phone may be a little ahead', () async {
      await goInUnheard();
      server.entries['c8'] = (
        at: now.subtract(const Duration(minutes: 1, seconds: 1)),
        gate: 'Portão B',
      );

      expect(await read('c8'), isA<DoubtfulCheckIn>());
    });

    test('counts from the first of many', () async {
      final firstTime = now;
      await goInUnheard();
      await goInUnheard();
      await goInUnheard();

      expect(await read('c8'), DoubtfulCheckIn(ticket: c8, readAt: firstTime));
    });

    test('an answer that came settles it', () async {
      await goInUnheard();
      await read('c8');

      // The friend of who is inside, with a picture of the same ticket.
      expect(await read('c8'), isA<AlreadyUsedCheckIn>());
    });

    test('the other tickets have nothing to do with it', () async {
      server.answers['d1'] = {
        ...server.seatC8,
        'result': 'ALREADY_USED',
        'checkedInAt': now.toIso8601String(),
        'checkedInGate': 'Portão B',
      };
      await goInUnheard();

      expect(await read('d1'), isA<AlreadyUsedCheckIn>());
    });

    test('whoever comes to the gate later knows nothing of it', () async {
      await goInUnheard();
      checkIns.forget();

      expect(await read('c8'), isA<AlreadyUsedCheckIn>());
    });
  });

  group('two phones at gates of the same name', () {
    test('the one that heard nothing never says that it is valid', () async {
      final other = aPhone();
      // What this one read never got to the server.
      server.loss = .before;
      await read('c8');
      server.loss = null;
      now = now.add(const Duration(seconds: 20));
      expect(await read('c8', phone: other), isA<ValidCheckIn>());
      now = now.add(const Duration(minutes: 10));

      // It went in by "Portão B" after the reading, as far as anyone can tell.
      // But it was at the other phone, and this may be somebody else.
      expect(await read('c8'), isA<DoubtfulCheckIn>());
    });

    test('the other one has no doubt', () async {
      final other = aPhone();
      server.loss = .after;
      await read('c8');
      server.loss = null;

      expect(await read('c8', phone: other), isA<AlreadyUsedCheckIn>());
    });
  });

  test('a reading that never left is not one to remember', () async {
    server.failure = const OfflineFailure();
    expect(await read('c8'), const UnansweredCheckIn());

    server.failure = null;
    await read('c8', phone: aPhone());
    expect(await read('c8'), isA<AlreadyUsedCheckIn>());
  });

  test('whoever lost the job cannot read', () async {
    server.refusal = (403, const {});
    expect(
      await read('c8'),
      isA<ServerFailure>().having((it) => it.status, 'status', 403),
    );

    server
      ..refusal = null
      ..failure = const SessionEndedFailure();
    expect(await read('c8'), isA<SessionEndedFailure>());
  });

  group('the events', () {
    test('are the ones that the gate can work now', () async {
      expect(outcomeOf(await checkIns.events()), [
        CheckInEvent(
          id: 'rock',
          title: 'Noite do Rock',
          venueName: 'Arena Recife',
          city: 'Recife',
          startsAt: DateTime.utc(2027, 1, 17),
        ),
      ]);
    });

    test('are not there with no internet', () async {
      server.loss = .before;

      expect(outcomeOf(await checkIns.events()), const OfflineFailure());
    });
  });
}

const c8 = CheckedTicket(
  sector: 'Cadeira Inferior',
  row: 'C',
  number: 8,
  type: .half,
);

/// What may go wrong with a request, before or after the server hears it.
enum _Loss() {
  before,
  after,
  silence,
  badGateway,
  trouble,
  nonsense,
}

/// The side of the server: a ticket goes in only once, whatever becomes of the
/// answer.
class _Server {
  final asked = <Object?>[];
  final entries = <String, ({DateTime at, String gate})>{};

  /// For the codes that are not of good tickets.
  final answers = <String, Map<String, Object?>>{};

  _Loss? loss;
  (int, Map<String, String> fields)? refusal;

  /// Why a request did not even leave the phone.
  Failure? failure;

  final seatC8 = <String, Object?>{
    'sectorName': 'Cadeira Inferior',
    'row': 'C',
    'number': 8,
    'ticketType': 'HALF',
  };

  Future<http.Response> list(http.Request request) async {
    if (loss == .before) throw http.ClientException('Lost');
    return _say(200, [
      {
        'eventId': 'rock',
        'title': 'Noite do Rock',
        'venueName': 'Arena Recife',
        'city': 'Recife',
        'startsAt': '2027-01-17T00:00:00Z',
      },
    ]);
  }

  Future<http.Response> read(http.Request request) async {
    if (failure case final failure?) throw failure;
    if (loss == .before) throw http.ClientException('Lost');
    if (loss == .silence) await Completer<void>().future;
    final body = jsonDecode(request.body) as Map<String, Object?>;
    asked.add(body);
    if (refusal case (final status, final fields)) {
      return _say(status, {
        'title': 'Não',
        'detail': 'Não deu: $status.',
        'fields': fields,
      });
    }
    final answer = _checkIn('${body['code']}', '${body['gate']}');
    return switch (loss) {
      .after => throw http.ClientException('Lost'),
      .badGateway => http.Response('<html>', 502),
      .trouble => _say(500, {
        'title': 'Erro interno',
        'detail': 'Algo deu errado do nosso lado.',
      }),
      .nonsense => http.Response('<html>', 200),
      _ => _say(200, answer),
    };
  }

  Map<String, Object?> _checkIn(String code, String gate) {
    if (answers[code] case final answer?) return answer;
    final isFirst = !entries.containsKey(code);
    final entry = entries.putIfAbsent(
      code,
      () => (at: clock.now().toUtc(), gate: gate),
    );
    return {
      ...seatC8,
      'result': isFirst ? 'VALID' : 'ALREADY_USED',
      'checkedInAt': entry.at.toIso8601String(),
      'checkedInGate': entry.gate,
    };
  }

  http.Response _say(int status, Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
}
