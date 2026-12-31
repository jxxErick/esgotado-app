import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/use_cases/follow_line_use_case.dart';

import '../../fakes/fake_event_repository.dart';
import '../../fakes/fake_notice_repository.dart';
import '../../fakes/fake_pending_repository.dart';
import '../../fakes/fake_settings_repository.dart';
import '../../fakes/fake_waiting_room_repository.dart';
import '../../fakes/line_follower.dart';
import '../../fakes/some_events.dart';
import '../../fakes/some_pending.dart';
import '../../fakes/some_spots.dart';

void main() {
  late FakeWaitingRoomRepository line;
  late FakeEventRepository events;
  late FakePendingRepository pending;
  late FakeNoticeRepository notices;

  setUp(() {
    line = FakeWaitingRoomRepository();
    events = FakeEventRepository()..seenBefore = someDetails();
    pending = FakePendingRepository();
    notices = FakeNoticeRepository();
  });

  /// For somebody who wants to be called at the turn.
  FollowLineUseCase follower() => lineFollower(
    line: line,
    events: events,
    pending: pending,
    settings: FakeSettingsRepository(notices: {.turn: true}),
    notices: notices,
  );
  Future<Result<LineSpot>> join() => follower().join('event-1');
  Future<Result<LineSpot>> find() => follower().find('event-1');

  Matcher isSpot(LineSpot spot) =>
      isA<Ok<LineSpot>>().having((it) => it.value, 'spot', spot);

  test('whoever comes in is not let to forget it', () async {
    line.answers = [Ok(somePlace())];

    expect(await join(), isSpot(somePlace()));
    expect(line.joined, ['event-1']);
    expect(pending.items, [somePendingPlace(somePlace())]);
    expect(
      notices.scheduled.values.single,
      isA<TurnNotice>().having((it) => it.turnAt, 'turn', somePlace().turnAt),
    );
  });

  test('looking for a place does not take one', () async {
    line.answers = [Ok(somePlace())];

    expect(await find(), isSpot(somePlace()));
    expect(line.joined, isEmpty);
    expect(pending.items, [somePendingPlace(somePlace())]);
  });

  test('the turn takes the place of the wait', () async {
    line.answers = [Ok(somePlace()), Ok(somePass())];
    await find();

    expect(await find(), isSpot(somePass()));
    expect(pending.items, [somePendingPass(somePass())]);
    expect(notices.scheduled, isEmpty);
  });

  for (final (name, answer) in <(String, Result<LineSpot>)>[
    ('a turn that was lost', Ok(someLostTurn())),
    ('a place that the server does not know', const Failed(notInLine)),
    ('a line that closed', const Failed(salesOver)),
  ]) {
    test('$name is nothing to go back to', () async {
      line.answers = [Ok(somePlace()), answer];
      await find();

      expect(await find(), same(answer));
      expect(pending.items, isEmpty);
      expect(notices.scheduled, isEmpty);
    });
  }

  test('with no answer, all is as it was', () async {
    line.answers = [Ok(somePlace()), const Failed(NoAnswerFailure())];
    await find();

    expect(await find(), isA<Failed<LineSpot>>());
    expect(pending.items, [somePendingPlace(somePlace())]);
    expect(notices.scheduled, hasLength(1));
  });

  test('whoever left while the name was coming leaves nothing', () async {
    events
      ..seenBefore = null
      ..event = someDetails()
      ..delay = Future(line.forget);
    line.answers = [Ok(somePlace())];

    await find();

    expect(pending.items, isEmpty);
    expect(notices.scheduled, isEmpty);
  });

  group('the name of the event', () {
    setUp(() {
      events.seenBefore = null;
      line.answers = [Ok(somePlace())];
    });

    test('may be the one that the phone kept', () async {
      events.failure = const OfflineFailure();
      pending.items = [
        somePendingPlace(somePlace(position: 5000), eventTitle: 'Riso Solto'),
      ];

      await find();

      expect(pending.items.single.eventTitle, 'Riso Solto');
      expect(pending.items.single.place, somePlace());
    });

    test('is asked for when nobody knows it', () async {
      events.event = someDetails(title: 'Forró do Sertão');

      await find();

      expect(pending.items.single.eventTitle, 'Forró do Sertão');
    });

    test('with none, there is nothing to say on the bar', () async {
      events.failure = const OfflineFailure();

      expect(await find(), isSpot(somePlace()));
      expect(pending.items, isEmpty);
    });
  });
}
