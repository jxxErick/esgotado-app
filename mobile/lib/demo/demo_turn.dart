import 'package:clock/clock.dart';

/// A place in a line of the demo: the hour when it ends, and how fast the
/// people ahead go in until then.
class const DemoTurn({
  /// By then the person has the pass.
  required final DateTime at,

  /// From one batch to the next.
  required final Duration pace,
}) {
  /// Null when it is something else.
  static DemoTurn? fromMemory(Object? memory) {
    if (memory
        case {'at': final String at, 'paceInMilliseconds': final int pace}
        when pace > 0) {
      if (DateTime.tryParse(at) case final at?) {
        return DemoTurn(
          at: at,
          pace: Duration(milliseconds: pace),
        );
      }
    }
    return null;
  }

  static const _batch = 300;

  /// In the batch of the person, the ones who go before them.
  static const _ahead = 11;

  /// A batch goes in a moment after its time comes.
  static const _tick = Duration(seconds: 1);
  static const _longestRetry = Duration(seconds: 30);
  static const _passTime = Duration(minutes: 15);

  /// The one that it takes to have 4.812 people, the last of them being the
  /// person.
  static const batches = 17;

  bool get hasCome => !clock.now().isBefore(at);

  DateTime get passExpiresAt => at.add(_passTime);

  bool get isLost => !clock.now().isBefore(passExpiresAt);

  /// It has nothing of the person in it: each one has only their own lines.
  String get pass => 'demo.${at.millisecondsSinceEpoch}';

  /// How many go in until the turn, the one of the person included.
  int get batchesLeft => (_left.inMicroseconds / pace.inMicroseconds).ceil();

  Duration get _left => at.difference(clock.now());

  /// All the people who are still there go in the [time] given.
  DemoTurn within(Duration time) =>
      DemoTurn(at: clock.now().toUtc().add(time), pace: time ~/ batchesLeft);

  Map<String, Object?> toMemory() => {
    'at': at.toIso8601String(),
    'paceInMilliseconds': pace.inMilliseconds,
  };

  /// In the words of the API, and with its sums. It also names what there is
  /// not.
  Map<String, Object?> toJson() {
    if (hasCome) {
      return {
        'state': 'ADMITTED',
        'position': null,
        'estimatedWaitSeconds': null,
        'retryAfterSeconds': null,
        'pass': pass,
        'passExpiresAt': passExpiresAt.toIso8601String(),
      };
    }
    final behind = batchesLeft - 1;
    final untilNext = _left - pace * behind + _tick;
    final retry = untilNext + pace * (behind ~/ 2);
    return {
      'state': 'WAITING',
      'position': behind * _batch + _ahead + 1,
      'estimatedWaitSeconds': _wholeSeconds(untilNext + pace * behind),
      'retryAfterSeconds': _wholeSeconds(
        retry > _longestRetry ? _longestRetry : retry,
      ),
      'pass': null,
      'passExpiresAt': null,
    };
  }

  static int _wholeSeconds(Duration duration) =>
      (duration.inMilliseconds / 1000).ceil();
}
