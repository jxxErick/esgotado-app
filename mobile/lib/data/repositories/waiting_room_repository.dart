import 'package:flutter/foundation.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/result.dart';

/// The lines that the person waits in before some events.
abstract interface class WaitingRoomRepository {
  /// Where they are in each one, by event, as the server last said.
  ValueListenable<Map<String, LineSpot>> get spots;

  /// Takes a place at the end. Whoever is in it already keeps theirs, and
  /// whoever has a pass gets it again.
  Future<Result<LineSpot>> join(String eventId);

  /// How it goes, and nothing changes in it. Refused to whoever is not there.
  Future<Result<LineSpot>> find(String eventId);

  /// Nothing of the person stays on this phone.
  void forget();
}
