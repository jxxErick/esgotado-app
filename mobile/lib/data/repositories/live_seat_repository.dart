import 'dart:async';
import 'dart:math';

import 'package:soldout/data/models/seat_map_api_model.dart';
import 'package:soldout/data/models/seat_status_api_model.dart';
import 'package:soldout/data/repositories/seat_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/data/services/seat_stream_service.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';

/// Makes one thing of two answers: the photo with every seat, and the stream of
/// what changes after it.
class const LiveSeatRepository({
  required final BookingApiService _booking,
  required final SeatStreamService _stream,
}) implements SeatRepository {
  @override
  Stream<LiveSeats> watch(String eventId) => Stream.multi((listener) {
    final watch = _Watch(
      eventId,
      booking: _booking,
      stream: _stream,
      tell: listener.add,
    );
    listener.onCancel = watch.end;
    unawaited(watch.connect());
  });
}

/// Someone looking at an event, through as many connections as it takes.
class _Watch(
  final String _eventId, {
  required final BookingApiService _booking,
  required final SeatStreamService _stream,
  required final void Function(LiveSeats seats) _tell,
}) {
  static final _random = Random();

  /// Completes when the connection of the moment is over.
  var _connection = Completer<void>();
  Timer? _nextTry;
  SeatMap? _map;
  var _falls = 0;
  var _isOver = false;

  Future<void> connect() async {
    _connection = Completer();
    await _follow(_connection);
    if (_isOver) return;
    _tell(LiveSeats(isLive: false, map: _map));
    _nextTry = Timer(_pause(), connect);
  }

  void end() {
    _isOver = true;
    _nextTry?.cancel();
    _close(_connection);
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
    if (!_isOver) _tell(LiveSeats(isLive: true, map: map));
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
        SectorSeats(
          sectorId: sector.sectorId,
          seats: [
            for (final seat in sector.seats)
              Seat(
                id: seat.seatId,
                row: seat.row,
                number: seat.number,
                status: _statusOf(seat.status),
              ),
          ],
        ),
    ],
  );

  static SeatStatus _statusOf(SeatStatusApiModel status) => switch (status) {
    .available => .available,
    .held => .held,
    .sold => .sold,
    .unknown => .unknown,
  };
}
