import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/repositories/live_seat_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/http/api_http_client.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/seat_map.dart';

import '../../fakes/fake_time.dart';

void main() {
  late _Booking booking;
  late FakeTime time;
  late List<String> seen;

  /// How the seats are, as whoever is looking hears it: "live c7 available".
  String words(LiveSeats seats) => [
    if (seats.isLive) 'live' else 'fallen',
    for (final sector in seats.map?.sectors ?? <SectorSeats>[])
      for (final seat in sector.seats) '${seat.id} ${seat.status.name}',
  ].join(' ');

  StreamSubscription<LiveSeats> look() => time.run(
    () => LiveSeatRepository(
      booking: BookingApiService(
        http: ApiHttpClient(inner: booking.client, siteUrl: _site),
        signed: ApiHttpClient(inner: booking.client, siteUrl: _site),
      ),
      stream: SeatStreamService(http: booking.client, siteUrl: _site),
    ).watch('e1').listen((seats) => seen.add(words(seats))),
  );

  setUp(() {
    booking = _Booking();
    time = FakeTime();
    seen = [];
  });

  /// Two turns of the real clock: some futures end outside the one of the test.
  Future<void> aMoment() => time.pass(const Duration(milliseconds: 500));

  test('asks for the photo only with the stream already open', () async {
    look();
    await aMoment();
    expect(booking.asked, ['stream']);

    booking.streams.single.open();
    await aMoment();
    expect(booking.asked, ['stream', 'photo']);
  });

  test('tells how the seats are, and then each change', () async {
    look();
    await aMoment();
    booking.streams.single.open();
    await aMoment();
    booking.photos.single.give({'c7': 'AVAILABLE', 'c8': 'SOLD'});
    await aMoment();
    booking.streams.single.say({'c7': 'HELD'});
    await aMoment();

    expect(seen, ['live c7 available c8 sold', 'live c7 held c8 sold']);
  });

  test('what changes before the photo comes is not lost', () async {
    look();
    await aMoment();
    booking.streams.single
      ..open()
      ..say({'c7': 'HELD'})
      ..say({'c7': 'SOLD'});
    await aMoment();
    booking.photos.single.give({'c7': 'AVAILABLE', 'c8': 'AVAILABLE'});
    await aMoment();

    expect(seen, ['live c7 sold c8 available']);
  });

  test('when it falls, says so, and starts over with a new photo', () async {
    look();
    await aMoment();
    booking.streams.single.open();
    await aMoment();
    booking.photos.single.give({'c7': 'AVAILABLE'});
    await aMoment();

    booking.streams.single.fall();
    await aMoment();
    expect(seen.last, 'fallen c7 available');

    await time.pass(const Duration(seconds: 2));
    booking.streams.last.open();
    await aMoment();
    // What changed while nobody was listening is only in a new photo.
    booking.photos.last.give({'c7': 'SOLD'});
    await aMoment();

    expect(booking.asked, ['stream', 'photo', 'stream', 'photo']);
    expect(seen.last, 'live c7 sold');
  });

  test('waits longer each time that it finds nobody', () async {
    look();
    final tries = <double>[];
    for (var i = 0; i < 1000 && tries.length < 8; i++) {
      await time.pass(const Duration(milliseconds: 250));
      if (booking.streams.length > tries.length) {
        tries.add(time.elapsed.inMilliseconds / 1000);
        booking.streams.last.refuse();
      }
    }

    final waits = [
      for (var i = 1; i < tries.length; i++) tries[i] - tries[i - 1],
    ];
    for (final (index, least) in [1, 2, 4, 8, 16, 30, 30].indexed) {
      expect(waits[index], inInclusiveRange(least, least + 1.5));
    }
    expect(seen, everyElement('fallen'));
  });

  test('after a good connection, the wait is short again', () async {
    look();
    for (var i = 0; i < 4; i++) {
      await time.pass(const Duration(seconds: 10));
      booking.streams.last.refuse();
    }
    await time.pass(const Duration(seconds: 10));
    booking.streams.last.open();
    await aMoment();
    booking.photos.last.give({'c7': 'AVAILABLE'});
    await aMoment();
    final before = booking.streams.length;

    booking.streams.last.fall();
    await time.pass(const Duration(milliseconds: 2250));

    expect(booking.streams, hasLength(before + 1));
  });

  test('with no photo, it lets go of the stream and tries again', () async {
    look();
    await aMoment();
    booking.streams.single.open();
    await aMoment();
    // The event has just been published, and this service does not know it yet.
    booking.photos.single.refuse(404);
    await aMoment();

    expect(booking.streams.single.isOpen, isFalse);
    expect(seen, ['fallen']);

    await time.pass(const Duration(seconds: 2));
    expect(booking.streams, hasLength(2));
  });

  test('a stream that falls before the photo does not wait for it', () async {
    look();
    await aMoment();
    booking.streams.single.open();
    await aMoment();

    booking.streams.single.fall();
    await time.pass(const Duration(milliseconds: 2250));
    expect(booking.streams, hasLength(2));

    // The photo of the connection that fell is of no use to the new one.
    booking.photos.single.give({'c7': 'AVAILABLE'});
    await aMoment();
    expect(seen, ['fallen']);
  });

  group('when nobody is looking anymore, nothing stays open:', () {
    test('neither the stream', () async {
      final looking = look();
      await aMoment();
      booking.streams.single.open();
      await aMoment();

      await looking.cancel();
      await time.pass(const Duration(minutes: 2));

      expect(booking.streams.single.isOpen, isFalse);
      expect(booking.streams, hasLength(1));
      expect(seen, isEmpty);
    });

    test('nor the request for it', () async {
      final looking = look();
      await aMoment();

      await looking.cancel();
      await time.pass(const Duration(minutes: 2));

      expect(booking.streams.single.isGivenUp, isTrue);
      expect(booking.streams, hasLength(1));
    });

    test('nor the next try', () async {
      final looking = look();
      await aMoment();
      booking.streams.single.refuse();
      await aMoment();

      await looking.cancel();
      await time.pass(const Duration(minutes: 2));

      expect(booking.streams, hasLength(1));
    });
  });

  test('two that look have a connection each', () async {
    look();
    look();
    await aMoment();

    expect(booking.streams, hasLength(2));
  });
}

final Uri _site = Uri.parse('https://esgotado.invalid');

/// The booking service, answering when the test says so.
class _Booking() {
  final asked = <String>[];
  final streams = <_StreamAsked>[];
  final photos = <_PhotoAsked>[];

  late final client = MockClient.streaming((request, _) {
    if (request.url.path.endsWith('/stream')) {
      asked.add('stream');
      final stream = _StreamAsked((request as http.Abortable).abortTrigger);
      streams.add(stream);
      return stream.answer.future;
    }
    asked.add('photo');
    final photo = _PhotoAsked();
    photos.add(photo);
    return photo.answer.future;
  });
}

class _StreamAsked(Future<void>? abort) {
  this {
    abort?.then((_) => isGivenUp = true).ignore();
  }

  final answer = Completer<http.StreamedResponse>();
  final _body = StreamController<List<int>>();
  bool isGivenUp = false;

  bool get isOpen => _body.hasListener;

  void open() => answer.complete(http.StreamedResponse(_body.stream, 200));

  void refuse() => answer.completeError(http.ClientException('Lost'));

  void fall() => _body.addError(http.ClientException('Lost'));

  void say(Map<String, String> seats) => _body.add(
    utf8.encode(
      'event:seats-changed\n'
      'data:${jsonEncode({'eventId': 'e1', 'seats': _seats(seats)})}\n\n',
    ),
  );
}

class _PhotoAsked() {
  final answer = Completer<http.StreamedResponse>();

  void give(Map<String, String> seats) => _say(200, {
    'eventId': 'e1',
    'sectors': [
      {'sectorId': 's1', 'seats': _seats(seats)},
    ],
  });

  void refuse(int status) => _say(status, {'title': 'Não', 'detail': 'Não.'});

  void _say(int status, Object body) => answer.complete(
    http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(body))), status),
  );
}

List<Map<String, Object>> _seats(Map<String, String> seats) => [
  for (final MapEntry(key: id, value: status) in seats.entries)
    {
      'seatId': id,
      'row': id[0].toUpperCase(),
      'number': int.parse(id.substring(1)),
      'status': status,
    },
];
