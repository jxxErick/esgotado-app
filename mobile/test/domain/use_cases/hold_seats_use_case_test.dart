import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';

import '../../fakes/fake_hold_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/some_events.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_seats.dart';

const _hasAnother = ServerFailure(
  status: 409,
  type: 'urn:soldout:problem:active-hold',
  title: 'Reserva em aberto',
  detail: 'Você já tem uma reserva aberta para este evento.',
  extras: {'holdId': 'hold-0'},
);

void main() {
  late FakeHoldRepository holds;
  late FakePendingRepository pending;

  setUp(() {
    holds = FakeHoldRepository();
    pending = FakePendingRepository();
  });

  Future<Result<Hold>> hold() => HoldSeatsUseCase(
    holds: holds,
    pending: pending,
  )(someDetails(), ['stalls-C7', 'stalls-C8']);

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
}
