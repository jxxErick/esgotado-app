import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/seat.dart';

/// Every seat of an event, as it is now.
class const SeatMap({required final List<SectorSeats> sectors}) {
  bool get isSoldOut => sectors.every((sector) => sector.available == 0);

  SectorSeats? of(String sectorId) =>
      sectors.where((sector) => sector.sectorId == sectorId).firstOrNull;

  /// How some seats are now. One that is not here is not there either.
  Map<String, SeatStatus> statusesOf(Set<String> seatIds) => {
    for (final sector in sectors)
      for (final row in sector.rows)
        for (final seat in row.seats)
          if (seatIds.contains(seat.id)) seat.id: seat.status,
  };

  /// The sector that has the seat.
  String? sectorOf(String seatId) => sectors
      .where(
        (sector) => sector.rows.any(
          (row) => row.seats.any((seat) => seat.id == seatId),
        ),
      )
      .firstOrNull
      ?.sectorId;

  /// Some seats by where they are: one sector after the other and, in each of
  /// them, from the stage to the back.
  List<NamedSeat> inOrder(List<NamedSeat> seats) {
    final byId = {for (final seat in seats) seat.id: seat};
    return [
      for (final sector in sectors)
        for (final row in sector.rows)
          for (final seat in row.seats) ?byId[seat.id],
    ];
  }

  /// The map after some seats changed. A sector with nothing new stays the same
  /// object, and so does a row.
  SeatMap changed(Map<String, SeatStatus> statusById) => SeatMap(
    sectors: [for (final sector in sectors) sector.changed(statusById)],
  );
}

class SectorSeats({
  required final String sectorId,

  /// The one closest to the stage comes first.
  required final List<SeatRow> rows,
}) {
  /// How many can be taken.
  final int available = rows.fold(0, (sum, row) => sum + row.available);

  SectorSeats changed(Map<String, SeatStatus> statusById) {
    final next = [for (final row in rows) row.changed(statusById)];
    final hasNews = next.indexed.any((it) => !identical(it.$2, rows[it.$1]));
    return hasNews ? SectorSeats(sectorId: sectorId, rows: next) : this;
  }
}

/// Seats side by side.
class SeatRow({required final String label, required final List<Seat> seats}) {
  /// How many can be taken.
  final int available = seats.where((seat) => seat.status == .available).length;

  SeatRow changed(Map<String, SeatStatus> statusById) {
    bool isNews(Seat seat) =>
        (statusById[seat.id] ?? seat.status) != seat.status;
    if (!seats.any(isNews)) return this;
    return SeatRow(
      label: label,
      seats: [
        for (final seat in seats)
          seat.turned(statusById[seat.id] ?? seat.status),
      ],
    );
  }
}
