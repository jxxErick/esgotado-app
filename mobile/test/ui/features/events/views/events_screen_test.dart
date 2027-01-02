import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event.dart';
import 'package:soldout/domain/models/event_category.dart';
import 'package:soldout/domain/models/event_filter.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/showcase.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_spinner.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/search_field.dart';
import 'package:soldout/ui/features/events/view_models/events_view_model.dart';
import 'package:soldout/ui/features/events/views/event_ticket.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/some_events.dart';
import '../../../for_everyone.dart';

const _busy = ServerFailure(
  status: 503,
  type: 'urn:soldout:problem:busy',
  title: 'Muita gente ao mesmo tempo',
  detail: 'Tente de novo em alguns segundos.',
);

void main() {
  late FakeEventRepository events;
  late FakeSettingsRepository settings;
  late List<String> opened;
  late int askedForTickets;

  final some = [
    someEvent(1, title: 'Noite do Rock', hasWaitingRoom: true),
    someEvent(2, title: 'Rock de Garagem', city: 'Olinda'),
    someEvent(3, title: 'Encontro Nacional de Contadores de Histórias'),
  ];

  setUp(() {
    settings = FakeSettingsRepository();
    opened = [];
    askedForTickets = 0;
  });

  /// The list as the app opens it, on January 10th, 2027.
  EventsViewModel listOf(FakeEventRepository repository) {
    events = repository;
    final viewModel = EventsViewModel(
      events: repository,
      settings: settings,
      clock: ServerClock()
        ..learn(DateTime(2027, 1, 10, 20, 9), trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.open.execute());
    return viewModel;
  }

  Widget screenWith(EventsViewModel viewModel, {String? openId}) =>
      EventsScreen(
        viewModel: viewModel,
        onOpenEvent: opened.add,
        onSeeTickets: () => askedForTickets++,
        openId: openId,
      );

  Widget screenOf(FakeEventRepository repository) =>
      screenWith(listOf(repository));

  FakeEventRepository catalog([List<Event>? list]) =>
      FakeEventRepository(events: list ?? some);
  FakeEventRepository offline({bool hasKept = true}) => FakeEventRepository()
    ..failure = const OfflineFailure()
    ..kept = hasKept
        ? Showcase(
            filter: const EventFilter(),
            events: some,
            listedAt: DateTime(2027, 1, 10, 18, 2),
          )
        : null;
  Future<void> never() => Completer<void>().future;

  group('for everyone:', () {
    testForEveryone('the list', () => screenOf(catalog()));
    testForEveryone(
      'the wait',
      isMoving: true,
      () => screenOf(catalog()..delay = never()),
    );
    testForEveryone('nothing on sale', () => screenOf(catalog([])));
    testForEveryone('nothing found', () {
      settings = FakeSettingsRepository(city: 'Caruaru');
      return screenOf(catalog());
    });
    testForEveryone('no internet', () => screenOf(offline()));
    testForEveryone(
      'no internet, and nothing kept',
      () => screenOf(offline(hasKept: false)),
    );
    testForEveryone(
      'a problem of the server',
      () => screenOf(catalog()..failure = _busy),
    );
  });

  Future<void> open(WidgetTester tester, FakeEventRepository repository) =>
      pumpScreen(tester, screenOf(repository));

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pumpAndSettle();
  }

  Finder ticketOf(String title) => find.bySemanticsLabel(RegExp('^$title,'));

  Future<void> goDown(WidgetTester tester, double distance) async {
    await tester.drag(find.byType(CustomScrollView), Offset(0, -distance));
    await tester.pumpAndSettle();
  }

  testWidgets('opens the event that was touched', (tester) async {
    await open(tester, catalog());

    await tester.tap(ticketOf('Noite do Rock'));

    expect(opened, ['event-1']);
  });

  testWidgets('says that nothing is on sale', (tester) async {
    await open(tester, catalog([]));

    expect(
      find.text('Nenhum evento à venda por enquanto. Volte daqui a pouco!'),
      findsOneWidget,
    );
    expect(find.text('Limpar filtros'), findsNothing);
  });

  group('searching', () {
    testWidgets('shows only what was found', (tester) async {
      await open(tester, catalog());

      await tester.enterText(find.byType(TextField), 'garagem');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.byType(EventTicket), findsOneWidget);
      expect(ticketOf('Rock de Garagem'), findsOneWidget);
    });

    testWidgets('a touch wipes what was written', (tester) async {
      await open(tester, catalog());
      expect(find.byTooltip('Limpar'), findsNothing);
      await tester.enterText(find.byType(TextField), 'garagem');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Limpar'));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.text('garagem'), findsNothing);
      expect(events.asked.last.filter, const EventFilter());
    });

    testWidgets('with nothing found, the filters can be cleared', (
      tester,
    ) async {
      settings = FakeSettingsRepository(city: 'Recife');
      await open(tester, catalog());
      await tester.enterText(find.byType(TextField), 'xaxado');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Nenhum evento encontrado.'), findsOneWidget);

      await touch(tester, 'Limpar filtros');

      expect(find.text('xaxado'), findsNothing);
      expect(find.byType(EventTicket), findsWidgets);
      expect(events.asked.last.filter, const EventFilter());
    });

    testWidgets('a category narrows the list, and is marked', (tester) async {
      await open(tester, catalog());

      await touch(tester, 'Show');

      expect(events.asked.last.filter, const EventFilter(category: .show));
      expect(
        tester.getSemantics(find.text('Show')),
        isSemantics(hasSelectedState: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('Tudo')),
        isSemantics(hasSelectedState: true, isSelected: false),
      );

      await touch(tester, 'Tudo');

      expect(events.asked.last.filter, const EventFilter());
    });

    testWidgets('every category has a name', (tester) async {
      await open(tester, catalog());

      for (final name in ['Show', 'Festival', 'Teatro', 'Comédia', 'Esporte']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Outros'), findsOneWidget);
      expect(EventCategory.values, hasLength(6));
    });
  });

  group('the city', () {
    testWidgets('is chosen among the ones that have events', (tester) async {
      await open(tester, catalog());

      await touch(tester, 'Cidade');
      await touch(tester, 'Olinda');

      expect(events.asked.last.filter, const EventFilter(city: 'Olinda'));
      expect(find.byType(EventTicket), findsOneWidget);
      expect(await settings.city(), 'Olinda');
      expect(
        tester.getSemantics(find.text('Olinda')),
        isSemantics(label: 'Cidade\nOlinda', isButton: true),
      );
    });

    testWidgets('is marked, and can be let go', (tester) async {
      settings = FakeSettingsRepository(city: 'Olinda');
      await open(tester, catalog());

      await touch(tester, 'Olinda');
      expect(
        tester.getSemantics(find.text('Olinda').last),
        isSemantics(isSelected: true),
      );
      await touch(tester, 'Qualquer cidade');

      expect(events.asked.last.filter, const EventFilter());
      expect(await settings.city(), isEmpty);
    });

    testWidgets('is found with no accent, by a piece of the name', (
      tester,
    ) async {
      await open(tester, catalog([...some, someEvent(4, city: 'Jaboatão')]));
      await touch(tester, 'Cidade');

      await tester.enterText(find.byType(TextField).last, 'boatao');
      await tester.pumpAndSettle();
      expect(find.text('Olinda'), findsNothing);
      await touch(tester, 'Jaboatão');

      expect(events.asked.last.filter, const EventFilter(city: 'Jaboatão'));
    });

    testWidgets('the key of the keyboard takes the only one left', (
      tester,
    ) async {
      await open(tester, catalog());
      await touch(tester, 'Cidade');

      await tester.enterText(find.byType(TextField).last, 'oli');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(events.asked.last.filter, const EventFilter(city: 'Olinda'));
    });

    testWidgets('and with nothing written, takes them all', (tester) async {
      settings = FakeSettingsRepository(city: 'Olinda');
      await open(tester, catalog([someEvent(1, city: 'Olinda')]));
      await touch(tester, 'Olinda');

      await tester.showKeyboard(find.byType(TextField).last);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(events.asked.last.filter, const EventFilter());
    });

    testWidgets('may be one that the app does not know', (tester) async {
      await open(tester, catalog());
      await touch(tester, 'Cidade');

      await tester.enterText(find.byType(TextField).last, 'Caruaru');
      await tester.pumpAndSettle();
      await touch(tester, 'Procurar em “Caruaru”');

      expect(events.asked.last.filter, const EventFilter(city: 'Caruaru'));
      expect(find.text('Nenhum evento encontrado.'), findsOneWidget);
    });

    testWidgets('can be left as it was', (tester) async {
      await open(tester, catalog());
      await touch(tester, 'Cidade');
      final before = events.asked.length;

      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();

      expect(find.text('Qualquer cidade'), findsNothing);
      expect(events.asked, hasLength(before));
    });

    testWidgets('while the answer does not come, the ones on the list do', (
      tester,
    ) async {
      await open(tester, catalog());
      events.delay = never();

      await touch(tester, 'Cidade');

      expect(find.text('Recife'), findsOneWidget);
      expect(find.text('Olinda'), findsOneWidget);
    });
  });

  group('waiting', () {
    testWidgets('says nothing of a quick answer', (tester) async {
      final answer = Completer<void>();
      await open(tester, catalog());
      events.delay = answer.future;

      await tester.tap(find.text('Show'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(EventTicket), findsWidgets);
      expect(find.byType(BlankTickets), findsNothing);
      answer.complete();
    });

    testWidgets('after a while there are blank tickets, and then a word', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        screenOf(catalog()..delay = never()),
        isMoving: true,
      );

      expect(find.byType(BlankTickets), findsOneWidget);
      expect(find.byType(LongWaitNote), findsNothing);

      await tester.pump(const Duration(seconds: 4));

      expect(find.byType(LongWaitNote), findsOneWidget);
      expect(find.byType(BlankTickets), findsOneWidget);
    });
  });

  group('the list', () {
    final long = [for (var i = 0; i < 30; i++) someEvent(i)];

    testWidgets('grows when its end comes close', (tester) async {
      await open(tester, catalog(long));
      expect(events.asked.map((it) => it.page), [0]);

      await goDown(tester, 2000);

      expect(events.asked.map((it) => it.page), containsAllInOrder([0, 1]));
    });

    testWidgets('grows by itself when it does not fill the screen', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        screenOf(catalog(long)),
        size: const Size(360, 2400),
      );

      expect(events.asked.map((it) => it.page), [0, 1]);
    });

    testWidgets('tells when it could not grow, and tries when asked', (
      tester,
    ) async {
      await open(tester, catalog(long));
      events.failure = const OfflineFailure();
      await goDown(tester, 2500);
      await goDown(tester, 2500);
      expect(find.text('Não deu para carregar mais eventos.'), findsOneWidget);
      final asked = events.asked.length;

      events.failure = null;
      await touch(tester, 'Tentar de novo');

      expect(events.asked.length, greaterThan(asked));
      expect(find.text('Não deu para carregar mais eventos.'), findsNothing);
    });

    testWidgets('shows that it is growing only when it takes long', (
      tester,
    ) async {
      final answer = Completer<void>();
      await open(tester, catalog(long));
      events.delay = answer.future;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2500));
      await tester.pump();
      expect(find.byType(AdaptiveSpinner), findsNothing);

      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(AdaptiveSpinner), findsOneWidget);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AdaptiveSpinner), findsNothing);
    });

    testWidgets('is asked for again when pulled', (tester) async {
      await open(tester, catalog());
      expect(events.asked, hasLength(1));

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(events.asked, hasLength(2));
    });

    testWidgets('goes back to its start with another filter', (tester) async {
      await open(tester, catalog(long));
      await goDown(tester, 1500);
      await goDown(tester, -200);

      await touch(tester, 'Show');

      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.pixels, 0);
    });

    testWidgets('and with another search', (tester) async {
      await open(tester, catalog(long));
      await goDown(tester, 1500);
      await goDown(tester, -200);

      await tester.enterText(find.byType(TextField), 'noite 1');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.pixels, 0);
    });

    testWidgets('takes the filters away, and brings them back', (tester) async {
      await open(tester, catalog(long));
      expect(find.byType(SearchField).hitTestable(), findsOneWidget);

      await goDown(tester, 600);
      expect(find.byType(SearchField).hitTestable(), findsNothing);

      await goDown(tester, -100);
      expect(find.byType(SearchField).hitTestable(), findsOneWidget);
    });
  });

  group('on a wide screen', () {
    final long = [for (var i = 0; i < 5; i++) someEvent(i)];

    Future<void> openAt(WidgetTester tester, Size size, {double scale = 1}) =>
        pumpScreen(tester, screenOf(catalog(long)), size: size, scale: scale);

    /// How many tickets there are in each line.
    List<int> lines(WidgetTester tester) {
      final tops = <double, int>{};
      for (final ticket in find.byType(EventTicket).evaluate()) {
        final top = tester.getTopLeft(find.byWidget(ticket.widget)).dy;
        tops[top] = (tops[top] ?? 0) + 1;
      }
      return tops.values.toList();
    }

    testWidgets('the list has as many columns as fit', (tester) async {
      await openAt(tester, const Size(1200, 1600));
      expect(lines(tester), [3, 2]);

      await openAt(tester, const Size(720, 1600));
      expect(lines(tester), [2, 2, 1]);

      await openAt(tester, const Size(720, 3200), scale: 2);
      expect(lines(tester), [1, 1, 1, 1, 1]);
    });

    testWidgets('the search goes beside the title', (tester) async {
      await openAt(tester, const Size(720, 1600));

      final search = tester.getRect(find.byType(SearchField));
      final title = tester.getRect(find.text('ESGOTADO'));
      final city = tester.getRect(find.text('Cidade'));
      expect(search.left, greaterThan(title.right));
      expect(search.right, lessThan(city.left));
      expect(search.top, lessThan(title.bottom));
    });

    testWidgets('turning the phone does not stop who is writing', (
      tester,
    ) async {
      await openAt(tester, const Size(412, 915));
      await tester.enterText(find.byType(TextField), 'rock');
      expect(tester.testTextInput.hasAnyClients, isTrue);

      tester.view.physicalSize = const Size(915, 412);
      await tester.pumpAndSettle();

      expect(find.text('rock'), findsOneWidget);
      expect(tester.testTextInput.hasAnyClients, isTrue);
    });

    testWidgets('what there is to read does not go from side to side', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        screenOf(catalog([])),
        size: const Size(1200, 800),
      );

      final words = find.textContaining('Nenhum evento à venda');
      expect(tester.getSize(words).width, lessThanOrEqualTo(640));
    });
  });

  group('beside an open event', () {
    final many = [for (var i = 0; i < 20; i++) someEvent(i)];

    /// What the screen reader hears of the tickets in sight that are open.
    Iterable<String> marked() => find.semantics
        .byPredicate((node) => node.flagsCollection.isSelected == .isTrue)
        .evaluate()
        .map((node) => node.label)
        .where((label) => label.startsWith('Noite'));

    double howFar(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;

    testWidgets('its ticket is marked, and no other', (tester) async {
      final semantics = tester.ensureSemantics();
      final list = listOf(catalog(many));
      await pumpScreen(tester, screenWith(list, openId: 'event-1'));
      expect(marked().single, startsWith('Noite 1,'));

      await tester.tap(ticketOf('Noite 2'));
      expect(opened, ['event-2']);
      await pumpScreen(tester, screenWith(list, openId: 'event-2'));
      expect(marked().single, startsWith('Noite 2,'));
      expect(howFar(tester), 0);

      await pumpScreen(tester, screenWith(list));
      expect(marked(), isEmpty);
      semantics.dispose();
    });

    testWidgets('its ticket is in sight, however far it is', (tester) async {
      await pumpScreen(
        tester,
        screenWith(listOf(catalog(many)), openId: 'event-11'),
      );

      final ticket = tester.getRect(ticketOf('Noite 11'));
      expect(ticket.top, greaterThan(0));
      expect(ticket.bottom, lessThan(640));
    });

    testWidgets('from there on, only the person moves the list', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        screenWith(listOf(catalog(many)), openId: 'event-11'),
      );
      expect(howFar(tester), greaterThan(0));
      await goDown(tester, -5000);

      await tester.enterText(find.byType(TextField), 'n');
      await tester.pump();

      expect(howFar(tester), 0);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
    });

    testWidgets('the list may come after it', (tester) async {
      final answer = Completer<void>();
      await pumpScreen(
        tester,
        screenWith(
          listOf(catalog(many)..delay = answer.future),
          openId: 'event-11',
        ),
        isMoving: true,
      );

      answer.complete();
      await tester.pumpAndSettle();

      expect(ticketOf('Noite 11').hitTestable(), findsOneWidget);
    });

    testWidgets('that is not in the list, the list stays at its start', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        screenWith(listOf(catalog(many)), openId: 'event-99'),
      );

      expect(howFar(tester), 0);
      expect(ticketOf('Noite 0'), findsOneWidget);
    });

    testWidgets('what is asked for there is asked for on the tab too', (
      tester,
    ) async {
      final list = listOf(
        catalog([...some, for (var i = 0; i < 20; i++) someEvent(i + 10)]),
      );
      await pumpScreen(
        tester,
        Row(
          children: [
            for (final openId in [null, 'event-1'])
              Expanded(
                child: PrimaryScrollController(
                  controller: ScrollController(),
                  child: screenWith(list, openId: openId),
                ),
              ),
          ],
        ),
        size: const Size(800, 640),
      );
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(howFar(tester), greaterThan(0));

      await tester.enterText(find.byType(TextField).last, 'rock');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(howFar(tester), 0);
      expect(find.text('rock'), findsNWidgets(2));
      expect(ticketOf('Rock de Garagem'), findsNWidgets(2));
      expect(find.byType(EventTicket), findsNWidgets(4));
    });
  });

  group('with no internet', () {
    testWidgets('shows the last list, and its hour', (tester) async {
      await open(tester, offline());

      expect(find.text('Sem internet'), findsOneWidget);
      expect(find.text('Última lista, de hoje às 18:02'), findsOneWidget);
      expect(ticketOf('Noite do Rock'), findsOneWidget);
      expect(find.byType(SearchField), findsNothing);
    });

    testWidgets('leads to the tickets, that still open', (tester) async {
      await open(tester, offline());

      await touch(tester, 'Ver ingressos');

      expect(askedForTickets, 1);
    });

    testWidgets('tries again, and says so', (tester) async {
      await open(tester, offline());
      final answer = Completer<void>();
      events
        ..failure = null
        ..delay = answer.future;

      await tester.tap(find.text('Tentar de novo'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Tentando…'), findsOneWidget);
      expect(find.text('Sem internet'), findsOneWidget);

      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Sem internet'), findsNothing);
      expect(find.byType(SearchField), findsOneWidget);
    });

    testWidgets('who was searching can still change the search', (
      tester,
    ) async {
      await open(tester, catalog());
      events.failure = const OfflineFailure();

      await tester.enterText(find.byType(TextField), 'garagem');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));

      expect(find.text('Sem internet'), findsOneWidget);
      expect(find.byType(SearchField), findsOneWidget);
      expect(find.byType(EventTicket), findsNothing);
    });
  });

  testWidgets('a problem of the server is told in its own words', (
    tester,
  ) async {
    await open(tester, catalog()..failure = _busy);

    expect(find.text(_busy.title), findsOneWidget);
    expect(find.text(_busy.detail), findsOneWidget);
    expect(find.text('Ver ingressos'), findsNothing);

    events.failure = null;
    await touch(tester, 'Tentar de novo');

    expect(find.byType(ActionButton), findsNothing);
    expect(find.byType(EventTicket), findsWidgets);
  });
}
