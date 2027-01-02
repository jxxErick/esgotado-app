import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';

void main() {
  late FakeEventRepository events;
  late FakeSeatRepository seats;
  late FakeSessionRepository sessions;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;
  late EventViewModel viewModel;

  EventViewModel open({ServerClock? clock}) => EventViewModel(
    eventId: 'event-1',
    events: events,
    seats: seats,
    sessions: sessions,
    pending: pending,
    followLine: lineFollower(line: line, pending: pending),
    clock: clock ?? ServerClock(),
  );

  setUp(() {
    events = FakeEventRepository();
    seats = FakeSeatRepository();
    sessions = FakeSessionRepository();
    pending = FakePendingRepository();
    line = FakeWaitingRoomRepository();
    viewModel = open();
  });
  tearDown(() => viewModel.dispose());

  int? freeInTheBox() => viewModel.state.seats.map?.of('box')?.available;

  test('brings the event, and its seats as they change', () async {
    expect(viewModel.state.isWaiting, isTrue);

    await viewModel.load.execute();
    seats.say(LiveSeats(isLive: true, map: someSeats(box: 3)));
    await pumpEventQueue();

    expect(viewModel.state.event, someDetails());
    expect(viewModel.state.seats.isLive, isTrue);
    expect(freeInTheBox(), 3);

    seats.say(LiveSeats(isLive: true, map: someSeats(box: 2)));
    await pumpEventQueue();

    expect(freeInTheBox(), 2);
  });

  test('has the poster that the list knew, until the event comes', () async {
    expect(viewModel.state.poster, isNull);

    final listed = someEvent(1, title: 'Noite do Roque');
    events.listedBefore = listed;
    viewModel = open();
    expect(viewModel.state.poster, (
      title: 'Noite do Roque',
      startsAt: listed.startsAt,
    ));
    expect(viewModel.state.isWaiting, isTrue);

    await viewModel.load.execute();
    expect(viewModel.state.poster, (
      title: 'Noite do Rock',
      startsAt: someDetails().startsAt,
    ));
  });

  test('does not wait for the event to ask for the seats', () async {
    events.delay = Completer<void>().future;

    unawaited(viewModel.load.execute());

    expect(seats.watched, ['event-1']);
  });

  test('without the connection, keeps what it knew', () async {
    await viewModel.load.execute();
    seats
      ..say(LiveSeats(isLive: true, map: someSeats(box: 3)))
      ..say(const LiveSeats(isLive: false));
    await pumpEventQueue();

    expect(viewModel.state.seats.isLive, isFalse);
    expect(freeInTheBox(), 3);
  });

  test('of an event that does not come, the seats do not matter', () async {
    events.failure = const OfflineFailure();

    await viewModel.load.execute();

    expect(viewModel.state.failure, isA<OfflineFailure>());
    expect(viewModel.state.isWaiting, isFalse);
    expect(seats.watched, isEmpty);

    // Coming back to the app is no reason to ask for them either.
    viewModel
      ..pause()
      ..resume();
    expect(seats.watched, isEmpty);
  });

  test('trying again brings both', () async {
    events.failure = const OfflineFailure();
    await viewModel.load.execute();
    events.failure = null;

    await viewModel.load.execute();

    expect(viewModel.state.failure, isNull);
    expect(viewModel.state.event, isNotNull);
    expect(seats.watched, ['event-1']);
  });

  test('with the app out of sight, asks for nothing', () async {
    await viewModel.load.execute();
    seats.say(LiveSeats(isLive: true, map: someSeats(box: 3)));
    await pumpEventQueue();

    viewModel.pause();
    expect(seats.watched, isEmpty);
    expect(viewModel.state.seats.isLive, isFalse);

    viewModel.resume();
    expect(seats.watched, ['event-1']);
    expect(freeInTheBox(), 3);
  });

  test('closing the screen lets go of the seats', () async {
    final closed = open();
    await closed.load.execute();
    closed.dispose();

    expect(seats.watched, isEmpty);
  });

  group('what was left halfway here', () {
    const moment = Duration(seconds: 1);
    final now = DateTime.utc(2027, 1, 10, 13, 24);
    late FakeTime time;

    Future<EventViewModel> openAt(DateTime now) async {
      time = FakeTime();
      final viewModel = time.run(() {
        final viewModel = open(
          clock: ServerClock()..learn(now, trip: Duration.zero),
        );
        unawaited(viewModel.load.execute());
        return viewModel;
      });
      addTearDown(viewModel.dispose);
      await time.pass(moment);
      return viewModel;
    }

    test('is known while there is time', () async {
      final viewModel = await openAt(now);
      final hold = somePending(
        id: 'hold-1',
        kind: .hold,
        expiresAt: now.add(const Duration(minutes: 10)),
      );

      final elsewhere = somePending(id: 'hold-2', eventId: 'event-2');
      time.run(() => unawaited(pending.keep(elsewhere)));
      await time.pass(moment);
      expect(viewModel.state.pending, isNull);

      time.run(() => unawaited(pending.keep(hold)));
      await time.pass(moment);
      expect(viewModel.state.pending, hold);

      await time.pass(const Duration(minutes: 9, seconds: 56));
      expect(viewModel.state.pending, hold);
      await time.pass(moment);
      expect(viewModel.state.pending, isNull);
    });

    group('may be a place in the line', () {
      final place = somePendingPlace(
        somePlace(turnAt: now.add(const Duration(minutes: 5))),
      );
      final pass = somePass(expiresAt: now.add(const Duration(minutes: 20)));

      setUp(() => pending.items = [place]);

      test('and the turn shows up at its hour', () async {
        final viewModel = await openAt(now);
        line.answers = [Ok(pass)];

        await time.pass(const Duration(minutes: 4, seconds: 58));
        expect(viewModel.state.pending, place);
        expect(line.questions, 0);

        await time.pass(moment);
        expect(viewModel.state.pending, somePendingPass(pass));
        expect(line.asked, ['event-1']);
      });

      test('and nobody asks about it out of sight', () async {
        final viewModel = await openAt(now);
        line.answers = [Ok(pass)];
        time.run(viewModel.pause);

        await time.pass(const Duration(minutes: 6));
        expect(line.questions, 0);

        time.run(viewModel.resume);
        await time.pass(moment);
        expect(viewModel.state.pending, somePendingPass(pass));
      });

      test('and is not asked about over and over', () async {
        final viewModel = await openAt(now);

        await time.pass(const Duration(minutes: 6));

        expect(line.questions, 1);
        expect(viewModel.state.pending, place);
      });
    });
  });

  group('joining the line', () {
    Future<Object?> join() async {
      await viewModel.joinLine.execute();
      return switch (viewModel.joinLine.result) {
        Ok(:final value) => value,
        Failed(:final failure) => failure,
        null => null,
      };
    }

    test('goes through the login first', () async {
      expect(await join(), isTrue);

      expect(sessions.opened, [SignInPage.signIn]);
      expect(sessions.session.value, isNotNull);
    });

    test('goes straight on when the person is in', () async {
      sessions.session.value = FakeSessionRepository.ana;

      expect(await join(), isTrue);

      expect(sessions.opened, isEmpty);
    });

    test('stops when the person gives up on the login', () async {
      sessions.answer = const Ok(false);

      expect(await join(), isFalse);
    });

    test('stops, and says why, when the login does not work', () async {
      sessions.answer = const Failed(SignInFailure());

      expect(await join(), isA<SignInFailure>());
    });
  });

  test('knows what the person can do now', () async {
    expect(viewModel.situation, isNull);
    final startsAt = someDetails().startsAt;

    await viewModel.load.execute();
    withClock(Clock.fixed(startsAt.subtract(const Duration(days: 1))), () {
      expect(viewModel.situation, EventSituation.open);
    });
    withClock(Clock.fixed(startsAt), () {
      expect(viewModel.situation, EventSituation.over);
    });

    seats.say(LiveSeats(isLive: true, map: someSeats(box: 0, stalls: 0)));
    await pumpEventQueue();
    withClock(Clock.fixed(startsAt.subtract(const Duration(days: 1))), () {
      expect(viewModel.situation, EventSituation.soldOut);
    });
  });
}
