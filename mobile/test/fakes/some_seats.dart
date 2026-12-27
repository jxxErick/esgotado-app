import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';

/// A sector with a single row, and a seat for each status: `box-1`, `box-2`…
SectorSeats someSector(String id, List<SeatStatus> statuses) => SectorSeats(
  sectorId: id,
  rows: [
    SeatRow(
      label: 'A',
      seats: [
        for (final (index, status) in statuses.indexed)
          Seat(
            id: '$id-${index + 1}',
            row: 'A',
            number: index + 1,
            status: status,
          ),
      ],
    ),
  ],
);

/// As many free seats as asked, in the sectors of `someDetails`.
SeatMap someSeats({int box = 14, int stalls = 132}) => SeatMap(
  sectors: [
    someSector('box', [.sold, for (var i = 0; i < box; i++) .available]),
    someSector('stalls', [.held, for (var i = 0; i < stalls; i++) .available]),
  ],
);

/// The rows and seats of a real one, `stalls-C7` among them. All are free but
/// the ones in [statuses], called by row and number: `{'C2': .sold}`.
SectorSeats wideSector(
  String id, {
  int rows = 10,
  int seatsPerRow = 18,
  Map<String, SeatStatus> statuses = const {},
}) => SectorSeats(
  sectorId: id,
  rows: [
    for (var row = 0; row < rows; row++)
      SeatRow(
        label: rowLabel(row),
        seats: [
          for (var number = 1; number <= seatsPerRow; number++)
            Seat(
              id: '$id-${rowLabel(row)}$number',
              row: rowLabel(row),
              number: number,
              status: statuses['${rowLabel(row)}$number'] ?? .available,
            ),
        ],
      ),
  ],
);

/// A, B… Z, AA, AB…, as the server calls them.
String rowLabel(int row) =>
    '${row < 26 ? '' : rowLabel(row ~/ 26 - 1)}'
    '${String.fromCharCode(0x41 + row % 26)}';

/// A seat of [wideSector] in the sectors of `someDetails`: `aSeat('C7')`.
NamedSeat aSeat(String name, {String sector = 'stalls'}) => NamedSeat(
  id: '$sector-$name',
  sector: sector == 'box' ? 'Camarote' : 'Cadeira Inferior',
  row: name.replaceAll(RegExp('[0-9]'), ''),
  number: int.parse(name.replaceAll(RegExp('[A-Z]'), '')),
  price: sector == 'box' ? const Money(32000) : const Money(18000),
);

Hold someHold({
  String id = 'hold-1',
  HoldStatus status = .open,
  DateTime? expiresAt,
  List<NamedSeat>? seats,
}) => Hold(
  id: id,
  eventId: 'event-1',
  status: status,
  expiresAt: expiresAt ?? DateTime.utc(2027, 1, 10, 13, 34),
  seats: seats ?? [aSeat('C7'), aSeat('C8')],
);
