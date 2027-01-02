import 'dart:async';
import 'dart:math';

import 'package:soldout/demo/demo_event.dart';
import 'package:soldout/demo/demo_venue.dart';

enum DemoSeatStatus(final String code) {
  available('AVAILABLE'),
  held('HELD'),
  sold('SOLD'),
}

class DemoSeat({
  required final String id,
  required final String sector,
  required final String row,
  required final int number,
  required final double price,
  required var DemoSeatStatus status,
}) {
  bool get isFree => status == .available;
}

/// The seats of an event of the demo, with other people buying them. Each event
/// has a draw of its own, always the same.
class DemoSeats(final DemoEvent event) {
  this {
    ofOthers = [
      for (final seat in _all)
        if (!seat.isFree && !event.boughtSeatIds.contains(seat.id)) seat,
    ].take(3).toList();
    if (event.isSoldOut) return;
    while (_holds.length < _fewestHolds) {
      _holds.add(_pick());
    }
  }

  static const _fewestHolds = 4;

  /// How many of a crowd are still on their way to pay.
  static const _holdsInACrowd = 8;

  /// How far from the best seat somebody may want to be, in rows.
  static const _taste = 5;

  late final _random = Random(event.number);
  late final List<List<List<DemoSeat>>> _sectors = [
    for (var sector = 0; sector < event.venue.sectors.length; sector++)
      _rowsOf(sector),
  ];

  /// Some that somebody else had since before the demo, always the same ones.
  late final List<DemoSeat> ofOthers;

  /// The seats that somebody else has picked and not paid for yet.
  final _holds = <List<DemoSeat>>[];
  final _changes = StreamController<Map<String, Object?>>.broadcast();

  /// What changes, as it does.
  Stream<Map<String, Object?>> get changes => _changes.stream;

  Iterable<DemoSeat> get _all => _sectors.expand((it) => it).expand((it) => it);

  List<DemoSeat> withIds(Set<String> ids) => [
    for (final seat in _all)
      if (ids.contains(seat.id)) seat,
  ];

  Map<String, Object?> toMapJson(DateTime today) => {
    'eventId': event.id,
    'title': event.title,
    'venueName': event.venue.name,
    'city': event.venue.city,
    'startsAt': event.startsAt(today).toIso8601String(),
    'maxSeatsPerOrder': DemoEvent.maxSeatsPerOrder,
    'sectors': [
      for (final (index, rows) in _sectors.indexed)
        {
          'sectorId': event.sectorId(index),
          'name': event.venue.sectors[index].name,
          'price': event.prices[index],
          'availableSeats': rows
              .expand((row) => row)
              .where((seat) => seat.isFree)
              .length,
          'seats': [
            for (final row in rows)
              for (final seat in row)
                {
                  'seatId': seat.id,
                  'row': seat.row,
                  'number': seat.number,
                  'status': seat.status.code,
                },
          ],
        },
    ],
  };

  /// All of the seats for whoever asks, or null and none of them.
  List<DemoSeat>? hold(List<String> seatIds) {
    final seats = withIds({...seatIds});
    if (seats.any((seat) => !seat.isFree)) return null;
    turn(seats, .held);
    return seats;
  }

  /// The seats that were of the person when the app closed. By a new draw, they
  /// may be of somebody else.
  List<DemoSeat> giveBack(List<String> seatIds, DemoSeatStatus status) {
    final seats = withIds({...seatIds});
    for (final others in _holds) {
      others.removeWhere(seats.contains);
    }
    turn(seats, status);
    return seats;
  }

  /// Whoever is looking gets to know.
  void turn(List<DemoSeat> seats, DemoSeatStatus status) {
    for (final seat in seats) {
      seat.status = status;
    }
    _changes.add({
      'eventId': event.id,
      'seats': [
        for (final seat in seats)
          {'seatId': seat.id, 'status': seat.status.code},
      ],
    });
  }

  /// Somebody somewhere picks some seats, pays for them or gives up on them.
  /// False when there is nothing left to happen.
  bool change({bool isCrowded = false}) {
    if (event.isSoldOut || (!_hasAny && _holds.isEmpty)) return false;
    if (isCrowded) {
      _rush();
      return true;
    }
    final isPicking =
        _hasPlenty && (_holds.length < _fewestHolds || _random.nextBool());
    if (isPicking || _holds.isEmpty) {
      _holds.add(_pick());
    } else {
      _settle(hasPaid: _hasPlenty && _random.nextInt(3) == 0);
    }
    return true;
  }

  /// How long a crowd takes from one to the next. With it, even the largest
  /// place sells out in a minute or so.
  late final Duration rush =
      const Duration(seconds: 1) ~/ (1 + _all.length ~/ 130);

  /// Everybody wants a seat, and most of them pay. What somebody gives up is
  /// there for a moment, for who is fast.
  void _rush() {
    if (_hasAny) _holds.add(_pick());
    if (_holds.length > _holdsInACrowd || !_hasAny) {
      _settle(hasPaid: _random.nextInt(8) > 0);
    }
  }

  /// The first one to pick is the first one to make up their mind.
  void _settle({required bool hasPaid}) =>
      turn(_holds.removeAt(0), hasPaid ? .sold : .available);

  bool get _hasAny => _all.any((seat) => seat.isFree);

  /// Below a quarter of the seats, everyone gives up: whoever leaves the app
  /// open will not see the event sell out by itself.
  bool get _hasPlenty {
    final free = _all.where((seat) => seat.isFree).length;
    return free > _all.length / 4;
  }

  /// One to three free seats, side by side. Everybody wants to be close to the
  /// stage and in the middle, and so does whoever is looking at the map: now
  /// and then it is the same seat.
  List<DemoSeat> _pick() {
    final sectors = [
      for (final rows in _sectors)
        if (rows.any((row) => row.any((seat) => seat.isFree))) rows,
    ];
    final rows = sectors[_random.nextInt(sectors.length)];
    var best = double.infinity;
    var picked = <DemoSeat>[];
    for (final (index, row) in rows.indexed) {
      final middle = (row.length + 1) / 2;
      for (final seat in row.where((seat) => seat.isFree)) {
        final toTheSide = (seat.number - middle).abs();
        final far = index + toTheSide / 2 + _random.nextDouble() * _taste;
        if (far >= best) continue;
        best = far;
        picked = row.skip(seat.number - 1).toList();
      }
    }
    final seats = picked
        .take(1 + _random.nextInt(3))
        .takeWhile((seat) => seat.isFree)
        .toList();
    turn(seats, .held);
    return seats;
  }

  /// The rows near the stage go first.
  List<List<DemoSeat>> _rowsOf(int index) {
    final DemoSector(:name, :rows, :seatsPerRow) = event.venue.sectors[index];
    return [
      for (var row = 0; row < rows; row++)
        [
          for (var number = 1; number <= seatsPerRow; number++)
            _drawn(
              DemoSeat(
                id: event.seatId(sector: index, row: row, number: number),
                sector: name,
                row: _labelOf(row),
                number: number,
                price: event.prices[index],
                status: .available,
              ),
              chance: 0.7 * pow(1 - row / rows, 2),
            ),
        ],
    ];
  }

  /// The seat, sold or not. The draw is the same whatever the person bought.
  DemoSeat _drawn(DemoSeat seat, {required double chance}) {
    final isGone = event.isSoldOut || _random.nextDouble() < chance;
    if (isGone || event.boughtSeatIds.contains(seat.id)) seat.status = .sold;
    return seat;
  }

  /// A, B… Z, AA, AB…, as in the catalog.
  static String _labelOf(int row) =>
      '${row < 26 ? '' : _labelOf(row ~/ 26 - 1)}'
      '${String.fromCharCode(0x41 + row % 26)}';
}
