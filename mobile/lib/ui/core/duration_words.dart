import 'dart:math';

/// How long is left, in two ways: to be watched, and to be heard.
extension DurationWords on Duration {
  /// "8:41", or "1:05:00" from an hour on. A piece of a second counts as a
  /// whole one, so that zero only comes when there is nothing left.
  String get clockWords {
    final all = max(0, (inMilliseconds / 1000).ceil());
    final (hours, minutes, seconds) = (all ~/ 3600, all ~/ 60 % 60, all % 60);
    String two(int number) => '$number'.padLeft(2, '0');
    return hours == 0
        ? '$minutes:${two(seconds)}'
        : '$hours:${two(minutes)}:${two(seconds)}';
  }

  /// Whoever cannot see the clock is told twice that the time runs out: five
  /// minutes before, and in the last one.
  Duration? get warning => const [
    Duration(minutes: 1),
    Duration(minutes: 5),
  ].where((mark) => this <= mark).firstOrNull;

  /// "cerca de 9 minutos". It changes little, or a screen reader would have
  /// something new to say at each second.
  String get aboutWords => switch ((inSeconds / 60).round()) {
    <= 0 => 'menos de 1 minuto',
    1 => 'cerca de 1 minuto',
    final minutes => 'cerca de $minutes minutos',
  };
}
