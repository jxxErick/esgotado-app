import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/command.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';

import '../../../../fakes/fake_session_repository.dart';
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
  late ServerClock clock;

  setUp(() {
    time = FakeTime();
    clock = time.run(ServerClock.new)
      ..learn(DateTime.utc(2027, 1, 16, 22), trip: Duration.zero);
    tickets = FakeTicketRepository(wallet: old, next: fresh);
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
  });

  Failure? failureOf(Command<void> command) => switch (command.result) {
    Failed(:final failure) => failure,
    _ => null,
  };

  Future<TicketsViewModel> open() async {
    final viewModel = time.run(
      () =>
          TicketsViewModel(tickets: tickets, sessions: sessions, clock: clock),
    );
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

  test('the screen may close before the answer', () async {
    final viewModel = time.run(
      () =>
          TicketsViewModel(tickets: tickets, sessions: sessions, clock: clock),
    )..dispose();

    await time.pass(moment);

    expect(viewModel.state.wallet, isNull);
  });
}
