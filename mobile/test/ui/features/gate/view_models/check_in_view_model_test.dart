import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/check_in.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_state.dart';
import 'package:soldout/ui/features/gate/view_models/check_in_view_model.dart';

import '../../../../fakes/fake_check_in_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_time.dart';
import '../../../../fakes/some_check_ins.dart';

void main() {
  const forbidden = ServerFailure(
    status: 403,
    type: 'urn:soldout:problem:forbidden',
    title: 'Sem permissão',
    detail: 'Sua conta não pode fazer isso.',
  );
  const good = ValidCheckIn(ticket: seatC8);

  /// How often the camera tells of what is in front of it.
  const glance = Duration(milliseconds: 250);

  late FakeTime time;
  late FakeCheckInRepository checkIns;
  late FakeSessionRepository sessions;
  late CheckInViewModel viewModel;

  setUp(() {
    time = FakeTime();
    checkIns = FakeCheckInRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.paula);
    viewModel = time.run(
      () => CheckInViewModel(
        post: GatePost(event: aCheckInEvent(), gate: 'Portão B'),
        checkIns: checkIns,
        sessions: sessions,
        clock: ServerClock(),
      ),
    );
  });

  /// The QRs stay in front of the camera for a while, and are still there.
  Future<void> show(List<String> codes, {Duration during = glance}) async {
    for (var left = during; left > Duration.zero; left -= glance) {
      time.run(() => codes.forEach(viewModel.see));
      await time.pass(glance);
    }
  }

  List<String> asked() => [
    for (final (:code, eventId: _, gate: _) in checkIns.asked) code,
  ];

  test('starts with no answer, and nothing to wait for', () {
    expect(
      viewModel.state,
      CheckInState(
        post: GatePost(event: aCheckInEvent(), gate: 'Portão B'),
      ),
    );
  });

  test('asks what it is worth at this gate, and when it was read', () async {
    await time.pass(const Duration(minutes: 2));
    final readAt = time.run(() => ServerClock().now());

    await show(['QR-1']);

    expect(checkIns.asked, [
      (code: 'QR-1', eventId: 'event-1', gate: 'Portão B'),
    ]);
    expect(viewModel.state.last, (answer: good, at: readAt));
    expect(viewModel.state.isChecking, isFalse);
  });

  test('a QR that does not leave counts once', () async {
    await show(['QR-1'], during: const Duration(seconds: 20));

    expect(asked(), ['QR-1']);
  });

  test('and again three seconds after it left', () async {
    await show(['QR-1']);
    await time.pass(const Duration(milliseconds: 2500));
    await show(['QR-1']);
    expect(asked(), ['QR-1'], reason: 'the hand only shook');

    await time.pass(const Duration(milliseconds: 2750));
    await show(['QR-1']);
    expect(asked(), ['QR-1', 'QR-1']);
  });

  test('two that take turns in front of it count once each', () async {
    for (var i = 0; i < 20; i++) {
      await show(['QR-1']);
      await show(['QR-2']);
    }

    expect(asked(), ['QR-1', 'QR-2']);
  });

  test('one at a time: the next waits for the answer', () async {
    final answer = Completer<void>();
    checkIns.delay = answer.future;
    await show(['QR-1']);
    expect(viewModel.state.isChecking, isTrue);

    await show(['QR-2'], during: const Duration(seconds: 2));
    expect(asked(), ['QR-1']);

    answer.complete();
    await show([]);
    expect(viewModel.state.last?.answer, good);

    await show(['QR-2']);
    expect(asked(), ['QR-1', 'QR-2'], reason: 'it had not been read yet');
  });

  test('the answer of who came before goes away at once', () async {
    await show(['QR-1']);
    checkIns.delay = Completer<void>().future;

    await show(['QR-2']);

    expect(viewModel.state.isChecking, isTrue);
    expect(viewModel.state.last, isNull);
  });

  test('held up during a long wait, it is not read again', () async {
    final answer = Completer<void>();
    checkIns.delay = answer.future;
    await show(['QR-1']);
    await time.pass(const Duration(seconds: 7));
    answer.complete();
    await time.pass(glance);

    await show(['QR-1'], during: const Duration(seconds: 2));

    expect(asked(), ['QR-1']);
  });

  group('with no answer', () {
    setUp(() {
      checkIns.answers['QR-1'] = [
        const Ok(UnansweredCheckIn()),
        const Ok(ValidCheckIn(ticket: seatC8)),
      ];
    });

    test('it is enough to take it away for a second', () async {
      await show(['QR-1']);
      expect(viewModel.state.last?.answer, const UnansweredCheckIn());

      await time.pass(const Duration(seconds: 1));
      await show(['QR-1']);

      expect(viewModel.state.last?.answer, good);
    });

    test('and while it does not leave, nothing is asked', () async {
      await show(['QR-1'], during: const Duration(seconds: 10));

      expect(asked(), ['QR-1']);
    });

    test('the one that got an answer goes back to three seconds', () async {
      await show(['QR-1']);
      await time.pass(const Duration(seconds: 1));
      await show(['QR-1']);

      await time.pass(const Duration(seconds: 2));
      await show(['QR-1']);

      expect(asked(), ['QR-1', 'QR-1']);
    });
  });

  group('refused by the server', () {
    setUp(() => checkIns.answers['QR-1'] = [const Failed(forbidden)]);

    test('finds out that the account is not of the gate anymore', () async {
      sessions.renewed = (_) => FakeSessionRepository.ana;

      await show(['QR-1']);

      expect(sessions.session.value, FakeSessionRepository.ana);
      expect(viewModel.state.last, isNull);
      expect(viewModel.state.isChecking, isFalse);
    });

    test('and says why when the account still has the role', () async {
      await show(['QR-1']);

      expect(sessions.timesRenewed, 1);
      expect(
        viewModel.state.last?.answer,
        const UnansweredCheckIn(reason: 'Sua conta não pode fazer isso.'),
      );
    });
  });

  test('a login that is over says nothing of the ticket', () async {
    checkIns.answers['QR-1'] = [const Failed(SessionEndedFailure())];

    await show(['QR-1']);

    expect(viewModel.state.last, isNull);
    expect(viewModel.state.isChecking, isFalse);
    expect(sessions.timesRenewed, 0);
  });

  test('an answer may come when nobody is there anymore', () async {
    final answer = Completer<void>();
    checkIns.delay = answer.future;
    await show(['QR-1']);
    viewModel.dispose();

    answer.complete();
    await time.pass(glance);

    expect(viewModel.state.last, isNull);
  });
}
