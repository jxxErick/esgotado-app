import 'package:soldout/data/repositories/hold_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';

/// Takes the seats before the others do, and does not let the person forget
/// them.
class const HoldSeatsUseCase({
  required final HoldRepository _holds,
  required final PendingRepository _pending,
}) {
  /// All of the seats, or none. The server keeps one hold at a time in each
  /// event: when there is one from before, that is the one that comes, with
  /// the seats of then.
  Future<Result<Hold>> call(EventDetails event, List<String> seatIds) async {
    var answer = await _holds.hold(event.id, seatIds);
    if (answer case Failed(
      failure: ServerFailure(extras: {'holdId': final String id}),
    )) {
      answer = await _holds.find(id);
      // It ended on the way.
      if (answer case Ok(value: Hold(isOpen: false))) {
        answer = await _holds.hold(event.id, seatIds);
      }
    }
    if (answer case Ok(value: final hold) when hold.isOpen) {
      await _pending.keep(PendingItem.ofHold(hold, event: event));
    }
    return answer;
  }
}
