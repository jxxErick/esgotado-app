/// Whether a seat can be taken now. One that this app does not know, the server
/// learned after it: no one can count on it.
enum SeatStatus() {
  available,
  held,
  sold,
  unknown,
}

class const Seat({
  required final String id,
  required final String row,
  required final int number,
  required final SeatStatus status,
}) {
  Seat turned(SeatStatus status) =>
      Seat(id: id, row: row, number: number, status: status);
}
