/// Things only move to say that something changed.
abstract final class AppMotion {
  static const touch = Duration(milliseconds: 120);
  static const change = Duration(milliseconds: 200);
  static const page = Duration(milliseconds: 300);

  /// The stub of a ticket that was just paid, and nothing else.
  static const tear = Duration(milliseconds: 400);
}
