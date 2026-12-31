import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/remote_waiting_room_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';

import '../../fakes/some_spots.dart';

void main() {
  final start = DateTime.utc(2027, 1, 10, 13, 4);
  late DateTime now;

  /// What the server answers to each request, in the order that they come.
  late List<Future<http.Response> Function()> answers;
  late List<http.Request> asked;
  late RemoteWaitingRoomRepository line;

  RemoteWaitingRoomRepository open({List<PlaceInLine> known = const []}) {
    ApiHttpClient client(
      Future<http.Response> Function(http.Request) handler,
    ) => ApiHttpClient(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      inner: MockClient(handler),
    );
    return RemoteWaitingRoomRepository(
      clock: ServerClock(),
      booking: BookingApiService(
        http: client((request) => fail('Not signed: ${request.url}')),
        signed: client((request) {
          asked.add(request);
          return answers.removeAt(0)();
        }),
      ),
      known: known,
    );
  }

  setUp(() {
    now = start;
    answers = [];
    asked = [];
    line = open();
  });

  Future<http.Response> say(int status, Object body) async =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Future<http.Response> getLost() => throw http.ClientException('Lost');

  Future<http.Response> refuse(int status, String type) => say(status, {
    'type': 'urn:soldout:problem:$type',
    'title': 'Não',
    'detail': 'Não deu: $type.',
  });

  Future<http.Response> wait(
    int position, {
    int seconds = 960,
    int retry = 30,
  }) => say(200, {
    'eventId': 'event-1',
    'state': 'WAITING',
    'position': position,
    'estimatedWaitSeconds': seconds,
    'retryAfterSeconds': retry,
  });

  Future<http.Response> letIn({String pass = 'pass-1', DateTime? until}) =>
      say(200, {
        'eventId': 'event-1',
        'state': 'ADMITTED',
        'pass': pass,
        'passExpiresAt': (until ?? DateTime.utc(2027, 1, 10, 13, 35))
            .toIso8601String(),
      });

  /// Everything here happens at the same time, until the test changes it.
  Future<Object?> ask(Future<Result<LineSpot>> Function() question) =>
      withClock(
        Clock(() => now),
        () async => switch (await question()) {
          Ok(:final value) => value,
          Failed(:final failure) => failure,
        },
      );
  Future<Object?> join() => ask(() => line.join('event-1'));
  Future<Object?> find() => ask(() => line.find('event-1'));

  test('takes a place, and says when the turn comes', () async {
    answers.add(() => wait(4812));

    final place = somePlace(firstPosition: 4812, heardAt: start);
    expect(await join(), place);
    expect(line.spots.value, {'event-1': place});
    expect(asked.single.method, 'POST');
    expect(asked.single.url.path, '/api/booking/waiting-room/event-1/join');
  });

  test('remembers how far back the person was', () async {
    answers
      ..add(() => wait(5000))
      ..add(() => wait(4812));
    await join();
    now = start.add(const Duration(seconds: 30));

    expect(
      await find(),
      somePlace(turnAt: now.add(const Duration(minutes: 16)), heardAt: now),
    );
    expect(asked.last.method, 'GET');
    expect(asked.last.url.path, '/api/booking/waiting-room/event-1');
  });

  test('knows it even when the app was closed in the meantime', () async {
    line = open(known: [somePlace()]);
    expect(line.spots.value, {'event-1': somePlace()});
    answers.add(() => wait(4512));

    expect(
      await find(),
      isA<PlaceInLine>().having((it) => it.moved, 'moved', 488),
    );
  });

  test('gets the pass when the turn comes', () async {
    line = open(known: [somePlace()]);
    answers.add(letIn);

    expect(await find(), somePass());
    expect(line.spots.value, {'event-1': somePass()});
  });

  test('each event has its line', () async {
    line = open(known: [somePlace(eventId: 'event-2')]);
    answers.add(letIn);
    await find();

    expect(line.spots.value.keys, {'event-1', 'event-2'});
    line.forget();
    expect(line.spots.value, isEmpty);
  });

  test('without an answer, the place is still the one of before', () async {
    line = open(known: [somePlace()]);
    answers
      ..add(getLost)
      ..add(() => refuse(503, 'overloaded'));

    expect(await find(), isA<OfflineFailure>());
    expect(await find(), isA<Failure>());
    expect(line.spots.value, {'event-1': somePlace()});
  });

  group('the server says that nobody is there:', () {
    setUp(() => answers.add(() => refuse(404, 'not-found')));

    test('whoever never was, is not', () async {
      expect(await find(), isA<ServerFailure>());
      expect(line.spots.value, isEmpty);
    });

    test('before the turn, there was no turn to lose', () async {
      line = open(known: [somePlace()]);

      expect(await find(), isA<ServerFailure>());
      expect(line.spots.value, isEmpty);
    });

    test('after it, the pass came and went', () async {
      line = open(known: [somePlace()]);
      now = DateTime.utc(2027, 1, 10, 15);

      expect(await find(), someLostTurn());
      expect(line.spots.value, {'event-1': someLostTurn()});
    });

    test('and it may have ended sooner than the phone thought', () async {
      line = open(known: [somePlace()]);
      now = DateTime.utc(2027, 1, 10, 13, 34);

      expect(await find(), someLostTurn(endedAt: now));
    });

    test('a pass that the phone had says when', () async {
      answers.insert(0, letIn);
      await find();
      now = DateTime.utc(2027, 1, 10, 14);

      expect(await find(), someLostTurn());
      // Asking again does not make it any later.
      answers.add(() => refuse(404, 'not-found'));
      now = DateTime.utc(2027, 1, 10, 15);
      expect(await find(), someLostTurn());
    });

    test('of an event that is not there, nobody lost a turn', () async {
      line = open(known: [somePlace()]);
      now = DateTime.utc(2027, 1, 10, 15);

      expect(await join(), isA<ServerFailure>());
      expect(line.spots.value, isEmpty);
    });
  });

  test('starting over forgets how it was before', () async {
    line = open(known: [somePlace(position: 1, firstPosition: 9000)]);
    now = DateTime.utc(2027, 1, 10, 15);
    answers
      ..add(() => refuse(404, 'not-found'))
      ..add(() => wait(2000));
    await find();

    expect(
      await join(),
      isA<PlaceInLine>().having((it) => it.firstPosition, 'first', 2000),
    );
  });

  test('an answer to who has left is of nobody', () async {
    for (final (question, answer) in [
      (join, () => wait(4812)),
      (find, letIn),
      (find, () => refuse(404, 'not-found')),
    ]) {
      line = open(known: [somePlace()]);
      now = DateTime.utc(2027, 1, 10, 13, 25);
      answers.add(answer);

      final asking = question();
      line.forget();

      expect(await asking, const SessionEndedFailure());
      expect(line.spots.value, isEmpty);
    }
  });

  test('a line that closed has no places', () async {
    line = open(known: [somePlace()]);
    answers.add(() => refuse(422, 'business-rule'));

    expect(await find(), isA<ServerFailure>());
    expect(line.spots.value, isEmpty);
  });
}
