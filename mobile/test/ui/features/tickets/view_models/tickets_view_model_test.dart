import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';

import '../../../../fakes/event_reminder.dart';
import '../../../../fakes/fake_notice_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_tickets.dart';

void main() {
  const moment = Duration(seconds: 1);
  final tonight = DateTime.utc(2027, 1, 17);
  final old = Wallet(
    events: [someTickets(startsAt: tonight)],
    updatedAt: DateTime.utc(2027, 1, 10),
  );
  final fresh = Wallet(
    events: [
      someTickets(startsAt: tonight),
      someTickets(
        eventId: 'event-2',
        title: 'Riso Solto',
        startsAt: DateTime.utc(2027, 1, 29, 23, 30),
      ),
    ],
    updatedAt: DateTime.utc(2027, 1, 16, 21, 2),
  );

  late FakeTime time;
  late FakeTicketRepository tickets;
  late FakeSessionRepository sessions;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late ServerClock clock;

  setUp(() {
    time = FakeTime();
    clock = time.run(ServerClock.new)
      ..learn(DateTime.utc(2027, 1, 16, 22), trip: Duration.zero);
    tickets = FakeTicketRepository(wallet: old, next: fresh);
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
  });

  TicketsViewModel ofTheTickets() => TicketsViewModel(
    tickets: tickets,
    sessions: sessions,
    remindOfEvents: eventReminder(
      tickets: tickets,
      settings: settings,
      notices: notices,
      clock: clock,
    ),
    clock: clock,
  );

  Failure? failureOf(Command<void> command) => switch (command.result) {
    Failed(:final failure) => failure,
    _ => null,
  };

  Future<TicketsViewModel> open() async {
    final viewModel = time.run(ofTheTickets);
    addTearDown(viewModel.dispose);
    await time.pass(moment);
    return viewModel;
  }

  test('shows what the phone has while the server does not answer', () async {
    tickets.delay = Completer<void>().future;

    final viewModel = await open();

    expect(viewModel.state.wallet, old);
    expect(viewModel.state.failure, isNull);
  });

  test('brings the new ones without being asked', () async {
    final viewModel = await open();

    expect(viewModel.state.wallet, fresh);
    expect(tickets.questions, 1);
  });

  test('without internet, nothing changes on the screen', () async {
    tickets.failure = const OfflineFailure();

    final viewModel = await open();

    expect(viewModel.state.wallet, old);
    expect(viewModel.state.failure, const OfflineFailure());
  });

  group('when the app comes back', () {
    test('asks again', () async {
      final viewModel = await open();

      time.run(viewModel.resume);
      await time.pass(moment);

      expect(tickets.questions, 2);
    });

    test('and its tab too, one question is enough', () async {
      final viewModel = await open();

      time.run(
        () => viewModel
          ..resume()
          ..resume(),
      );
      await time.pass(moment);

      expect(tickets.questions, 2);
    });

    test('what ended meanwhile goes behind, even with no internet', () async {
      final viewModel = await open();
      expect(viewModel.state.ahead, fresh.events);
      expect(viewModel.state.behind, isEmpty);

      tickets.failure = const OfflineFailure();
      await time.pass(const Duration(hours: 16));
      time.run(viewModel.resume);

      expect(viewModel.state.ahead, [fresh.events.last]);
      expect(viewModel.state.behind, [fresh.events.first]);
    });
  });

  group('with nobody in', () {
    setUp(() => sessions.session.value = null);

    test('does not ask, and keeps what the phone has', () async {
      final viewModel = await open();
      time.run(viewModel.resume);
      await time.pass(moment);

      expect(tickets.questions, 0);
      expect(viewModel.state.isIn, isFalse);
      expect(viewModel.state.wallet, old);
    });

    test('asks as soon as somebody comes in, by any screen', () async {
      final viewModel = await open();

      time.run(() => sessions.session.value = FakeSessionRepository.ana);
      await time.pass(moment);

      expect(viewModel.state.isIn, isTrue);
      expect(viewModel.state.wallet, fresh);
    });

    test('lets in by here too', () async {
      final viewModel = await open();

      time.run(() => unawaited(viewModel.signIn.execute()));
      await time.pass(moment);

      expect(viewModel.signIn.result, isA<Ok<bool>>());
      expect(viewModel.state.wallet, fresh);
    });

    test('a pull is told that there is nobody to ask for', () async {
      final viewModel = await open();

      time.run(() => unawaited(viewModel.refresh.execute()));
      await time.pass(moment);

      expect(failureOf(viewModel.refresh), const SessionEndedFailure());
    });
  });

  test('whoever pulls the page gets to know how it went', () async {
    final viewModel = await open();
    tickets.failure = const OfflineFailure();

    time.run(() => unawaited(viewModel.refresh.execute()));
    await time.pass(moment);
    expect(failureOf(viewModel.refresh), const OfflineFailure());

    tickets.failure = null;
    time.run(() => unawaited(viewModel.refresh.execute()));
    await time.pass(moment);
    expect(viewModel.refresh.result, isA<Ok<void>>());
    expect(viewModel.state.failure, isNull);
  });

  group('the reminder', () {
    // On the day before.
    setUp(
      () => clock.learn(
        tonight.subtract(const Duration(days: 1)),
        trip: Duration.zero,
      ),
    );

    test('goes along with the tickets that come', () async {
      final viewModel = await open();

      expect(viewModel.state.reminder, NoticeStatus.on);
      expect(notices.scheduled.values, [
        for (final event in fresh.events) event.reminder,
      ]);
    });

    test('is offered to who the phone has not asked yet', () async {
      notices
        ..allows = .denied
        ..allowsAfterAsking = .onTime;
      final viewModel = await open();
      expect(viewModel.state.isReminderOffered, isTrue);
      expect(notices.asked, isEmpty);

      time.run(() => unawaited(viewModel.setReminder.execute(true)));
      await time.pass(moment);

      expect(viewModel.state.reminder, NoticeStatus.on);
      expect(viewModel.state.isReminderOffered, isFalse);
      expect(notices.scheduled, hasLength(2));
    });

    test('is offered only once, whatever the answer', () async {
      notices.allows = .denied;
      final viewModel = await open();

      time.run(() => unawaited(viewModel.setReminder.execute(false)));
      await time.pass(moment);
      expect(viewModel.state.reminder, NoticeStatus.off);
      expect(viewModel.state.isReminderOffered, isFalse);
      expect(notices.asked, isEmpty);

      final later = await open();
      expect(later.state.isReminderOffered, isFalse);
    });

    test('is not offered to who is on the way there', () async {
      notices.allows = .denied;
      tickets.next = old;
      clock.learn(
        tonight.subtract(const Duration(hours: 2)),
        trip: Duration.zero,
      );

      expect((await open()).state.isReminderOffered, isFalse);
    });

    test('is looked at again when the person comes back', () async {
      notices.allows = .denied;
      final viewModel = await open();
      expect(viewModel.state.reminder, NoticeStatus.unasked);

      notices.allows = .onTime;
      time.run(viewModel.resume);
      await time.pass(moment);

      expect(viewModel.state.reminder, NoticeStatus.on);
      expect(notices.scheduled, hasLength(2));
    });
  });

  test('the screen may close before the answer', () async {
    final viewModel = time.run(ofTheTickets)..dispose();

    await time.pass(moment);

    expect(viewModel.state.wallet, isNull);
  });
}
