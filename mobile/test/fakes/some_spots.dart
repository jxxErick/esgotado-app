import 'package:soldout/domain/models/line_spot.dart';

/// The place of the drawings: 10:04 in Recife, and the turn at 10:20.
PlaceInLine somePlace({
  String eventId = 'event-1',
  int position = 4812,
  int firstPosition = 5000,
  DateTime? turnAt,
  Duration askAgainIn = const Duration(seconds: 30),
  DateTime? heardAt,
}) => PlaceInLine(
  eventId: eventId,
  position: position,
  firstPosition: firstPosition,
  turnAt: turnAt ?? DateTime.utc(2027, 1, 10, 13, 20),
  askAgainIn: askAgainIn,
  heardAt: heardAt ?? DateTime.utc(2027, 1, 10, 13, 4),
);

/// The one that comes with the turn of [somePlace].
QueuePass somePass({
  String eventId = 'event-1',
  String code = 'pass-1',
  DateTime? expiresAt,
}) => QueuePass(
  eventId: eventId,
  code: code,
  expiresAt: expiresAt ?? DateTime.utc(2027, 1, 10, 13, 35),
);

LostTurn someLostTurn({String eventId = 'event-1', DateTime? endedAt}) =>
    LostTurn(
      eventId: eventId,
      endedAt: endedAt ?? DateTime.utc(2027, 1, 10, 13, 35),
    );
