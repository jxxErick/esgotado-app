import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';

import '../../fakes/fake_hold_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/fake_waiting_room_repository.dart';
import '../../fakes/line_follower.dart';
import '../../fakes/some_events.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';
import '../../fakes/some_spots.dart';

const _hasAnother = ServerFailure(
  status: 409,
  type: 'urn:soldout:problem:active-hold',
  title: 'Reserva em aberto',
  detail: 'Você já tem uma reserva aberta para este evento.',
  extras: {'holdId': 'hold-0'},
);

const _noPass = ServerFailure(
  status: 403,
  type: 'urn:soldout:problem:queue-pass',
  title: 'Fila virtual',
  detail: 'Seu passe da fila venceu. Entre na sala de espera de novo.',
);

void main() {
  late FakeHoldRepository holds;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;

  setUp(() {
    holds = FakeHoldRepository();
    pending = FakePendingRepository();
    line = FakeWaitingRoomRepository();
  });

  Future<Result<Hold>> hold({EventDetails? event}) => HoldSeatsUseCase(
    holds: holds,
    pending: pending,
    line: line,
    followLine: lineFollower(line: line, pending: pending),
  )(event ?? someDetails(), ['stalls-C7', 'stalls-C8']);

  Matcher isHold(String id) =>
      isA<Ok<Hold>>().having((answer) => answer.value.id, 'id', id);

  test('keeps the seats, and the reminder of them', () async {
    expect(await hold(), isHold('hold-1'));
    expect(pending.items, [somePending(id: 'hold-1', kind: .hold)]);
  });

  test('without the seats there is nothing to remember', () async {
    holds.failures.add(const NoAnswerFailure());

    expect(
      await hold(),
      isA<Failed<Hold>>().having(
        (answer) => answer.failure,
        'failure',
        isA<NoAnswerFailure>(),
      ),
    );
    expect(pending.items, isEmpty);
  });

  group('when the server keeps others from before', () {
    setUp(() => holds.failures.add(_hasAnother));

    test('those are the ones that come', () async {
      holds.truth = someHold(id: 'hold-0', seats: [aSeat('D1')]);

      expect(await hold(), isHold('hold-0'));
      expect(pending.items, [
        somePending(id: 'hold-0', kind: .hold, seatCount: 1),
      ]);
    });

    test('unless they ended on the way', () async {
      holds.truth = someHold(id: 'hold-0', status: .expired, seats: []);

      expect(await hold(), isHold('hold-2'));
      expect(pending.items.single.id, 'hold-2');
    });

    test('and says so when nobody can tell which', () async {
      expect(await hold(), isA<Failed<Hold>>());
      expect(holds.asked, hasLength(1));
      expect(pending.items, isEmpty);
    });
  });

  group('where there is a line', () {
    final event = someDetails(hasWaitingRoom: true);

    test('the pass goes along', () async {
      line = FakeWaitingRoomRepository(known: [somePass()]);

      expect(await hold(event: event), isHold('hold-1'));
      expect(holds.passes, [somePass()]);
      expect(line.questions, 0);
    });

    test('a pass that the phone does not have comes first', () async {
      line.answers = [Ok(somePass())];

      expect(await hold(event: event), isHold('hold-1'));
      expect(holds.passes, [somePass()]);
      expect(line.asked, ['event-1']);
    });

    test('without one, the server is who says no', () async {
      line.answers = [const Failed(notInLine)];
      holds.failures.add(_noPass);

      expect(
        await hold(event: event),
        isA<Failed<Hold>>().having((it) => it.failure, 'failure', _noPass),
      );
      expect(holds.passes, [null]);
    });

    test('a pass that is not good anymore is changed for another', () async {
      final other = somePass(code: 'pass-2');
      line = FakeWaitingRoomRepository(known: [somePass()])
        ..answers = [Ok(other)];
      holds.failures.add(_noPass);

      expect(await hold(event: event), isHold('hold-2'));
      expect(holds.passes, [somePass(), other]);
    });

    test('and the same one is not sent again', () async {
      line = FakeWaitingRoomRepository(known: [somePass()])
        ..answers = [Ok(somePass())];
      holds.failures.add(_noPass);

      expect(await hold(event: event), isA<Failed<Hold>>());
      expect(holds.passes, [somePass()]);
    });

    test('that opened a moment ago, the pass is asked for too', () async {
      line.answers = [Ok(somePass())];
      holds.failures.add(_noPass);

      // What the phone knows of the event is from before the line.
      expect(await hold(), isHold('hold-2'));
      expect(holds.passes, [null, somePass()]);
    });
  });
}
