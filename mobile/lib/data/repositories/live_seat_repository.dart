import 'dart:async';
import 'dart:math';

import 'package:soldout/data/models/seat_map_api_model.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';

/// Makes one thing of two answers: the photo with every seat, and the stream of
/// what changes after it.
class LiveSeatRepository({
  required final BookingApiService _booking,
  required final SeatStreamService _stream,
}) implements SeatRepository {
  final _watches = <String, _Watch>{};
  final _choices = <String, List<NamedSeat>>{};

  @override
  Stream<LiveSeats> watch(String eventId) => Stream.multi((listener) {
    final watch = _watches[eventId] ??= _Watch(
      eventId,
      booking: _booking,
      stream: _stream,
    );
    listener.onCancel = () {
      watch.leave(listener);
      if (watch.isOver) _watches.remove(eventId);
    };
    watch.join(listener);
  });

  @override
  List<NamedSeat> choiceIn(String eventId) => _choices[eventId] ?? const [];

  @override
  void keepChoice(String eventId, List<NamedSeat> seats) =>
      _choices[eventId] = seats;

  @override
  void forgetChoices() => _choices.clear();
}

/// The screens that look at an event, all through the same connection, or as
/// many of them as it takes.
class _Watch(
  final String _eventId, {
  required final BookingApiService _booking,
  required final SeatStreamService _stream,
}) {
  static final _random = Random();

  final _listeners = <MultiStreamController<LiveSeats>>{};
  LiveSeats? _last;

  /// Completes when the connection of the moment is over.
  var _connection = Completer<void>();
  Timer? _nextTry;
  SeatMap? _map;
  var _falls = 0;

  /// The last one has left.
  bool isOver = false;

  /// Whoever comes later hears at once what the others already know.
  void join(MultiStreamController<LiveSeats> listener) {
    final isFirst = _listeners.isEmpty;
    _listeners.add(listener);
    if (_last case final last?) listener.add(last);
    if (isFirst) unawaited(_connect());
  }

  void leave(MultiStreamController<LiveSeats> listener) {
    _listeners.remove(listener);
    if (_listeners.isNotEmpty) return;
    isOver = true;
    _nextTry?.cancel();
    _close(_connection);
  }

  Future<void> _connect() async {
    _connection = Completer();
    await _follow(_connection);
    if (isOver) return;
    _tell(LiveSeats(isLive: false, map: _map));
    _nextTry = Timer(_pause(), _connect);
  }

  void _tell(LiveSeats seats) {
    _last = seats;
    for (final listener in _listeners) {
      listener.add(seats);
    }
  }

  /// Opens the stream before asking for the photo, and applies on top of it
  /// what came in the meantime: no change falls in the gap between the two.
  Future<void> _follow(Completer<void> connection) async {
    final changes = await _stream.open(_eventId, until: connection.future);
    if (changes == null) return _close(connection);

    final beforeThePhoto = <String, SeatStatus>{};
    var hasPhoto = false;
    final following = changes.listen((message) {
      final news = {
        for (final seat in message.seats) seat.seatId: _statusOf(seat.status),
      };
      if (hasPhoto) {
        _show(_map?.changed(news));
      } else {
        beforeThePhoto.addAll(news);
      }
    }, onDone: () => _close(connection));

    unawaited(
      _booking.seatMap(_eventId).then((answer) {
        if (connection.isCompleted) return;
        switch (answer) {
          case Ok(:final value):
            hasPhoto = true;
            _falls = 0;
            _show(_mapOf(value).changed(beforeThePhoto));
          case Failed():
            _close(connection);
        }
      }),
    );
    await connection.future;
    unawaited(following.cancel());
  }

  void _show(SeatMap? map) {
    _map = map;
    if (!isOver) _tell(LiveSeats(isLive: true, map: map));
  }

  /// 1, 2, 4, 8, 16 and then 30 seconds, plus a draw: when the server falls,
  /// the phones do not come back all at once.
  Duration _pause() {
    final seconds = min(30, 1 << min(_falls++, 5));
    return Duration(seconds: seconds, milliseconds: _random.nextInt(1000));
  }

  static void _close(Completer<void> connection) {
    if (!connection.isCompleted) connection.complete();
  }

  static SeatMap _mapOf(SeatMapApiModel map) => SeatMap(
    sectors: [
      for (final sector in map.sectors)
        SectorSeats(sectorId: sector.sectorId, rows: _rowsOf(sector.seats)),
    ],
  );

  /// The server gives one seat after the other, from the stage to the back.
  static List<SeatRow> _rowsOf(List<SeatApiModel> seats) {
    final rows = <String, List<Seat>>{};
    for (final seat in seats) {
      (rows[seat.row] ??= []).add(
        Seat(
          id: seat.seatId,
          row: seat.row,
          number: seat.number,
          status: _statusOf(seat.status),
        ),
      );
    }
    return [
      for (final MapEntry(key: label, value: seats) in rows.entries)
        SeatRow(label: label, seats: seats),
    ];
  }

  static SeatStatus _statusOf(SeatStatusApiModel status) => switch (status) {
    .available => .available,
    .held => .held,
    .sold => .sold,
    .unknown => .unknown,
  };
}
