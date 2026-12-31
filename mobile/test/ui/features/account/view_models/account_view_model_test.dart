import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';
import 'package:soldout/ui/features/account/view_models/account_state.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/some_pending.dart';

void main() {
  const ana = FakeSessionRepository.ana;
  late FakeSessionRepository sessions;
  late FakePendingRepository pending;

  setUp(() {
    sessions = FakeSessionRepository();
    pending = FakePendingRepository();
  });

  AccountViewModel ofTheAccount() => AccountViewModel(
    sessions: sessions,
    pending: pending,
    signOut: SignOutUseCase(
      sessions: sessions,
      seats: FakeSeatRepository(),
      holds: FakeHoldRepository(),
      orders: FakeOrderRepository(),
      pending: pending,
      tickets: FakeTicketRepository(),
    ),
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
