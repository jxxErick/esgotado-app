import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/showcase.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/some_events.dart';

void main() {
  late FakeEventRepository events;
  late FakeSettingsRepository settings;
  late EventsViewModel viewModel;

  void start({String city = '', int pageSize = 12}) {
    events = FakeEventRepository(
      pageSize: pageSize,
      events: [
        someEvent(1, title: 'Noite do Rock'),
        someEvent(2, title: 'Rock de Garagem', city: 'Olinda'),
        someEvent(3, title: 'Riso Solto'),
      ],
    );
    settings = FakeSettingsRepository(city: city);
    viewModel = EventsViewModel(
      events: events,
      settings: settings,
      clock: ServerClock(),
    );
    addTearDown(viewModel.dispose);
  }

  setUp(start);

  List<String>? titles() =>
      viewModel.state.answer?.events.map((event) => event.title).toList();

  test('opens with everything', () async {
    expect(viewModel.state.isWaiting, isTrue);

    await viewModel.open.execute();

    expect(titles(), ['Noite do Rock', 'Rock de Garagem', 'Riso Solto']);
    expect(viewModel.state.isWaiting, isFalse);
  });

  test('opens in the city of the last time', () async {
    start(city: 'Olinda');

    await viewModel.open.execute();

    expect(events.asked.single.filter, const EventFilter(city: 'Olinda'));
    expect(titles(), ['Rock de Garagem']);
  });

  test('what is chosen while it still opens is not lost', () async {
    start(city: 'Olinda');

    final opening = viewModel.open.execute();
    viewModel.chooseCategory(.comedy);
    await opening;

    expect(
      viewModel.state.filter,
      const EventFilter(category: .comedy, city: 'Olinda'),
    );
  });

  group('searching', () {
    void afterOpening(void Function(FakeAsync time) body) => fakeAsync((time) {
      unawaited(viewModel.open.execute());
      time.flushMicrotasks();
      events.asked.clear();
      body(time);
    });

    test(
      'waits for the last letter',
      () => afterOpening((time) {
        for (final text in ['r', 'ro', 'roc', 'rock']) {
          viewModel.search(text);
          time.elapse(const Duration(milliseconds: 200));
        }
        expect(events.asked, isEmpty);

        time.elapse(const Duration(milliseconds: 100));

        expect(events.asked.single.filter.text, 'rock');
        expect(titles(), ['Noite do Rock', 'Rock de Garagem']);
      }),
    );

    test(
      'what is written is known at once, and until it is cleared',
      () => afterOpening((time) {
        viewModel.search('rock');
        expect(viewModel.state.typed, 'rock');
        expect(viewModel.state.filter.text, isEmpty);

        time.elapse(const Duration(seconds: 1));
        expect(viewModel.state.typed, 'rock');

        viewModel
          ..search('rock de')
          ..clearFilters();
        time.elapse(const Duration(seconds: 1));
        expect(viewModel.state.typed, isEmpty);
        expect(viewModel.state.filter.text, isEmpty);
      }),
    );

    test(
      'a letter that comes and goes asks for nothing',
      () => afterOpening((time) {
        viewModel
          ..search('r')
          ..search('');
        time.elapse(const Duration(seconds: 1));

        expect(events.asked, isEmpty);
      }),
    );

    test(
      'a late answer does not take the place of the last one',
      () => afterOpening((time) {
        final slow = Completer<void>();
        events.delay = slow.future;
        viewModel.search('riso');
        time.elapse(const Duration(seconds: 1));
        events.delay = null;
        viewModel.search('garagem');
        time.elapse(const Duration(seconds: 1));
        slow.complete();
        time.flushMicrotasks();

        expect(titles(), ['Rock de Garagem']);
      }),
    );

    test(
      'nor does a late failure',
      () => afterOpening((time) {
        final slow = Completer<void>();
        events
          ..delay = slow.future
          ..failure = const OfflineFailure();
        viewModel.search('riso');
        time.elapse(const Duration(seconds: 1));
        events
          ..delay = null
          ..failure = null;
        viewModel.search('garagem');
        time.elapse(const Duration(seconds: 1));
        slow.complete();
        time.flushMicrotasks();

        expect(titles(), ['Rock de Garagem']);
        expect(viewModel.state.failure, isNull);
      }),
    );

    test(
      'closing the screen in the middle of a word is fine',
      () => fakeAsync((time) {
        final closed =
            EventsViewModel(
                events: events,
                settings: settings,
                clock: ServerClock(),
              )
              ..search('rock')
              ..dispose();
        time.elapse(const Duration(seconds: 1));

        expect(events.asked, isEmpty);
        expect(closed.state.filter.text, isEmpty);
      }),
    );
  });

  test('while another list comes, the old one is not the answer', () async {
    await viewModel.open.execute();
    final slow = Completer<void>();
    events.delay = slow.future;

    viewModel.chooseCategory(.comedy);

    expect(viewModel.state.isWaiting, isTrue);
    expect(viewModel.state.answer, isNull);
    expect(viewModel.state.showcase, isNotNull);

    slow.complete();
    await pumpEventQueue();

    expect(events.asked.last.filter.category, isNotNull);
    expect(viewModel.state.isWaiting, isFalse);
  });

  test('the same category again asks for nothing', () async {
    await viewModel.open.execute();
    viewModel.chooseCategory(.comedy);
    await pumpEventQueue();

    viewModel.chooseCategory(.comedy);
    await pumpEventQueue();

    expect(events.asked, hasLength(2));
  });

  test('remembers the city for the next time', () async {
    await viewModel.open.execute();

    viewModel.chooseCity('Olinda');
    await pumpEventQueue();

    expect(titles(), ['Rock de Garagem']);
    expect(await settings.city(), 'Olinda');
  });

  test('clearing the filters clears them all, the city too', () async {
    start(city: 'Olinda');
    await viewModel.open.execute();
    viewModel.chooseCategory(.comedy);
    await pumpEventQueue();

    viewModel.clearFilters();
    await pumpEventQueue();

    expect(viewModel.state.filter.isEmpty, isTrue);
    expect(titles(), hasLength(3));
    expect(await settings.city(), isEmpty);
  });

  group('the cities', () {
    test('are the ones that the server tells', () async {
      await viewModel.loadCities.execute();

      expect(viewModel.citiesLike(''), ['Olinda', 'Recife']);
    });

    test('are found with no accent, by a piece of the name', () async {
      events.events.add(someEvent(4, city: 'Jaboatão'));
      await viewModel.loadCities.execute();

      expect(viewModel.citiesLike(' BOATAO '), ['Jaboatão']);
      expect(viewModel.citiesLike('Caruaru'), isEmpty);
    });

    test('while nobody tells them, are the ones on the list', () async {
      expect(viewModel.citiesLike(''), isEmpty);

      events.events.add(someEvent(4, city: 'Águas Belas'));
      await viewModel.open.execute();
      events.failure = const OfflineFailure();
      await viewModel.loadCities.execute();

      expect(viewModel.citiesLike(''), ['Águas Belas', 'Olinda', 'Recife']);
    });
  });

  group('the next page', () {
    setUp(() => start(pageSize: 2));

    test('comes when the end is on the screen', () async {
      await viewModel.open.execute();
      expect(titles(), hasLength(2));

      viewModel.reachEnd();
      await pumpEventQueue();

      expect(titles(), hasLength(3));
      expect(viewModel.state.answer?.hasMore, isFalse);
    });

    test('is asked for only once', () async {
      await viewModel.open.execute();

      viewModel
        ..reachEnd()
        ..reachEnd();
      await pumpEventQueue();
      viewModel.reachEnd();
      await pumpEventQueue();

      expect(events.asked.map((it) => it.page), [0, 1]);
    });

    test('after a failure, only comes when asked for', () async {
      await viewModel.open.execute();
      events.failure = const OfflineFailure();
      viewModel.reachEnd();
      await pumpEventQueue();
      expect(viewModel.state.moreFailure, isA<OfflineFailure>());
      expect(viewModel.state.failure, isNull);
      expect(titles(), hasLength(2));

      events.failure = null;
      viewModel.reachEnd();
      await pumpEventQueue();
      expect(titles(), hasLength(2));

      await viewModel.loadMore.execute();
      expect(titles(), hasLength(3));
      expect(viewModel.state.moreFailure, isNull);
    });

    test('of a list that is gone is thrown away', () async {
      await viewModel.open.execute();
      final slow = Completer<void>();
      events.delay = slow.future;
      viewModel.reachEnd();
      events.delay = null;
      viewModel.chooseCity('Olinda');
      await pumpEventQueue();
      slow.complete();
      await pumpEventQueue();

      expect(titles(), ['Rock de Garagem']);
    });
  });

  group('when the server does not answer', () {
    test('the list on the screen stays, and is told to be old', () async {
      await viewModel.open.execute();
      events.failure = const OfflineFailure();

      await viewModel.refresh.execute();

      expect(titles(), hasLength(3));
      expect(viewModel.state.failure, isA<OfflineFailure>());
    });

    test('there is the one that the phone kept', () async {
      events
        ..failure = const OfflineFailure()
        ..kept = Showcase(
          filter: const EventFilter(),
          events: [someEvent(9, title: 'De Ontem')],
          listedAt: DateTime.utc(2027),
        );

      await viewModel.open.execute();

      expect(titles(), ['De Ontem']);
      expect(viewModel.state.failure, isA<OfflineFailure>());
    });

    test('or none at all', () async {
      events.failure = const OfflineFailure();

      await viewModel.open.execute();

      expect(viewModel.state.answer, isNull);
      expect(viewModel.state.isWaiting, isFalse);
    });

    test('trying again brings the new list', () async {
      events.failure = const OfflineFailure();
      await viewModel.open.execute();
      events.failure = null;

      final trying = viewModel.refresh.execute();
      expect(viewModel.state.failure, isA<OfflineFailure>());
      await trying;

      expect(titles(), hasLength(3));
      expect(viewModel.state.failure, isNull);
    });

    test('the failure of one filter is not the one of the next', () async {
      events.failure = const OfflineFailure();
      await viewModel.open.execute();
      events.delay = Completer<void>().future;

      viewModel.chooseCategory(.comedy);

      expect(viewModel.state.failure, isNull);
      expect(viewModel.state.isWaiting, isTrue);
    });
  });
}
