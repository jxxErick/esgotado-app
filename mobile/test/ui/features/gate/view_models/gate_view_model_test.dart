import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/check_in_event.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/gate_post.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/features/gate/view_models/gate_state.dart';
import 'package:soldout/ui/features/gate/view_models/gate_view_model.dart';

import '../../../../fakes/fake_check_in_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/some_check_ins.dart';

void main() {
  const forbidden = ServerFailure(
    status: 403,
    type: 'urn:soldout:problem:forbidden',
    title: 'Sem permissão',
    detail: 'Sua conta não pode fazer isso.',
  );

  late FakeCheckInRepository checkIns;
  late FakeSessionRepository sessions;
  late FakeSettingsRepository settings;

  setUp(() {
    checkIns = FakeCheckInRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.paula);
    settings = FakeSettingsRepository();
  });

  /// The tab, in sight for the first time.
  Future<GateViewModel> open() async {
    final viewModel = GateViewModel(
      checkIns: checkIns,
      sessions: sessions,
      settings: settings,
      clock: ServerClock(),
    );
    addTearDown(viewModel.dispose);
    viewModel.resume();
    await pumpEventQueue();
    return viewModel;
  }

  List<CheckInEvent> shows(int count) => [
    for (var i = 1; i <= count; i++) aCheckInEvent(id: 'event-$i'),
  ];

  test('starts with nothing chosen, and nowhere to read', () async {
    final viewModel = await open();

    final GateState(:events, :event, :isEventGone, :post) = viewModel.state;
    expect(events, [aCheckInEvent()]);
    expect(event, isNull);
    expect(isEventGone, isFalse);
    expect(post, isNull);
  });

  test('needs an event and a name, that is more than spaces', () async {
    final viewModel = await open()
      ..choose('event-1');
    expect(viewModel.state.post, isNull);

    viewModel.rename('  ');
    expect(viewModel.state.post, isNull);

    viewModel.rename(' Portão B ');
    expect(
      viewModel.state.post,
      GatePost(event: aCheckInEvent(), gate: 'Portão B'),
    );
  });

  test('the next time, it is all filled in', () async {
    final first = await open()
      ..choose('event-1')
      ..rename('Portão B ');
    await first.remember(first.state.post!);

    final second = await open();

    expect(
      second.state.post,
      GatePost(event: aCheckInEvent(), gate: 'Portão B'),
    );
  });

  test('an event that is over has to give its place to another', () async {
    settings.lastPost = (eventId: 'event-0', gate: 'Portão B');

    final viewModel = await open();
    expect(viewModel.state.isEventGone, isTrue);
    expect(viewModel.state.post, isNull);

    viewModel.choose('event-1');
    expect(viewModel.state.isEventGone, isFalse);
    expect(viewModel.state.post?.gate, 'Portão B');
  });

  test('asks again when the tab is back, and keeps what was typed', () async {
    settings.lastPost = (eventId: 'event-1', gate: 'Portão A');
    final viewModel = await open()
      ..rename('Portão B');
    checkIns.list = Ok(shows(2));

    viewModel.resume();
    await pumpEventQueue();

    expect(viewModel.state.events, hasLength(2));
    expect(viewModel.state.gate, 'Portão B');
  });

  test('asks once, no matter how many times the tab comes back', () async {
    final answer = Completer<void>();
    checkIns.delay = answer.future;
    final viewModel = await open()
      ..resume()
      ..resume();

    answer.complete();
    await pumpEventQueue();

    expect(viewModel.state.events, isNotNull);
    expect(checkIns.timesListed, 1);
  });

  test('with no internet, keeps the last list and says so', () async {
    final viewModel = await open();
    checkIns.list = const Failed(OfflineFailure());

    await viewModel.refresh.execute();
    expect(viewModel.state.events, hasLength(1));
    expect(viewModel.state.failure, const OfflineFailure());

    checkIns.list = null;
    await viewModel.refresh.execute();
    expect(viewModel.state.failure, isNull);
  });

  group('the list', () {
    for (final (count, chosen, inSight) in const [
      (0, '', <String>[]),
      (3, '', ['event-1', 'event-2', 'event-3']),
      // A button to see one more would be one touch for nothing.
      (4, '', ['event-1', 'event-2', 'event-3', 'event-4']),
      (5, '', ['event-1', 'event-2', 'event-3']),
      (5, 'event-2', ['event-1', 'event-2', 'event-3']),
      (50, 'event-50', ['event-1', 'event-2', 'event-3', 'event-50']),
    ]) {
      test('of $count, with "$chosen" chosen, shows ${inSight.length}', () {
        final state = GateState(
          now: DateTime.utc(2027),
          events: shows(count),
          eventId: chosen,
        );

        expect(state.inSight.map((event) => event.id), inSight);
        expect(state.hidden, count - inSight.length);
        expect(state.copyWith(showsAll: true).inSight, hasLength(count));
      });
    }
  });

  group('an account that the gate refuses', () {
    setUp(() => checkIns.list = const Failed(forbidden));

    test('is asked about, and leaves without a word of it', () async {
      sessions.renewed = (who) => who?.copyWith(worksAtGate: false);

      final viewModel = await open();

      expect(sessions.timesRenewed, 1);
      expect(sessions.session.value?.worksAtGate, isFalse);
      expect(viewModel.state.failure, isNull);
    });

    test('with the role, hears what the server said', () async {
      final viewModel = await open();

      expect(viewModel.state.failure, forbidden);
    });
  });
}
