import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';

/// Takes the seats before the others do, and does not let the person forget
/// them.
class const HoldSeatsUseCase({
  required final HoldRepository _holds,
  required final PendingRepository _pending,
  required final WaitingRoomRepository _line,
  required final FollowLineUseCase _followLine,
}) {
  /// All of the seats, or none. The server keeps one hold at a time in each
  /// event: when there is one from before, that is the one that comes, with
  /// the seats of then.
  Future<Result<Hold>> call(EventDetails event, List<String> seatIds) async {
    var answer = await _hold(event, seatIds);
    if (answer case Failed(
      failure: ServerFailure(extras: {'holdId': final String id}),
    )) {
      answer = await _holds.find(id);
      // It ended on the way.
      if (answer case Ok(value: Hold(isOpen: false))) {
        answer = await _hold(event, seatIds);
      }
    }
    if (answer case Ok(value: final hold) when hold.isOpen) {
      await _pending.keep(PendingItem.ofHold(hold, event: event));
    }
    return answer;
  }

  /// With the pass, where there is a line. One that the server does not take
  /// is not worth sending again, but it may have another: the phone could be
  /// late, or the line may have opened a moment ago.
  Future<Result<Hold>> _hold(EventDetails event, List<String> seatIds) async {
    final pass = switch (_line.spots.value[event.id]) {
      final QueuePass pass => pass,
      _ when event.hasWaitingRoom => await _askForPass(event.id),
      _ => null,
    };
    final answer = await _holds.hold(event.id, seatIds, pass: pass);
    if (answer case Failed(:final ServerFailure failure)
        when failure.isA('queue-pass')) {
      final other = await _askForPass(event.id);
      if (other != null && other != pass) {
        return await _holds.hold(event.id, seatIds, pass: other);
      }
    }
    return answer;
  }

  Future<QueuePass?> _askForPass(String eventId) async =>
      switch (await _followLine.find(eventId)) {
        Ok(value: final QueuePass pass) => pass,
        _ => null,
      };
}
