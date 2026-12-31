import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_state.dart';
import 'package:soldout/ui/features/waiting_room/view_models/waiting_room_view_model.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_notice_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_spots.dart';
import '../../../../fakes/turn_notifier.dart';

void main() {
  /// As in the drawing, about a quarter of an hour before the turn.
  final now = DateTime.utc(2027, 1, 10, 13, 4);
  const moment = Duration(milliseconds: 500);

  late FakeTime time;
  late FakeWaitingRoomRepository line;
  late FakeEventRepository events;
  late FakePendingRepository pending;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late FakeSessionRepository sessions;
  late WaitingRoomViewModel viewModel;

  setUp(() {
    time = FakeTime();
    line = FakeWaitingRoomRepository()..answers = [Ok(somePlace())];
    events = FakeEventRepository()..seenBefore = someDetails();
    pending = FakePendingRepository();
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
  });

  WaitingRoomState state() => viewModel.state;

  Future<void> open({bool isJoining = false}) async {
    viewModel = time.run(() {
      final viewModel = WaitingRoomViewModel(
        eventId: 'event-1',
        isJoining: isJoining,
        line: line,
        followLine: lineFollower(
          line: line,
          events: events,
          pending: pending,
          settings: settings,
          notices: notices,
        ),
        scheduleNotice: turnNotifier(
          pending: pending,
          settings: settings,
          notices: notices,
        ),
        notices: notices,
        events: events,
        pending: pending,
        sessions: sessions,
        clock: ServerClock()..learn(now, trip: Duration.zero),
      );
      unawaited(viewModel.load.execute());
      return viewModel;
    });
    addTearDown(viewModel.dispose);
    await time.pass(moment);
  }

  group('opening', () {
    test('takes a place for whoever asked for one', () async {
      line.delay = time.run(() => Future<void>.delayed(moment * 2));
      await open(isJoining: true);
      expect(state().spot, isNull);
      expect(state().isJoining, isTrue);
      expect(state().title, 'Noite do Rock');

      await time.pass(moment * 2);
      expect(line.joined, ['event-1']);
      expect(state().spot, somePlace());
      expect(state().isJoining, isFalse);
      expect(pending.items, [somePendingPlace(somePlace())]);
    });

    test('only looks for the one of whoever comes back', () async {
      await open();

      expect(line.joined, isEmpty);
      expect(line.asked, ['event-1']);
      expect(state().spot, somePlace());
    });

    test('starts with what the phone knew', () async {
      line
        ..spots.value = {'event-1': somePlace(position: 5000)}
        ..delay = Completer<void>().future;
      await open();

      expect(state().spot, somePlace(position: 5000));
    });

    test('but a turn takes the word of the server', () async {
      for (final spot in [somePass(), someLostTurn()]) {
        line
          ..spots.value = {'event-1': spot}
          ..delay = Completer<void>().future;
        await open();

        expect(state().spot, isNull);
      }
    });
  });

  group('the event', () {
    setUp(() => events.seenBefore = null);

    test('that nobody saw before comes after the place', () async {
      await open();

      expect(state().spot, somePlace());
      expect(state().title, someDetails().title);
      expect(state().startsAt, someDetails().startsAt);
    });

    test('has a name even with no internet, if the phone kept it', () async {
      events.failure = const OfflineFailure();
      line
        ..answers = [const Failed(OfflineFailure())]
        ..spots.value = {'event-1': somePlace()};
      pending.items = [somePendingPlace(somePlace())];
      await open();

      expect(state().title, 'Noite do Rock');
      expect(state().startsAt, isNull);
      expect(state().spot, somePlace());
    });
  });

  group('while the person looks', () {
    test('asks when the server said to, and not before', () async {
      await open();
      line.answers = [
        Ok(somePlace(position: 4512, askAgainIn: const Duration(seconds: 9))),
      ];

      await time.pass(const Duration(seconds: 29));
      expect(line.questions, 1);

      await time.pass(const Duration(seconds: 1));
      expect(line.questions, 2);
      expect(state().spot, isA<PlaceInLine>());

      await time.pass(const Duration(seconds: 9));
      expect(line.questions, 3);
    });

    test('stops when the turn comes', () async {
      line.answers = [Ok(somePlace()), Ok(somePass())];
      await open();

      await time.pass(const Duration(minutes: 2));

      expect(state().spot, somePass());
      expect(line.questions, 2);
      expect(pending.items, [somePendingPass(somePass())]);
    });

    test('keeps the last number when an answer does not come', () async {
      line.answers = [Ok(somePlace()), const Failed(OfflineFailure())];
      await open();
      await time.pass(const Duration(seconds: 30));

      expect(state().spot, somePlace());
      expect(state().failure, isA<OfflineFailure>());
      expect(state().wall, isNull);

      // And asks again without hurry, until one does.
      line.answers = [Ok(somePlace(position: 4512))];
      expect(line.questions, 2);
      await time.pass(const Duration(seconds: 5));
      expect(line.questions, 3);
      expect(state().spot, somePlace(position: 4512));
      expect(state().failure, isNull);
    });

    test('goes on trying to come in when an answer gets lost', () async {
      line.answers = [const Failed(NoAnswerFailure()), Ok(somePlace())];
      await open(isJoining: true);
      expect(state().isJoining, isTrue);
      expect(state().failure, isA<NoAnswerFailure>());

      await time.pass(const Duration(seconds: 5));

      // Coming in twice is coming in once.
      expect(line.joined, hasLength(2));
      expect(state().spot, somePlace());
    });
  });

  group('while nobody looks', () {
    test('asks nothing, and asks at once when somebody does', () async {
      await open();
      time.run(viewModel.pause);
      await time.pass(const Duration(minutes: 5));
      expect(line.questions, 1);

      time.run(viewModel.resume);
      await time.pass(moment);
      expect(line.questions, 2);
    });

    test('an answer on its way starts nothing else', () async {
      line.delay = time.run(() => Future<void>.delayed(moment * 2));
      await open();
      time.run(viewModel.pause);

      await time.pass(const Duration(minutes: 5));

      expect(state().spot, somePlace());
      expect(line.questions, 1);
    });

    test('a turn that came does not need another question', () async {
      line.answers = [Ok(somePass())];
      await open();

      time.run(() {
        viewModel
          ..pause()
          ..resume();
      });
      await time.pass(moment);

      expect(line.questions, 1);
    });
  });

  group('the notice of the turn', () {
    test('is off until the person wants it', () async {
      await open();

      expect(state().notice, NoticeStatus.off);
      expect(notices.scheduled, isEmpty);
    });

    test('is turned on for the hour on the screen, and off again', () async {
      await open();

      time.run(() => unawaited(viewModel.turnNoticeOn.execute()));
      await time.pass(moment);
      expect(state().notice, NoticeStatus.on);
      expect(
        notices.scheduled.values.single,
        isA<TurnNotice>().having((it) => it.turnAt, 'turn', somePlace().turnAt),
      );

      time.run(() => unawaited(viewModel.turnNoticeOff.execute()));
      await time.pass(moment);
      expect(state().notice, NoticeStatus.off);
      expect(notices.scheduled, isEmpty);
    });

    test('that was wanted before is on from the start', () async {
      settings.notices[.turn] = true;
      await open(isJoining: true);

      expect(state().notice, NoticeStatus.on);
      expect(notices.scheduled, hasLength(1));
    });

    test('may be late, until the person lets it be on time', () async {
      notices
        ..allows = .late
        ..allowsAfterAlarms = .onTime;
      await open();

      time.run(() => unawaited(viewModel.turnNoticeOn.execute()));
      await time.pass(moment);
      expect(state().notice, NoticeStatus.late);

      time.run(() => unawaited(viewModel.askToBeOnTime.execute()));
      await time.pass(moment);
      expect(state().notice, NoticeStatus.on);
    });

    test('is looked at again when the person comes back', () async {
      settings.notices[.turn] = true;
      notices.allows = .denied;
      await open();
      expect(state().notice, NoticeStatus.blocked);

      time.run(viewModel.openNoticeSettings);
      expect(notices.asked, ['for the settings']);
      notices.allows = .onTime;
      time.run(() {
        viewModel
          ..pause()
          ..resume();
      });
      await time.pass(moment);

      expect(state().notice, NoticeStatus.on);
      expect(notices.scheduled, hasLength(1));
    });
  });

  group('out of the line', () {
    test('it is up to the person to start over', () async {
      line.answers = [Ok(someLostTurn())];
      await open();
      expect(state().spot, someLostTurn());
      await time.pass(const Duration(minutes: 1));
      expect(line.joined, isEmpty);

      line
        ..answers = [Ok(somePlace())]
        ..delay = time.run(() => Future<void>.delayed(moment * 2));
      time.run(() => unawaited(viewModel.join.execute()));
      await time.pass(moment);
      // What was lost is not on the screen while the new place comes.
      expect(state().spot, isNull);
      expect(state().isJoining, isTrue);

      await time.pass(moment * 2);
      expect(line.joined, ['event-1']);
      expect(state().spot, somePlace());
    });

    test('whoever never was in it may come in', () async {
      line.answers = [const Failed(notInLine)];
      await open();
      expect(state().isOut, isTrue);
      expect(line.questions, 1);

      line.answers = [Ok(somePlace())];
      time.run(() => unawaited(viewModel.join.execute()));
      await time.pass(moment);

      expect(state().isOut, isFalse);
      expect(state().failure, isNull);
      expect(state().spot, somePlace());
    });

    test('an event that is not there has no line to come into', () async {
      line.answers = [const Failed(notInLine)];
      await open(isJoining: true);

      expect(state().isOut, isFalse);
      expect(state().wall, notInLine);
    });

    test('a line that closed is not asked about again', () async {
      line.answers = [const Failed(salesOver)];
      await open(isJoining: true);
      expect(state().wall, salesOver);
      expect(state().isOut, isFalse);

      time.run(viewModel.resume);
      await time.pass(const Duration(minutes: 1));
      expect(line.questions, 1);
    });
  });

  group('with nobody in', () {
    setUp(() => sessions.session.value = null);

    test('the login comes first, and the place right after', () async {
      await open(isJoining: true);
      expect(state().wall, isA<SessionEndedFailure>());
      expect(line.questions, 0);

      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);

      expect(line.joined, ['event-1']);
      expect(state().wall, isNull);
      expect(state().spot, somePlace());
    });

    test('giving up on the login changes nothing', () async {
      sessions.answer = const Ok(false);
      await open(isJoining: true);

      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);

      expect(state().wall, isA<SessionEndedFailure>());
      expect(line.questions, 0);
    });

    test('a login that ends on the way is asked for again', () async {
      sessions.session.value = FakeSessionRepository.ana;
      line.answers = [const Failed(SessionEndedFailure())];
      await open();

      expect(state().wall, isA<SessionEndedFailure>());
      await time.pass(const Duration(minutes: 1));
      expect(line.questions, 1);
    });
  });
}
