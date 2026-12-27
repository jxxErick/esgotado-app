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

    expect(after.statusesOf({'stalls-1', 'stalls-2', 'balcony-1'}), {
      'stalls-1': SeatStatus.sold,
      'stalls-2': SeatStatus.available,
    });
    expect(after.of('box'), same(before.of('box')));
  });

  test('a change touches only the row where it happens', () {
    final before = wideSector('stalls', rows: 3);

    final after = before.changed({'stalls-B2': SeatStatus.held});

    expect(after.rows[0], same(before.rows[0]));
    expect(after.rows[1].seats[1].status, SeatStatus.held);
    expect(after.rows[1].available, before.rows[1].available - 1);
    expect(after.rows[2], same(before.rows[2]));
    expect(after.available, before.available - 1);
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

  test('knows in which sector a seat is', () {
    final map = SeatMap(sectors: [wideSector('box'), wideSector('stalls')]);

    expect(map.sectorOf('stalls-C7'), 'stalls');
    expect(map.sectorOf('stalls-Z99'), isNull);
  });

  test('puts seats in the order of the venue', () {
    final map = SeatMap(
      sectors: [wideSector('box', rows: 28), wideSector('stalls')],
    );
    final a10 = aSeat('A10', sector: 'box');
    final b1 = aSeat('B1', sector: 'box');
    final a9 = aSeat('A9', sector: 'box');
    final aa1 = aSeat('AA1', sector: 'box');
    final c7 = aSeat('C7');

    // By the letters, A10 would come before A9, and AA before B.
    expect(map.inOrder([c7, aa1, b1, a10, a9]), [a9, a10, b1, aa1, c7]);
  });
}
