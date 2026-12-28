/// The only coupon of the demo, good for every event.
abstract final class DemoCoupon {
  static const code = 'ROCK10';
  static const percentOff = 10;

  /// Capitals and the spaces around make no difference, as in the API.
  static bool isIt(String typed) => normal(typed) == code;

  static String normal(String typed) => typed.trim().toUpperCase();
}
