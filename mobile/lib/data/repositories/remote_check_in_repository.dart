import 'package:soldout/data/models/check_in_api_model.dart';
import 'package:soldout/data/repositories/check_in_repository.dart';
import 'package:soldout/data/services/check_in_api_service.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';

/// When a reading left this phone, and the name that its gate had.
typedef _Reading = ({DateTime at, String gate});

/// Only the server knows what a ticket is worth. What the phone knows, and the
/// server does not, is which of the answers never got here.
class RemoteCheckInRepository({
  required final CheckInApiService _api,
  required final ServerClock _clock,
}) implements CheckInRepository {
  /// At a door, a longer wait is worse than reading it again. The login may
  /// need another token before, and it is all the same wait.
  static const patience = Duration(seconds: 8);

  /// How far the hour of this phone may be from the one of the server.
  static const _margin = Duration(seconds: 2);

  /// The first reading of each QR that got no answer, by what it says. Only in
  /// memory: it opens a door.
  final _unanswered = <String, _Reading>{};

  @override
  Future<Result<List<CheckInEvent>>> events() async =>
      switch (await _api.events()) {
        Ok(:final value) => Ok([
          for (final event in value)
            CheckInEvent(
              id: event.eventId,
              title: event.title,
              venueName: event.venueName,
              city: event.city,
              startsAt: event.startsAt.toUtc(),
            ),
        ]),
        Failed(:final failure) => Failed(failure),
      };

  @override
  Future<Result<CheckIn>> checkIn(
    String code, {
    required String eventId,
    required String gate,
  }) async {
    final reading = (at: _clock.now(), gate: gate);
    final answer = await _api
        .checkIn(code, eventId: eventId, gate: gate)
        .timeout(patience, onTimeout: () => const Failed(NoAnswerFailure()));
    switch (answer) {
      case Ok(:final value):
        return Ok(_checkInOf(value, before: _unanswered.remove(code)));
      case Failed(:final failure):
        if (_mayHaveCounted(failure)) {
          _unanswered.putIfAbsent(code, () => reading);
        }
        return _resultOf(failure);
    }
  }

  @override
  void forget() => _unanswered.clear();

  /// Only a no says that it did not. An answer that makes no sense may have
  /// been a yes.
  static bool _mayHaveCounted(Failure failure) => switch (failure) {
    NoAnswerFailure() => true,
    ServerFailure(:final status) => status < 300 || status >= 500,
    _ => false,
  };

  static Result<CheckIn> _resultOf(Failure failure) => switch (failure) {
    SessionEndedFailure() || ServerFailure(status: 403) => Failed(failure),
    // There is more in the QR than in any ticket.
    ServerFailure(status: 400, fields: {'code': _}) => const Ok(
      InvalidCheckIn(),
    ),
    ServerFailure(:final detail) => Ok(UnansweredCheckIn(reason: detail)),
    _ => const Ok(UnansweredCheckIn()),
  };

  static CheckIn _checkInOf(CheckInApiModel answer, {_Reading? before}) {
    switch (answer) {
      case CheckedInApiModel(result: .valid):
        return ValidCheckIn(ticket: _ticketOf(answer));
      case CheckedInApiModel(:final checkedInAt, :final checkedInGate):
        if (before case (:final at, :final gate)
            when gate == checkedInGate &&
                !checkedInAt.isBefore(at.subtract(_margin))) {
          return DoubtfulCheckIn(ticket: _ticketOf(answer), readAt: at);
        }
        return AlreadyUsedCheckIn(
          ticket: _ticketOf(answer),
          enteredAt: checkedInAt.toUtc(),
          gate: checkedInGate,
        );
      case NotCheckedInApiModel(
        :final reason,
        :final eventTitle,
        :final startsAt,
      ):
        return InvalidCheckIn(
          reason: reason,
          otherEvent: switch ((eventTitle, startsAt)) {
            (final title?, final startsAt?) => (
              title: title,
              startsAt: startsAt.toUtc(),
            ),
            _ => null,
          },
        );
    }
  }

  static CheckedTicket _ticketOf(CheckedInApiModel answer) => CheckedTicket(
    sector: answer.sectorName,
    row: answer.row,
    number: answer.number,
    type: answer.ticketType.type,
  );
}
