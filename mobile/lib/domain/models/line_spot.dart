import 'dart:math';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'line_spot.freezed.dart';

/// Where the person is in the line of an event, by the last word of the server.
sealed class const LineSpot() {
  String get eventId;

  /// The turn came, and the time of the pass went by.
  bool isLostAt(DateTime now) => switch (this) {
    PlaceInLine() => false,
    QueuePass(:final expiresAt) => !now.isBefore(expiresAt),
    LostTurn() => true,
  };
}

/// Still in it. The line goes in batches of the same size, at a steady pace,
/// and nobody leaves it halfway. So the hour of the turn is a sum, and not a
/// guess.
@freezed
class const PlaceInLine({
  @override required final String eventId,

  /// Whoever goes next is the first one.
  required final int position,

  /// Where the person was when they came in.
  required final int firstPosition,

  /// By the clock of the server, as all the hours here.
  required final DateTime turnAt,

  /// From this answer to the next question. It is the server that says it, for
  /// a whole line not to ask at once.
  required final Duration askAgainIn,
  required final DateTime heardAt,
}) extends LineSpot with _$PlaceInLine {
  int get ahead => position - 1;

  /// How many places the person went forward.
  int get moved => max(0, firstPosition - position);

  /// How much of the way is behind them, from 0 to 1.
  double get progress => ahead == 0 ? 1 : moved / (moved + ahead);

  DateTime get askAgainAt => heardAt.add(askAgainIn);

  /// So close that whoever leaves now would have to come right back.
  bool isNearAt(DateTime now) =>
      turnAt.difference(now) <= const Duration(minutes: 2);

  /// Until when the pass will be good. The API only says it once the turn
  /// comes, so this is the time in the `application.yml` of the booking: one
  /// that changes there changes here too.
  DateTime get passUntil => turnAt.add(const Duration(minutes: 15));
}

/// The turn came. With the pass, and only for a while, the seats can be held.
@freezed
class const QueuePass({
  @override required final String eventId,

  /// What the server wants to see. It never goes to the disk: the same question
  /// brings it back.
  required final String code,
  required final DateTime expiresAt,
}) extends LineSpot with _$QueuePass;

/// Nobody was here for the turn. Only the person knows if it is worth starting
/// over at the end of the line.
@freezed
class const LostTurn({
  @override required final String eventId,
  required final DateTime endedAt,
}) extends LineSpot with _$LostTurn;
