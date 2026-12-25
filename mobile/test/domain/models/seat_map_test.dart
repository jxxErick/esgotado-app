import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';

import '../../fakes/some_seats.dart';

void main() {
  test('counts the seats that can be taken, sector by sector', () {
    final map = SeatMap(
      sectors: [
        someSector('box', [.available, .held, .sold, .unknown]),
        someSector('stalls', [.available, .available]),
      ],
    );

    expect(map.of('box')?.available, 1);
    expect(map.of('stalls')?.available, 2);
    expect(map.of('balcony'), isNull);
  });

  test('is sold out when no sector has a seat left', () {
    expect(
      SeatMap(
        sectors: [
          someSector('box', [.sold, .held]),
          someSector('stalls', [.available]),
        ],
      ).isSoldOut,
      isFalse,
    );
    expect(
      SeatMap(
        sectors: [
          someSector('box', [.sold, .held]),
          someSector('stalls', [.unknown]),
        ],
      ).isSoldOut,
      isTrue,
    );
  });

  test('a change moves only the seats that it names', () {
    final before = SeatMap(
      sectors: [
        someSector('box', [.available, .available]),
        someSector('stalls', [.available, .held]),
      ],
    );

    final after = before.changed({
      'stalls-1': SeatStatus.sold,
      'stalls-2': SeatStatus.available,
      'of-another-event': SeatStatus.sold,
    });

    expect(
      [for (final seat in after.of('stalls')?.seats ?? <Seat>[]) seat.status],
      [SeatStatus.sold, SeatStatus.available],
    );
    expect(after.of('box'), same(before.of('box')));
  });

  test('hearing again what is already known changes nothing', () {
    final before = SeatMap(
      sectors: [
        someSector('box', [.sold]),
      ],
    );

    final after = before.changed({'box-1': SeatStatus.sold});

    expect(after.of('box'), same(before.of('box')));
  });
}
