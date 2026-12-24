import 'package:clock/clock.dart';

/// The hour of the server. A phone may be minutes ahead, and here minutes are
/// money: every deadline is counted on this one.
class ServerClock() {
  /// The date in an answer has no fraction of a second.
  static const _precision = Duration(seconds: 1);

  Duration _ahead = Duration.zero;

  DateTime now() => clock.now().toUtc().add(_ahead);

  /// An answer said that it was [date], [trip] after the request had left.
  ///
  /// The trip and the lost fraction make that a range, not an hour. The clock
  /// only moves when it is outside, and just to the edge: it gets closer at
  /// each answer, and a countdown never shakes.
  void learn(DateTime date, {required Duration trip}) {
    final atLeast = date.difference(clock.now());
    final atMost = atLeast + trip + _precision;
    if (_ahead < atLeast) _ahead = atLeast;
    if (_ahead > atMost) _ahead = atMost;
  }
}
