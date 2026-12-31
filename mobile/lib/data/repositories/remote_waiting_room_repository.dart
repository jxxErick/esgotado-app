import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:soldout/data/models/waiting_room_api_model.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/data/services/booking_api_service.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// Turns the waits that the server counts into hours, which are still right
/// when nobody is asking.
class RemoteWaitingRoomRepository({
  required final BookingApiService _booking,
  required final ServerClock _clock,

  /// What was known when the app was closed.
  List<PlaceInLine> known = const [],
}) implements WaitingRoomRepository {
  final _spots = ValueNotifier<Map<String, LineSpot>>({
    for (final place in known) place.eventId: place,
  });

  /// Another one after each person that leaves: what comes to the one before is
  /// not to be kept.
  var _person = Object();

  @override
  ValueListenable<Map<String, LineSpot>> get spots => _spots;

  @override
  Future<Result<LineSpot>> join(String eventId) async {
    final person = _person;
    final answer = await _booking.joinLine(eventId);
    if (person != _person) return const Failed(SessionEndedFailure());
    return _hear(eventId, answer);
  }

  @override
  Future<Result<LineSpot>> find(String eventId) async {
    final person = _person;
    final answer = await _booking.findInLine(eventId);
    if (person != _person) return const Failed(SessionEndedFailure());
    final lost = switch (answer) {
      Failed(failure: ServerFailure(status: 404)) => _lostTurnIn(eventId),
      _ => null,
    };
    return lost == null ? _hear(eventId, answer) : Ok(_keep(lost));
  }

  @override
  void forget() {
    _person = Object();
    _spots.value = const {};
  }

  Result<LineSpot> _hear(String eventId, Result<WaitingRoomApiModel> answer) {
    switch (answer) {
      case Ok(:final value):
        return Ok(_keep(_spotOf(eventId, value)));
      case Failed(:final failure):
        // The server knows of no place, or sells nothing more.
        if (failure.isRefusal) {
          _spots.value = {..._spots.value}..remove(eventId);
        }
        return Failed(failure);
    }
  }

  LineSpot _keep(LineSpot spot) {
    _spots.value = {..._spots.value, spot.eventId: spot};
    return spot;
  }

  LineSpot _spotOf(String eventId, WaitingRoomApiModel room) {
    final now = _clock.now();
    return switch (room) {
      WaitingApiModel(:final position) => PlaceInLine(
        eventId: eventId,
        position: position,
        firstPosition: max(position, _firstPositionIn(eventId)),
        turnAt: now.add(Duration(seconds: room.estimatedWaitSeconds)),
        askAgainIn: Duration(seconds: room.retryAfterSeconds),
        heardAt: now,
      ),
      AdmittedApiModel(:final pass, :final passExpiresAt) => QueuePass(
        eventId: eventId,
        code: pass,
        expiresAt: passExpiresAt.toUtc(),
      ),
    };
  }

  /// A line only goes forward: whoever is further back than before has just
  /// come in again.
  int _firstPositionIn(String eventId) => switch (_spots.value[eventId]) {
    PlaceInLine(:final firstPosition) => firstPosition,
    QueuePass() || LostTurn() || null => 0,
  };

  /// The server forgets who let the pass end, as if they had never been there.
  /// The phone knows better. Null for whoever did not get to have one.
  LostTurn? _lostTurnIn(String eventId) {
    final now = _clock.now();
    final end = switch (_spots.value[eventId]) {
      PlaceInLine(:final turnAt, :final passUntil) when !now.isBefore(turnAt) =>
        passUntil,
      QueuePass(:final expiresAt) => expiresAt,
      LostTurn(:final endedAt) => endedAt,
      PlaceInLine() || null => null,
    };
    if (end == null) return null;
    return LostTurn(eventId: eventId, endedAt: end.isBefore(now) ? end : now);
  }
}
