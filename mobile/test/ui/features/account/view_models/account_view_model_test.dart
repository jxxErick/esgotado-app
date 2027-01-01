import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';
import 'package:soldout/ui/features/account/view_models/account_state.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';

import '../../../../fakes/event_reminder.dart';
import '../../../../fakes/fake_check_in_repository.dart';
import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_notice_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_spots.dart';
import '../../../../fakes/some_tickets.dart';
import '../../../../fakes/turn_notifier.dart';

void main() {
  const ana = FakeSessionRepository.ana;
  final starts = DateTime.utc(2027, 1, 17);
  late FakeSessionRepository sessions;
  late FakePendingRepository pending;
  late FakeTicketRepository tickets;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late ServerClock clock;

  setUp(() {
    sessions = FakeSessionRepository();
    pending = FakePendingRepository();
    tickets = FakeTicketRepository();
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    clock = ServerClock()..learn(starts, trip: Duration.zero);
  });

  AccountViewModel ofTheAccount() => AccountViewModel(
    sessions: sessions,
    pending: pending,
    tickets: tickets,
    signOut: SignOutUseCase(
      sessions: sessions,
      seats: FakeSeatRepository(),
      line: FakeWaitingRoomRepository(),
      holds: FakeHoldRepository(),
      orders: FakeOrderRepository(),
      pending: pending,
      tickets: tickets,
      checkIns: FakeCheckInRepository(),
      notices: notices,
    ),
    scheduleTurnNotice: turnNotifier(
      pending: pending,
      settings: settings,
      notices: notices,
    ),
    remindOfEvents: eventReminder(
      tickets: tickets,
      settings: settings,
      notices: notices,
      clock: clock,
    ),
    notices: notices,
    clock: clock,
  );

  AccountViewModel open() {
    final viewModel = ofTheAccount();
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  test('starts with who is already in', () {
    expect(open().state, const AccountState());

    sessions.session.value = ana;
    expect(open().state, const AccountState(session: ana));
  });

  test('counts the orders that wait for a Pix, and only them', () async {
    final viewModel = open();
    await pumpEventQueue();
    expect(viewModel.state.unpaid, 0);

    for (final item in [
      somePending(),
      somePending(id: 'order-2'),
      somePending(id: 'order-3', kind: .card),
      somePending(id: 'hold-4', kind: .hold),
    ]) {
      await pending.keep(item);
    }
    expect(viewModel.state.unpaid, 2);

    await pending.forget();
    expect(viewModel.state.unpaid, 0);
  });

  test('knows if there is a turn to wait for', () async {
    final viewModel = open();

    await pending.keep(somePendingPlace(somePlace()));
    await pumpEventQueue();
    expect(viewModel.state.isInLine, isTrue);

    await pending.keep(somePendingPass(somePass()));
    expect(viewModel.state.isInLine, isFalse);
  });

  test('tells which door the person took, until coming back', () async {
    final viewModel = open();
    final page = Completer<void>();
    sessions.delay = page.future;

    final signingIn = viewModel.signIn.execute(.createAccount);
    expect(viewModel.state.opened, SignInPage.createAccount);
    page.complete();
    await signingIn;

    expect(sessions.opened, [SignInPage.createAccount]);
    expect(viewModel.state, const AccountState(session: ana));
  });

  test('giving up leaves everything as it was', () async {
    final viewModel = open();
    sessions.answer = const Ok(false);

    await viewModel.signIn.execute(.signIn);

    expect(viewModel.state, const AccountState());
  });

  test('says why it did not work, until the next try', () async {
    final viewModel = open();
    sessions.answer = const Failed(OfflineFailure());
    await viewModel.signIn.execute(.signIn);
    expect(viewModel.state, const AccountState(failure: OfflineFailure()));

    final page = Completer<void>();
    sessions.delay = page.future;
    unawaited(viewModel.signIn.execute(.signIn));

    expect(viewModel.state.failure, isNull);
    page.complete();
  });

  test('forgets what did not work, once somebody comes in elsewhere', () async {
    final viewModel = open();
    sessions.answer = const Failed(OfflineFailure());
    await viewModel.signIn.execute(.signIn);

    // On the way to the line, for example.
    sessions.session.value = ana;
    expect(viewModel.state, const AccountState(session: ana));

    await viewModel.signOut.execute();
    expect(viewModel.state, const AccountState());
  });

  test('signing out leaves nobody', () async {
    sessions.session.value = ana;
    final viewModel = open();

    await viewModel.signOut.execute();

    expect(viewModel.state, const AccountState());
  });

  test('counts the tickets that would leave too, while they matter', () async {
    sessions.session.value = ana;
    tickets.wallet = Wallet(events: [someTickets(startsAt: starts)]);
    final viewModel = open();
    await pumpEventQueue();
    expect(viewModel.ticketsAtStake, 2);

    // On the next day.
    clock.learn(starts.add(const Duration(days: 1)), trip: Duration.zero);
    expect(viewModel.ticketsAtStake, 0);

    clock.learn(starts, trip: Duration.zero);
    await viewModel.signOut.execute();
    await pumpEventQueue();
    expect(viewModel.ticketsAtStake, 0);
    expect(tickets.wallet.events, isEmpty);
  });

  test('looks at the notices each time that somebody comes', () async {
    final viewModel = open();
    expect(viewModel.state.turnNotice, isNull);

    viewModel.resume();
    await pumpEventQueue();
    expect(viewModel.state.turnNotice, NoticeStatus.off);
    expect(viewModel.state.eventDayNotice, NoticeStatus.on);

    // In a line, and in the settings of the phone.
    settings.notices[.turn] = true;
    notices.allows = .denied;
    viewModel.resume();
    await pumpEventQueue();
    expect(viewModel.state.turnNotice, NoticeStatus.blocked);
    expect(viewModel.state.eventDayNotice, NoticeStatus.unasked);
  });

  test('turns each notice on and off by itself', () async {
    final viewModel = open();
    await viewModel.setTurnNotice.execute(true);
    await viewModel.setEventDayNotice.execute(false);
    expect(settings.notices, {
      NoticeKind.turn: true,
      NoticeKind.eventDay: false,
    });
    expect(viewModel.state.turnNotice, NoticeStatus.on);
    expect(viewModel.state.eventDayNotice, NoticeStatus.off);

    await viewModel.setTurnNotice.execute(false);
    await viewModel.setEventDayNotice.execute(true);
    expect(viewModel.state.turnNotice, NoticeStatus.off);
    expect(viewModel.state.eventDayNotice, NoticeStatus.on);
  });

  test('a login that ends by itself is told too', () {
    sessions.session.value = ana;
    final viewModel = open();

    sessions.session.value = null;

    expect(viewModel.state.session, isNull);
  });

  test('after closing, it does not listen anymore', () {
    ofTheAccount().dispose();

    expect(() => sessions.session.value = ana, returnsNormally);
  });
}
