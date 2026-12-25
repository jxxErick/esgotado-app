import 'package:soldout/domain/models/seat.dart';

/// Every seat of an event, as it is now.
class const SeatMap({required final List<SectorSeats> sectors}) {
  bool get isSoldOut => sectors.every((sector) => sector.available == 0);

  SectorSeats? of(String sectorId) =>
      sectors.where((sector) => sector.sectorId == sectorId).firstOrNull;

  /// The map after some seats changed. A sector with nothing new stays the same
  /// object.
  SeatMap changed(Map<String, SeatStatus> statusById) => SeatMap(
    sectors: [for (final sector in sectors) sector.changed(statusById)],
  );
}

class SectorSeats({
  required final String sectorId,
  required final List<Seat> seats,
}) {
  /// How many can be taken.
  final int available = seats.where((seat) => seat.status == .available).length;

  SectorSeats changed(Map<String, SeatStatus> statusById) {
    bool isNews(Seat seat) =>
        (statusById[seat.id] ?? seat.status) != seat.status;
    if (!seats.any(isNews)) return this;
    return SectorSeats(
      sectorId: sectorId,
      seats: [
        for (final seat in seats)
          seat.turned(statusById[seat.id] ?? seat.status),
      ],
    );
  }
}
