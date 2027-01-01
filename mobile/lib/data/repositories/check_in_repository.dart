import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/result.dart';

/// The work at the gate of an event.
abstract interface class CheckInRepository {
  /// The one that started a few hours ago and the next ones, the soonest first.
  Future<Result<List<CheckInEvent>>> events();

  /// What the [code] of a QR is worth at this [gate]. It answers in a few
  /// seconds, even if only to say that the server did not: nobody waits longer
  /// at a door. A failure is of whoever reads, who cannot do it anymore.
  Future<Result<CheckIn>> checkIn(
    String code, {
    required String eventId,
    required String gate,
  });

  /// Whoever was at the gate left.
  void forget();
}
