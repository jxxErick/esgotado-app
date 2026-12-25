import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';

/// A sector with a single row, and a seat for each status: `box-1`, `box-2`…
SectorSeats someSector(String id, List<SeatStatus> statuses) => SectorSeats(
  sectorId: id,
  seats: [
    for (final (index, status) in statuses.indexed)
      Seat(id: '$id-${index + 1}', row: 'A', number: index + 1, status: status),
  ],
);

/// As many free seats as asked, in the sectors of `someDetails`.
SeatMap someSeats({int box = 14, int stalls = 132}) => SeatMap(
  sectors: [
    someSector('box', [.sold, for (var i = 0; i < box; i++) .available]),
    someSector('stalls', [.held, for (var i = 0; i < stalls; i++) .available]),
  ],
);
