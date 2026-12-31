import 'package:soldout/data/repositories/event_repository.dart';
import 'package:soldout/data/repositories/pending_repository.dart';
import 'package:soldout/data/repositories/waiting_room_repository.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';

/// Asks how the line of an event goes, and does not let the person forget that
/// they are in it.
class const FollowLineUseCase({
  required final WaitingRoomRepository _line,
  required final EventRepository _events,
  required final PendingRepository _pending,
}) {
  /// Takes a place at the end, for whoever does not have one.
  Future<Result<LineSpot>> join(String eventId) async =>
      await _tell(eventId, await _line.join(eventId));

  /// Takes no place. Whoever lost the turn may not want to start over.
  Future<Result<LineSpot>> find(String eventId) async =>
      await _tell(eventId, await _line.find(eventId));

  Future<Result<LineSpot>> _tell(
    String eventId,
    Result<LineSpot> answer,
  ) async {
    switch (answer) {
      case Ok(value: final PlaceInLine place):
        await _keep(eventId, (title) => .ofPlace(place, eventTitle: title));
      case Ok(value: final QueuePass pass):
        await _keep(eventId, (title) => .ofPass(pass, eventTitle: title));
      // There is nothing there for them to go back to.
      case Ok(value: LostTurn()) || Failed(failure: Failure(isRefusal: true)):
        await _pending.drop(eventId);
      case Failed():
        break;
    }
    return answer;
  }

  Future<void> _keep(
    String eventId,
    PendingItem Function(String title) itemWith,
  ) async {
    if (await _titleOf(eventId) case final title?) {
      await _pending.keep(itemWith(title));
    }
  }

  /// Whoever comes from a notice may open the app at the line, with no event
  /// seen before it.
  Future<String?> _titleOf(String eventId) async {
    if (_events.seen(eventId) case final event?) return event.title;
    if (await _pending.find(eventId) case final item?) return item.eventTitle;
    return switch (await _events.details(eventId)) {
      Ok(value: final event) => event.title,
      Failed() => null,
    };
  }
}
