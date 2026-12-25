import 'dart:math';

import 'package:soldout/demo/demo_event.dart';

enum _Status(final String code) {
  available('AVAILABLE'),
  held('HELD'),
  sold('SOLD'),
}

class _Seat({
  required final String id,
  required final String row,
  required final int number,
  required var _Status status,
}) {
  Map<String, Object?> toNewsJson() => {'seatId': id, 'status': status.code};

  Map<String, Object?> toMapJson() => {
    'seatId': id,
    'row': row,
    'number': number,
    'status': status.code,
  };
}

/// The seats of an event of the demo, with other people buying them. Each event
/// has a draw of its own, always the same.
class DemoSeats(final DemoEvent _event) {
  this {
    if (_event.isSoldOut) return;
    while (_holds.length < _fewestHolds) {
      _holds.add(_pick());
    }
  }

  static const _fewestHolds = 4;

  late final _random = Random(_event.number);
  late final List<List<List<_Seat>>> _sectors = [
    for (var sector = 0; sector < _event.venue.sectors.length; sector++)
      _rowsOf(sector),
  ];

  /// The seats that somebody has picked and not paid for yet.
  final _holds = <List<_Seat>>[];

  Map<String, Object?> toMapJson(DateTime today) => {
    'eventId': _event.id,
    'title': _event.title,
    'venueName': _event.venue.name,
    'city': _event.venue.city,
    'startsAt': _event.startsAt(today).toIso8601String(),
    'maxSeatsPerOrder': DemoEvent.maxSeatsPerOrder,
    'sectors': [
      for (final (index, rows) in _sectors.indexed)
        {
          'sectorId': _event.sectorId(index),
          'name': _event.venue.sectors[index].name,
          'price': _event.prices[index],
          'availableSeats': rows
              .expand((row) => row)
              .where((seat) => seat.status == .available)
              .length,
          'seats': [
            for (final row in rows)
              for (final seat in row) seat.toMapJson(),
          ],
        },
    ],
  };

  /// Somebody somewhere picks some seats, pays for them or gives up on them.
  /// When there is nothing left, nothing happens.
  Map<String, Object?>? change() {
    if (_event.isSoldOut) return null;
    final List<_Seat> seats;
    final isPicking =
        _hasPlenty && (_holds.length < _fewestHolds || _random.nextBool());
    if (isPicking || _holds.isEmpty) {
      _holds.add(seats = _pick());
    } else {
      seats = _holds.removeAt(0);
      final hasPaid = _hasPlenty && _random.nextInt(3) == 0;
      for (final seat in seats) {
        seat.status = hasPaid ? .sold : .available;
      }
    }
    return {
      'eventId': _event.id,
      'seats': [for (final seat in seats) seat.toNewsJson()],
    };
  }

  /// Below a quarter of the seats, everyone gives up: whoever leaves the app
  /// open will not see the event sell out by itself.
  bool get _hasPlenty {
    final seats = [
      for (final rows in _sectors)
        for (final row in rows) ...row,
    ];
    final free = seats.where((seat) => seat.status == .available).length;
    return free > seats.length / 4;
  }

  /// One to three free seats, side by side.
  List<_Seat> _pick() {
    final rows = [
      for (final rows in _sectors)
        for (final row in rows)
          if (row.any((seat) => seat.status == .available)) row,
    ];
    final row = rows[_random.nextInt(rows.length)];
    final free = [
      for (final seat in row)
        if (seat.status == .available) seat,
    ];
    final first = free[_random.nextInt(free.length)];
    final picked = row
        .skip(first.number - 1)
        .take(1 + _random.nextInt(3))
        .takeWhile((seat) => seat.status == .available)
        .toList();
    for (final seat in picked) {
      seat.status = .held;
    }
    return picked;
  }

  /// The rows near the stage go first.
  List<List<_Seat>> _rowsOf(int sector) {
    final size = _event.venue.sectors[sector];
    return [
      for (var row = 0; row < size.rows; row++)
        [
          for (var number = 1; number <= size.seatsPerRow; number++)
            _Seat(
              id: _event.seatId(sector: sector, row: row, number: number),
              row: String.fromCharCode(0x41 + row),
              number: number,
              status:
                  _event.isSoldOut ||
                      _random.nextDouble() < 0.7 * pow(1 - row / size.rows, 2)
                  ? .sold
                  : .available,
            ),
        ],
    ];
  }
}
