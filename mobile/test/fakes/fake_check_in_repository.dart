import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/result.dart';

import 'some_check_ins.dart';

/// A gate where every QR is worth what the test says.
class FakeCheckInRepository({
  /// What the list of events gets.
  var Result<List<CheckInEvent>>? list,
}) implements CheckInRepository {
  /// What each QR gets, one answer for each reading. The last one stays. The
  /// ones that are not here are good.
  final answers = <String, List<Result<CheckIn>>>{};

  /// While there is one, the answers wait for it.
  Future<void>? delay;

  final asked = <({String code, String eventId, String gate})>[];
  int timesListed = 0;
  bool isForgotten = false;

  @override
  Future<Result<List<CheckInEvent>>> events() async {
    timesListed++;
    await delay;
    return list ?? Ok([aCheckInEvent()]);
  }

  @override
  Future<Result<CheckIn>> checkIn(
    String code, {
    required String eventId,
    required String gate,
  }) async {
    asked.add((code: code, eventId: eventId, gate: gate));
    final given = answers[code] ?? [const Ok(ValidCheckIn(ticket: seatC8))];
    final answer = given.length > 1 ? given.removeAt(0) : given.single;
    await delay;
    return answer;
  }

  @override
  void forget() => isForgotten = true;
}
