import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_seats.dart';

void main() {
  late FakeEventRepository events;
  late FakeSeatRepository seats;
  late EventViewModel viewModel;

  setUp(() {
    events = FakeEventRepository();
    seats = FakeSeatRepository();
    viewModel = EventViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      clock: ServerClock(),
    );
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
    final closed = EventViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      clock: ServerClock(),
    );
    await closed.load.execute();
    closed.dispose();

    expect(seats.watched, isEmpty);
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
