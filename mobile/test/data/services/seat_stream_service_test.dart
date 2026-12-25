import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/models/seats_changed_api_model.dart';
import 'package:soldout/data/services/http/deadline_client.dart';
import 'package:soldout/data/services/seat_stream_service.dart';

void main() {
  final never = Completer<void>().future;
  late http.BaseRequest sent;

  SeatStreamService answering(Stream<List<int>> body, {int status = 200}) =>
      SeatStreamService(
        siteUrl: Uri.parse('https://esgotado.invalid'),
        http: MockClient.streaming((request, _) async {
          sent = request;
          return http.StreamedResponse(body, status);
        }),
      );

  /// Everything the service makes of an answer that comes in these pieces.
  Future<List<String>> messagesOf(Iterable<List<int>> pieces) async {
    final service = answering(Stream.fromIterable(pieces));
    final stream = await service.open('e1', until: never) ?? const .empty();
    return [
      await for (final SeatsChangedApiModel(:seats) in stream)
        [for (final seat in seats) '${seat.seatId} ${seat.status.name}']
            .join(', '),
    ];
  }

  /// As the API writes it.
  String message(Map<String, String> seats) {
    final news = {
      'eventId': 'e1',
      'seats': [
        for (final MapEntry(key: id, value: status) in seats.entries)
          {'seatId': id, 'status': status},
      ],
    };
    return 'event:seats-changed\ndata:${jsonEncode(news)}\n\n';
  }

  test('asks for the stream of the event', () async {
    await messagesOf([]);

    expect(sent.method, 'GET');
    expect(sent.url.path, '/api/booking/events/e1/seats/stream');
    expect(sent.headers['accept'], 'text/event-stream');
    expect(sent.followRedirects, isFalse);
  });

  test('gives each message as it comes', () async {
    final messages = await messagesOf([
      utf8.encode(message({'c7': 'HELD', 'c8': 'HELD'})),
      utf8.encode(message({'c7': 'AVAILABLE'})),
    ]);

    expect(messages, ['c7 held, c8 held', 'c7 available']);
  });

  test('two messages may come in the same packet', () async {
    final messages = await messagesOf([
      utf8.encode(message({'c7': 'HELD'}) + message({'c8': 'SOLD'})),
    ]);

    expect(messages, ['c7 held', 'c8 sold']);
  });

  test('a message may come in pieces, cut in the middle of a letter', () async {
    final whole = utf8.encode(message({'poltrona-é': 'SOLD'}));

    for (var cut = 1; cut < whole.length; cut++) {
      expect(await messagesOf([whole.sublist(0, cut), whole.sublist(cut)]), [
        'poltrona-é sold',
      ]);
    }
  });

  test('a comment only says that the server is still there', () async {
    final messages = await messagesOf([
      utf8.encode(':keep-alive\n\n'),
      utf8.encode(message({'c7': 'HELD'})),
      utf8.encode(':keep-alive\n\n'),
    ]);

    expect(messages, ['c7 held']);
  });

  test(
    'reads what the standard allows, though the API does not do it',
    () async {
      final messages = await messagesOf([
        utf8.encode(
          'id: 12\r\n'
          'event: seats-changed\r\n'
          'data: {"eventId":"e1",\r\n'
          'data: "seats":[{"seatId":"c7","status":"HELD"}]}\r\n'
          '\r\n',
        ),
      ]);

      expect(messages, ['c7 held']);
    },
  );

  test('a message of another kind is not about the seats', () async {
    expect(
      await messagesOf([utf8.encode('event:price-changed\ndata:{}\n\n')]),
      isEmpty,
    );
  });

  test('half a message is none', () async {
    final whole = utf8.encode(message({'c7': 'HELD'}));

    expect(await messagesOf([whole.sublist(0, whole.length - 1)]), isEmpty);
  });

  test('a status from after this app was built breaks nothing', () async {
    final stream = await answering(
      Stream.value(utf8.encode(message({'c7': 'BLOCKED'}))),
    ).open('e1', until: never);
    final first = await stream?.first;

    expect(first?.seats.single.status, SeatStatusApiModel.unknown);
  });

  test('one that makes no sense goes to the log, and not the next', () async {
    final log = <String>[];
    final records = Logger.root.onRecord.listen((it) => log.add(it.message));
    addTearDown(records.cancel);

    final messages = await messagesOf([
      utf8.encode('event:seats-changed\ndata:<h1>\n\n'),
      utf8.encode('event:seats-changed\ndata:{"seats":[{}]}\n\n'),
      utf8.encode(message({'c7': 'HELD'})),
    ]);

    expect(messages, ['c7 held']);
    expect(log, hasLength(2));
  });

  test('a refusal opens nothing', () async {
    for (final status in [302, 404, 503]) {
      final service = answering(const Stream.empty(), status: status);

      expect(await service.open('e1', until: never), isNull);
    }
  });

  test('no server opens nothing', () async {
    final service = SeatStreamService(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      http: MockClient((_) => Future.error(http.ClientException('Lost'))),
    );

    expect(await service.open('e1', until: never), isNull);
  });

  test('a connection that falls only ends the stream', () async {
    final body = StreamController<List<int>>();
    final stream = await answering(body.stream).open('e1', until: never);
    final seen = stream?.toList();

    body
      ..add(utf8.encode(message({'c7': 'HELD'})))
      ..addError(http.ClientException('Connection reset'));

    expect(await seen, hasLength(1));
    expect(body.hasListener, isFalse);
  });

  test('a silent one is a fallen one', () async {
    final body = StreamController<List<int>>();
    final service = SeatStreamService(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      http: DeadlineClient(
        answerWithin: const Duration(seconds: 1),
        silence: const Duration(milliseconds: 20),
        inner: MockClient.streaming(
          (_, _) async => http.StreamedResponse(body.stream, 200),
        ),
      ),
    );

    expect(await (await service.open('e1', until: never))?.toList(), isEmpty);
    expect(body.hasListener, isFalse);
  });

  test('whoever stops looking closes it', () async {
    final body = StreamController<List<int>>();
    final stream = await answering(body.stream).open('e1', until: never);

    final following = stream?.listen((_) {});
    expect(body.hasListener, isTrue);
    await following?.cancel();

    expect(body.hasListener, isFalse);
  });

  test('may be given up on before the server answers', () async {
    final service = SeatStreamService(
      siteUrl: Uri.parse('https://esgotado.invalid'),
      http: MockClient.streaming((request, _) async {
        await (request as http.Abortable).abortTrigger;
        throw http.RequestAbortedException(request.url);
      }),
    );

    expect(await service.open('e1', until: Future.value()), isNull);
  });
}
