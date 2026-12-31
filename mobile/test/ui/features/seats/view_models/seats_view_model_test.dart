import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_situation.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_notice.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';
import 'package:soldout/ui/features/seats/view_models/seats_state.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';

const _taken = ServerFailure(
  status: 409,
  type: 'urn:soldout:problem:seat-unavailable',
  title: 'Assento indisponível',
  detail: 'Um dos assentos já foi reservado. Escolha outros.',
);

const _hasAnother = ServerFailure(
  status: 409,
  type: 'urn:soldout:problem:active-hold',
  title: 'Reserva em aberto',
  detail: 'Você já tem uma reserva aberta para este evento.',
  extras: {'holdId': 'hold-0'},
);

void main() {
  late FakeEventRepository events;
  late FakeSeatRepository seats;
  late FakeHoldRepository holds;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;
  late FakeSessionRepository sessions;
  late FakeSettingsRepository settings;
  late SeatsViewModel viewModel;

  /// What the screen would have told, in order.
  late List<SeatNotice> told;

  /// Ten minutes before the end of the hold.
  final now = DateTime.utc(2027, 1, 10, 13, 24);

  SeatsViewModel open({String? sectorId = 'stalls'}) {
    final followLine = lineFollower(line: line, pending: pending);
    final viewModel = SeatsViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      holds: holds,
      holdSeats: HoldSeatsUseCase(
        holds: holds,
        pending: pending,
        line: line,
        followLine: followLine,
      ),
      line: line,
      followLine: followLine,
      pending: pending,
      sessions: sessions,
      settings: settings,
      clock: ServerClock()..learn(now, trip: Duration.zero),
      sectorId: sectorId,
    );
    return viewModel..addListener(() {
      final notice = viewModel.state.notice;
      if (notice == null) return;
      told.add(notice);
      viewModel.noticeShown();
    });
  }

  setUp(() {
    events = FakeEventRepository();
    seats = FakeSeatRepository();
    holds = FakeHoldRepository();
    pending = FakePendingRepository();
    line = FakeWaitingRoomRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    settings = FakeSettingsRepository();
    told = [];
    viewModel = open();
  });
  tearDown(() => viewModel.dispose());

  LiveSeats live([Map<String, SeatStatus> statuses = const {}]) => LiveSeats(
    isLive: true,
    map: SeatMap(
      sectors: [
        wideSector('box'),
        wideSector('stalls', statuses: statuses),
      ],
    ),
  );

  Future<void> hear(LiveSeats news) async {
    seats.say(news);
    await pumpEventQueue();
  }

  Future<void> start([Map<String, SeatStatus> statuses = const {}]) async {
    await viewModel.load.execute();
    await hear(live(statuses));
  }

  Seat seat(String name) => (viewModel.state.sectorSeats?.rows ?? const [])
      .expand((row) => row.seats)
      .firstWhere((seat) => '${seat.row}${seat.number}' == name);

  void touch(List<String> names) => names.map(seat).forEach(viewModel.touch);

  List<String> chosen() => [
    for (final NamedSeat(:row, :number) in viewModel.state.chosen)
      '$row$number',
  ];

  group('opening', () {
    test('brings the event and the seats', () async {
      expect(viewModel.state.isWaiting, isTrue);

      await start();

      expect(viewModel.state.event, someDetails());
      expect(viewModel.state.sector?.id, 'stalls');
      expect(viewModel.state.sectorSeats?.rows, hasLength(10));
      expect(viewModel.situation, isNotNull);
    });

    test('starts with what the last screen had', () async {
      viewModel.dispose();
      events.seenBefore = someDetails();
      seats.choices['event-1'] = [aSeat('C7')];
      holds.open.value = {'event-1': someHold()};

      viewModel = open(sectorId: null);

      expect(viewModel.state.event, someDetails());
      expect(viewModel.state.chosen, [aSeat('C7')]);
      expect(viewModel.state.hold, someHold());
    });

    test('goes on without internet when it already knew the event', () async {
      viewModel.dispose();
      events
        ..seenBefore = someDetails()
        ..failure = const OfflineFailure();
      viewModel = open();

      await start();

      expect(viewModel.state.failure, isNull);
      expect(seats.watched, ['event-1']);
    });

    test('of an event that does not come, the seats do not matter', () async {
      events.failure = const OfflineFailure();

      await viewModel.load.execute();

      expect(viewModel.state.failure, isA<OfflineFailure>());
      expect(seats.watched, isEmpty);
      viewModel
        ..pause()
        ..resume();
      expect(seats.watched, isEmpty);

      events.failure = null;
      await start();
      expect(viewModel.state.failure, isNull);
    });

    test('picks a sector with room, and then leaves it alone', () async {
      viewModel.dispose();
      viewModel = open(sectorId: null);
      await viewModel.load.execute();
      expect(viewModel.state.sectorId, isNull);

      await hear(LiveSeats(isLive: true, map: someSeats(box: 0)));
      expect(viewModel.state.sectorId, 'stalls');

      await hear(LiveSeats(isLive: true, map: someSeats(stalls: 0)));
      expect(viewModel.state.sectorId, 'stalls');

      viewModel.openSector('box');
      expect(viewModel.state.sector?.name, 'Camarote');
    });

    test('remembers how the person likes to choose', () async {
      await start();
      expect(viewModel.state.usualView, SeatView.map);

      viewModel.show(.list);

      expect(viewModel.state.pickedView, SeatView.list);
      expect(await settings.seatView(), SeatView.list);
    });
  });

  group('with the app out of sight', () {
    test('asks for nothing, and comes back to the same map', () async {
      await start();

      viewModel.pause();
      expect(seats.watched, isEmpty);
      expect(viewModel.state.seats.isLive, isFalse);

      viewModel.resume();
      expect(seats.watched, ['event-1']);
      expect(viewModel.state.sectorSeats, isNotNull);
    });

    test('without the connection, keeps what it knew', () async {
      await start();

      await hear(const LiveSeats(isLive: false));

      expect(viewModel.state.seats.isLive, isFalse);
      expect(viewModel.state.sectorSeats?.rows, hasLength(10));
    });

    test('closing the screen lets go of everything', () async {
      final closed = open();
      await closed.load.execute();
      closed.dispose();

      expect(seats.watched, isEmpty);
      holds.open.value = {'event-1': someHold()};
      expect(closed.state.hold, isNull);
    });
  });

  group('choosing', () {
    test('takes a seat, and gives it back', () async {
      await start();

      touch(['C8', 'C7']);
      expect(chosen(), ['C7', 'C8']);
      expect(viewModel.state.chosen.first, aSeat('C7'));

      touch(['C7']);
      expect(chosen(), ['C8']);
      expect(told, isEmpty);
    });

    test('goes across the sectors, in the order of the map', () async {
      await start();
      touch(['C7', 'A10', 'A9']);
      viewModel.openSector('box');
      touch(['A1']);

      expect(viewModel.state.chosen, [
        aSeat('A1', sector: 'box'),
        aSeat('A9'),
        aSeat('A10'),
        aSeat('C7'),
      ]);
    });

    test('lasts longer than the screen', () async {
      await start();
      touch(['C7']);
      viewModel.dispose();

      viewModel = open();

      expect(chosen(), ['C7']);
    });

    test('says why a seat cannot be', () async {
      await start({'C2': .sold});

      touch(['C2']);

      expect(chosen(), isEmpty);
      expect(told.single, isA<SeatTaken>());
    });

    test('stops at what an order takes', () async {
      await start();

      touch(['C1', 'C2', 'C3', 'C4', 'C5']);

      expect(chosen(), ['C1', 'C2', 'C3', 'C4']);
      expect(told.single, isA<LimitReached>());
    });

    test('loses what somebody else takes, and says so once', () async {
      await start();
      touch(['C7', 'C8']);

      await hear(live({'C7': .held}));
      await hear(live({'C7': .held, 'D1': .held}));

      expect(chosen(), ['C8']);
      expect(seats.choices['event-1'], [aSeat('C8')]);
      expect(
        told.single,
        isA<SeatsLost>().having((it) => it.seats, 'seats', [aSeat('C7')]),
      );
    });

    test('finds out what was lost while nobody was looking', () async {
      await start();
      touch(['C7']);
      viewModel
        ..pause()
        ..resume();

      await hear(live({'C7': .sold}));

      expect(chosen(), isEmpty);
      expect(told.single, isA<SeatsLost>());
    });
  });

  group('holding', () {
    test('gives the seats to the person, and ends the choice', () async {
      await start();
      touch(['C7', 'C8']);

      await viewModel.reserve.execute();

      expect(holds.asked, [
        ['stalls-C7', 'stalls-C8'],
      ]);
      expect(viewModel.state.hold?.seats, [aSeat('C7'), aSeat('C8')]);
      expect(chosen(), isEmpty);
      expect(told, isEmpty);
      expect(pending.items.single.id, 'hold-1');
    });

    test('is not a reason to lose the seats', () async {
      await start();
      touch(['C7', 'C8']);
      final answer = Completer<void>();
      holds.delay = answer.future;

      final running = viewModel.reserve.execute();
      await pumpEventQueue();
      // The stream is faster than the answer.
      await hear(live({'C7': .held, 'C8': .held}));
      expect(chosen(), ['C7', 'C8']);

      // Nor is it a time to change them.
      expect(viewModel.isBusy, isTrue);
      viewModel.touch(aFreeSeat);
      expect(chosen(), ['C7', 'C8']);

      answer.complete();
      await running;
      expect(viewModel.state.hold?.seats, hasLength(2));
      expect(told, isEmpty);
    });

    test('keeps the seats when no answer comes', () async {
      await start();
      touch(['C7']);
      holds.failures.add(const NoAnswerFailure());

      await viewModel.reserve.execute();
      await hear(live({'C7': .held}));

      expect(chosen(), ['C7']);
      expect(
        told.single,
        isA<HoldRefused>().having(
          (it) => it.failure,
          'failure',
          isA<NoAnswerFailure>(),
        ),
      );

      await viewModel.reserve.execute();
      expect(viewModel.state.hold?.seats, [aSeat('C7')]);
    });

    test('tells which seat was taken on the way', () async {
      await start();
      touch(['C7', 'C8']);
      final answer = Completer<void>();
      holds
        ..failures.add(_taken)
        ..delay = answer.future;

      final running = viewModel.reserve.execute();
      await pumpEventQueue();
      await hear(live({'C7': .held}));
      expect(told, isEmpty);
      answer.complete();
      await running;

      expect(chosen(), ['C8']);
      expect(told.single, isA<SeatsLost>());
    });

    test('uses the words of the server when the map is late', () async {
      await start();
      touch(['C7', 'C8']);
      holds.failures.add(_taken);

      await viewModel.reserve.execute();

      expect(chosen(), ['C7', 'C8']);
      expect(
        told.single,
        isA<HoldRefused>().having((it) => it.failure, 'failure', _taken),
      );
    });

    group('takes a login', () {
      setUp(() => sessions.session.value = null);

      test('and goes on after it', () async {
        await start();
        touch(['C7']);
        final page = Completer<void>();
        sessions.delay = page.future;

        final running = viewModel.reserve.execute();
        await pumpEventQueue();
        expect(viewModel.state.isSigningIn, isTrue);
        expect(holds.asked, isEmpty);

        page.complete();
        await running;
        expect(sessions.opened, [SignInPage.signIn]);
        expect(viewModel.state.isSigningIn, isFalse);
        expect(viewModel.state.hold, isNotNull);
      });

      test('and stops when the person gives up on it', () async {
        await start();
        touch(['C7']);
        sessions.answer = const Ok(false);

        await viewModel.reserve.execute();

        expect(holds.asked, isEmpty);
        expect(chosen(), ['C7']);
        expect(told, isEmpty);
      });

      test('and says why when it does not work', () async {
        await start();
        touch(['C7']);
        sessions.answer = const Failed(SignInFailure());

        await viewModel.reserve.execute();

        expect(told.single, isA<HoldRefused>());
      });

      test('and asks for nothing if all was taken during it', () async {
        await start();
        touch(['C7']);
        sessions.delay = hear(live({'C7': .held}));

        await viewModel.reserve.execute();

        expect(holds.asked, isEmpty);
        expect(told.single, isA<SeatsLost>());
      });
    });

    test('takes another login when the last one is over', () async {
      await start();
      touch(['C7']);
      holds
        ..failures.add(const SessionEndedFailure())
        ..delay = Future(() => sessions.session.value = null);

      await viewModel.reserve.execute();

      expect(sessions.opened, hasLength(1));
      expect(holds.asked, hasLength(2));
      expect(viewModel.state.hold, isNotNull);
      expect(told, isEmpty);
    });

    test('does not ask for a login over and over', () async {
      await start();
      touch(['C7']);
      holds.failures.addAll(const [
        SessionEndedFailure(),
        SessionEndedFailure(),
      ]);

      await viewModel.reserve.execute();

      expect(holds.asked, hasLength(2));
      expect(told.single, isA<HoldRefused>());
    });
  });

  group('with a hold from before', () {
    setUp(() async {
      await start();
      touch(['D1', 'D2']);
      holds
        ..failures.add(_hasAnother)
        ..truth = someHold(id: 'hold-0');
    });

    test('shows it, and does not forget the choice', () async {
      await viewModel.reserve.execute();

      expect(
        told.single,
        isA<HoldFound>().having((it) => it.hold.id, 'hold', 'hold-0'),
      );
      expect(viewModel.state.hold?.id, 'hold-0');
      expect(chosen(), ['D1', 'D2']);
    });

    test('is the choice itself, when the app was closed halfway', () async {
      holds.truth = someHold(id: 'hold-0', seats: [aSeat('D2'), aSeat('D1')]);

      await viewModel.reserve.execute();

      expect(told, isEmpty);
      expect(chosen(), isEmpty);
      expect(viewModel.state.hold?.id, 'hold-0');
    });

    test('goes on with it', () async {
      await viewModel.reserve.execute();

      viewModel.giveUpChoice();

      expect(chosen(), isEmpty);
      expect(viewModel.state.hold?.id, 'hold-0');
    });

    test('or changes it for the chosen seats', () async {
      await viewModel.reserve.execute();
      told.clear();

      await viewModel.swap.execute();

      expect(holds.released, ['hold-0']);
      expect(holds.asked.last, ['stalls-D1', 'stalls-D2']);
      expect(viewModel.state.hold?.id, 'hold-2');
      expect(told, isEmpty);
    });

    test('keeps it when it cannot be let go', () async {
      await viewModel.reserve.execute();
      told.clear();
      holds.releaseFailure = const OfflineFailure();

      await viewModel.swap.execute();

      expect(holds.asked, hasLength(1));
      expect(viewModel.state.hold?.id, 'hold-0');
      expect(told.single, isA<ReleaseRefused>());
    });

    test('asks again when it ended on the way', () async {
      holds.truth = someHold(id: 'hold-0', status: .expired, seats: []);

      await viewModel.reserve.execute();

      expect(holds.asked, hasLength(2));
      expect(viewModel.state.hold?.id, 'hold-2');
      expect(told, isEmpty);
    });

    test('but not forever', () async {
      holds
        ..failures.add(_hasAnother)
        ..truth = someHold(id: 'hold-0', status: .expired, seats: []);

      await viewModel.reserve.execute();

      expect(holds.asked, hasLength(2));
      expect(told.single, isA<HoldRefused>());
    });

    test('says so when nobody can tell what is in it', () async {
      holds.truth = null;

      await viewModel.reserve.execute();

      expect(told.single, isA<HoldRefused>());
      expect(viewModel.state.hold, isNull);
    });
  });

  group('letting go', () {
    setUp(() async {
      holds.open.value = {'event-1': someHold()};
      pending.items = [somePending(id: 'hold-1', kind: .hold)];
      await start({'C7': .held, 'C8': .held});
    });

    test('gives the seats back', () async {
      await viewModel.release.execute();

      expect(holds.released, ['hold-1']);
      expect(viewModel.state.hold, isNull);
      expect(pending.items, isEmpty);
      expect(told, [
        isA<SeatsReleased>().having((it) => it.seats, 'seats', [
          aSeat('C7'),
          aSeat('C8'),
        ]),
      ]);
    });

    test('says how the hold ended, when it was before this', () async {
      holds.releaseStatus = .paid;

      await viewModel.release.execute();

      expect(told, [
        isA<HoldEnded>().having((it) => it.status, 'status', HoldStatus.paid),
      ]);
    });

    test('says nothing to who gives up on the login', () async {
      sessions
        ..session.value = null
        ..answer = const Ok(false);

      await viewModel.release.execute();

      expect(holds.released, isEmpty);
      expect(viewModel.state.hold, isNotNull);
      expect(told, isEmpty);
    });

    test('keeps them when no answer comes', () async {
      holds.releaseFailure = const NoAnswerFailure();

      await viewModel.release.execute();

      expect(viewModel.state.hold, isNotNull);
      expect(told.single, isA<ReleaseRefused>());
    });

    test('does nothing without a hold', () async {
      await viewModel.release.execute();
      await viewModel.release.execute();

      expect(holds.released, ['hold-1']);
    });

    test('brings back the choice, but for what was lost meanwhile', () async {
      seats.choices['event-1'] = [aSeat('D1'), aSeat('D2')];
      viewModel.dispose();
      viewModel = open();
      await start({'C7': .held, 'C8': .held, 'D1': .sold});
      expect(told, isEmpty);

      await viewModel.release.execute();

      expect(chosen(), ['D2']);
      expect(told.single, isA<SeatsLost>());
    });
  });

  group('the hold that is an order already', () {
    test('is known while the order waits for the payment', () async {
      pending.items = [somePending()];
      await start();
      expect(viewModel.state.isOrdered, isTrue);

      await pending.drop('order-1');

      expect(viewModel.state.isOrdered, isFalse);
    });

    test('is not one that still has no order, nor one of another event', () {
      pending.items = [
        somePending(id: 'hold-1', kind: .hold),
        somePending(eventId: 'event-2'),
      ];
      unawaited(viewModel.load.execute());

      expect(viewModel.state.isOrdered, isFalse);
    });

    test('nobody listens to after the screen is gone', () async {
      final other = open();
      await other.load.execute();
      other.dispose();

      await pending.follow(someOrder());

      expect(other.state.isOrdered, isFalse);
    });
  });

  group('the hold that ends somewhere else', () {
    Future<void> hold() async {
      holds.open.value = {'event-1': someHold()};
      await start({'C7': .held, 'C8': .held});
    }

    HoldStatus? toldStatus() => switch (told) {
      // The count is from before: the server only says that it is over.
      [HoldEnded(:final status, seatCount: 2)] => status,
      _ => null,
    };

    test('is found out when the connection comes back', () async {
      await hold();
      pending.items = [somePending(id: 'hold-1', kind: .hold)];
      final asked = holds.refreshes;
      holds.truth = someHold(status: .paid, seats: []);

      await hear(const LiveSeats(isLive: false));
      expect(holds.refreshes, asked);
      await hear(live({'C7': .sold, 'C8': .sold}));

      expect(holds.refreshes, asked + 1);
      expect(viewModel.state.hold, isNull);
      expect(toldStatus(), HoldStatus.paid);
      expect(pending.items, isEmpty);
    });

    test('is found out when one of its seats changes', () async {
      await hold();
      final asked = holds.refreshes;

      await hear(live({'C7': .held, 'C8': .held, 'D1': .held}));
      expect(holds.refreshes, asked);

      holds.truth = someHold(status: .released, seats: []);
      await hear(live({'C8': .held}));

      expect(toldStatus(), HoldStatus.released);
    });

    test('is told only once', () async {
      await hold();
      holds.truth = someHold(status: .released, seats: []);

      await hear(live({'C8': .held}));
      await hear(live());

      expect(told, hasLength(1));
    });

    test('is not news when it was this person who ended it', () async {
      await hold();
      await viewModel.release.execute();
      told.clear();

      await hear(live());

      expect(told, isEmpty);
    });

    test('runs out of time by the clock of the server', () async {
      final time = FakeTime();
      viewModel.dispose();
      holds.open.value = {'event-1': someHold()};
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel;
      });
      await time.pass(const Duration(minutes: 9, seconds: 59));
      expect(viewModel.state.hold, isNotNull);

      holds.truth = someHold(status: .expired, seats: []);
      await time.pass(const Duration(seconds: 3));

      expect(viewModel.state.hold, isNull);
      expect(toldStatus(), HoldStatus.expired);
    });

    test('is asked about without hurry when it is past its time', () async {
      final time = FakeTime();
      viewModel.dispose();
      holds.open.value = {
        'event-1': someHold(expiresAt: now.subtract(const Duration(hours: 3))),
      };
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel;
      });

      await time.pass(const Duration(seconds: 10));

      expect(holds.refreshes, 10);
    });

    test('runs out of time while the server is at it', () async {
      final time = FakeTime();
      final answer = Completer<void>();
      viewModel.dispose();
      holds
        ..open.value = {'event-1': someHold()}
        ..delay = answer.future
        ..releaseFailure = const NoAnswerFailure();
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        unawaited(viewModel.release.execute());
        return viewModel;
      });
      await time.pass(const Duration(minutes: 11));
      expect(holds.refreshes, 0);

      holds.truth = someHold(status: .expired, seats: []);
      answer.complete();
      await time.pass(const Duration(seconds: 3));

      expect(viewModel.state.hold, isNull);
      expect(told, [
        isA<ReleaseRefused>(),
        isA<HoldEnded>().having(
          (it) => it.status,
          'status',
          HoldStatus.expired,
        ),
      ]);
    });

    test('does not count the time that nobody sees', () async {
      final time = FakeTime();
      viewModel.dispose();
      holds.open.value = {'event-1': someHold()};
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel..pause();
      });

      await time.pass(const Duration(minutes: 11));

      expect(holds.refreshes, 0);
    });
  });

  group('joining the line', () {
    test('goes through the login first', () async {
      sessions.session.value = null;

      await viewModel.joinLine.execute();

      expect(sessions.opened, hasLength(1));
      expect(
        viewModel.joinLine.result,
        isA<Ok<bool>>().having((it) => it.value, 'is in', isTrue),
      );
    });
  });

  group('with a line,', () {
    /// Five minutes to the turn, and a pass that is good for ten after it.
    final place = somePlace(turnAt: now.add(const Duration(minutes: 5)));
    final pass = somePass(expiresAt: now.add(const Duration(minutes: 15)));
    late FakeTime time;

    setUp(() {
      viewModel.dispose();
      events.event = someDetails(hasWaitingRoom: true);
    });

    /// On a clock that only walks when told to.
    Future<void> openOnTime() async {
      time = FakeTime();
      viewModel = time.run(() {
        final viewModel = open();
        unawaited(viewModel.load.execute());
        return viewModel;
      });
      await time.pass(const Duration(seconds: 1));
      time.run(() => seats.say(live()));
      await time.pass(const Duration(seconds: 1));
    }

    test('looks for a pass from the site, or from another phone', () async {
      line.answers = [Ok(pass)];
      viewModel = open();
      await start();

      expect(line.asked, ['event-1']);
      expect(viewModel.situation, EventSituation.open);
      expect(told, isEmpty);

      touch(['C7']);
      await viewModel.reserve.execute();
      expect(holds.passes, [pass]);
      expect(viewModel.state.hold, isNotNull);
    });

    test('asks for nothing of somebody that it does not know', () async {
      sessions.session.value = null;
      viewModel = open();
      await start();

      expect(line.questions, 0);
      expect(viewModel.situation, EventSituation.hasLine);
    });

    test('does not ask for a pass that it has', () async {
      line = FakeWaitingRoomRepository(known: [pass]);
      viewModel = open();
      await start();

      expect(line.questions, 0);
      expect(viewModel.situation, EventSituation.open);
    });

    test('the seats open when the turn comes', () async {
      line
        ..spots.value = {'event-1': place}
        ..answers = [Ok(place), Ok(pass)];
      await openOnTime();
      expect(viewModel.situation, EventSituation.hasLine);

      await time.pass(const Duration(minutes: 4, seconds: 57));
      expect(told, isEmpty);
      await time.pass(const Duration(seconds: 1));

      expect(told.single, isA<TurnCame>());
      expect(viewModel.situation, EventSituation.open);
    });

    test('a turn that is late is asked about without hurry', () async {
      line
        ..spots.value = {'event-1': place}
        ..answers = [Ok(place)];
      await openOnTime();
      final questions = line.questions;

      await time.pass(const Duration(minutes: 5, seconds: 8));

      // The same answer is not news, and the next question waits for another.
      expect(line.questions, questions + 1);
    });

    test('the seats close again at the end of the pass', () async {
      line = FakeWaitingRoomRepository(known: [pass]);
      await openOnTime();
      touch(['C7']);

      await time.pass(const Duration(minutes: 14, seconds: 57));
      expect(viewModel.situation, EventSituation.open);
      await time.pass(const Duration(seconds: 1));

      expect(viewModel.situation, EventSituation.hasLine);
      expect(viewModel.state.hasLostTurnAt(viewModel.now), isTrue);
      expect(chosen(), ['C7']);
      expect(line.questions, 0);
    });

    test('with nobody looking, no turn is waited for', () async {
      line
        ..spots.value = {'event-1': place}
        ..answers = [Ok(place), Ok(pass)];
      await openOnTime();
      time.run(viewModel.pause);
      await time.pass(const Duration(minutes: 6));
      expect(told, isEmpty);

      time.run(viewModel.resume);
      await time.pass(const Duration(seconds: 2));

      expect(told.single, isA<TurnCame>());
    });
  });

  test('an answer after the screen has closed is of no use', () async {
    await start();
    touch(['C7']);
    final answer = Completer<void>();
    holds.delay = answer.future;
    final closed = open();
    await closed.load.execute();
    final running = closed.reserve.execute();

    closed.dispose();
    answer.complete();
    await running;

    expect(closed.state, isA<SeatsState>());
    expect(told, isEmpty);
  });
}

const aFreeSeat = Seat(
  id: 'stalls-D1',
  row: 'D',
  number: 1,
  status: .available,
);
