import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/features/seats/views/sector_drawing.dart';

import '../../../../fakes/some_seats.dart';

void main() {
  SectorDrawing drawingOf(
    SectorSeats sector, {
    Map<String, SeatSituation> also = const {},
  }) => SectorDrawing(
    sector: sector,
    pitch: 48,
    situationOf: (seat) =>
        also['${seat.row}${seat.number}'] ??
        (seat.status == SeatStatus.available ? .free : .sold),
  );

  Seat seat(String row, int number) =>
      Seat(id: '$row-$number', row: row, number: number, status: .available);

  final uneven = SectorSeats(
    sectorId: 'uneven',
    rows: [
      SeatRow(label: 'A', seats: [seat('A', 1), seat('A', 2)]),
      SeatRow(label: 'B', seats: [seat('B', 1), seat('B', 2), seat('B', 3)]),
    ],
  );

  test('is as large as its longest row', () {
    final drawing = drawingOf(uneven);

    expect(drawing.size, const Size(144, 96));
    expect(drawing.side, 40);
  });

  test('finds the seat under a finger, room around it included', () {
    final drawing = drawingOf(uneven);

    expect(drawing.seatUnder(const Offset(1, 1))?.id, 'A-1');
    expect(drawing.seatUnder(const Offset(47, 47))?.id, 'A-1');
    expect(drawing.seatUnder(const Offset(48, 49))?.id, 'B-2');
    expect(drawing.seatUnder(drawing.centerOf(1, 2))?.id, 'B-3');
  });

  test('finds none where there is none', () {
    final drawing = drawingOf(uneven);

    // Row A is shorter than row B.
    expect(drawing.seatUnder(const Offset(100, 20)), isNull);
    expect(drawing.seatUnder(const Offset(-1, 20)), isNull);
    expect(drawing.seatUnder(const Offset(20, -1)), isNull);
    expect(drawing.seatUnder(const Offset(20, 96)), isNull);
    expect(drawing.seatUnder(const Offset(144, 60)), isNull);
  });

  test('tells what a piece of it shows, even if only by the edge', () {
    final drawing = drawingOf(uneven, also: {'B2': .chosen});
    List<String> seatsIn(Rect piece) => [
      for (final (:seat, :situation, :center) in drawing.seatsIn(piece))
        '${seat.id} ${situation.name} ${center.dx},${center.dy}',
    ];

    expect(seatsIn(const Rect.fromLTRB(47, 0, 96, 49)), [
      'A-1 free 24.0,24.0',
      'A-2 free 72.0,24.0',
      'B-1 free 24.0,72.0',
      'B-2 chosen 72.0,72.0',
    ]);
    expect(seatsIn(const Rect.fromLTRB(96, 0, 144, 96)), [
      'B-3 free 120.0,72.0',
    ]);
    // A sector smaller than the screen has nothing around it.
    expect(seatsIn(const Rect.fromLTRB(-500, -500, 500, 500)), hasLength(5));
    expect(seatsIn(const Rect.fromLTRB(500, 0, 900, 96)), isEmpty);
  });

  test('has a dot for each seat, in the color of what it is', () {
    final drawing = drawingOf(uneven, also: {'B2': .chosen, 'B3': .sold});

    expect(drawing.dots.map((it, dots) => MapEntry(it, dots.toList())), {
      SeatSituation.free: [24.0, 24.0, 72.0, 24.0, 24.0, 72.0],
      SeatSituation.chosen: [72.0, 72.0],
      SeatSituation.sold: [120.0, 72.0],
    });
  });

  group('starts', () {
    test('at the free seat closest to the stage and to the middle', () {
      final drawing = drawingOf(
        wideSector('stalls', rows: 3, seatsPerRow: 5),
        also: {
          for (var number = 1; number <= 5; number++) 'A$number': .sold,
          'B3': .sold,
          'B2': .held,
        },
      );

      expect(drawing.start, drawing.centerOf(1, 3));
    });

    test('at the seats of the person', () {
      final drawing = drawingOf(
        wideSector('stalls'),
        also: {'C7': .chosen, 'C8': .chosen},
      );

      expect(
        drawing.start,
        (drawing.centerOf(2, 6) + drawing.centerOf(2, 7)) / 2,
      );
      expect(
        drawingOf(wideSector('stalls'), also: {'D1': .kept}).start,
        drawing.centerOf(3, 0),
      );
    });

    test('at the stage when all is taken', () {
      final full = drawingOf(someSector('box', [.sold, .held]));

      expect(full.start.dy, 0);
    });
  });
}
