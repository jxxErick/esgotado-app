/// What a seat is to the person who is looking at it. It is drawn by this, and
/// not by how the server has it: to the server, a seat held by the person is
/// like any other that is held.
enum SeatSituation() {
  free,

  /// The person has an eye on it. The server does not know yet.
  chosen,

  /// The server keeps it for the person.
  kept,

  /// Somebody else is about to buy it, or may give up on it.
  held,
  sold,
}
