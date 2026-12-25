/// What a person can do about an event now, and so what its page offers. Each
/// one asks for another button, so a new one breaks every `switch`.
enum EventSituation() {
  /// Go to the seats.
  open,

  /// Wait for the turn first.
  hasLine,

  /// There is no seat left. One may come back, if someone gives up.
  soldOut,

  /// The show has started, and there is nothing left to sell.
  over,
}
