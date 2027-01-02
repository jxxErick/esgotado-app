import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/poster_date.dart';
import 'package:soldout/ui/core/widgets/poster_title.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';
import 'package:soldout/ui/features/events/view_models/event_view_model.dart';
import 'package:soldout/ui/features/events/views/event_screen.dart';
import 'package:soldout/ui/features/events/views/sector_list.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';
import '../../../for_everyone.dart';
import '../../../listening_reader.dart';

const _notFound = ServerFailure(
  status: 404,
  type: 'urn:soldout:problem:not-found',
  title: 'Não encontrado',
  detail: 'Evento não encontrado.',
);

void main() {
  late FakeEventRepository events;
  late FakeSeatRepository seats;
  late FakeSessionRepository sessions;
  late FakePendingRepository pending;
  late List<Object?> asked;
  late bool hasMap;

  setUp(() {
    events = FakeEventRepository();
    seats = FakeSeatRepository();
    sessions = FakeSessionRepository();
    pending = FakePendingRepository();
    asked = [];
    hasMap = true;
  });

  final startsAt = DateTime(2027, 1, 16, 21);
  Future<void> never() => Completer<void>().future;

  /// The screen as the router opens it, some days before the event.
  Widget screenOf({
    EventDetails? event,
    DateTime? now,
    SeatMap? map,
    void Function(EventViewModel viewModel)? after,
    bool isBesideList = false,
  }) {
    events.event = event ?? someDetails(startsAt: startsAt);
    final viewModel = EventViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      sessions: sessions,
      pending: pending,
      followLine: lineFollower(pending: pending),
      clock: ServerClock()
        ..learn(now ?? DateTime(2027, 1, 10, 20), trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute());
    if (map != null) seats.say(LiveSeats(isLive: true, map: map));
    after?.call(viewModel);
    return EventScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onShare: (event, from) => asked.add((event.title, from)),
      onSeeOnMap: (event) async {
        asked.add('map of ${event.venueName}');
        return hasMap;
      },
      onChooseSeats: (sector) => asked.add('seats of $sector'),
      onJoinLine: () => asked.add('line'),
      onContinue: (item) => asked.add('on with ${item.id}'),
      isBesideList: isBesideList,
    );
  }

  /// Something left halfway here, that ends some minutes after the page opens.
  PendingItem halfway(PendingKind kind, {int seatCount = 2}) => somePending(
    kind: kind,
    seatCount: seatCount,
    expiresAt: DateTime(2027, 1, 10, 20, 9),
  );

  /// Of a line that ends some minutes after the page opens too.
  final place = somePendingPlace(
    somePlace(turnAt: DateTime(2027, 1, 10, 20, 9)),
  );
  final pass = somePendingPass(
    somePass(expiresAt: DateTime(2027, 1, 10, 20, 9)),
  );

  group('for everyone:', () {
    testForEveryone('with seats left', () => screenOf(map: someSeats()));
    testForEveryone(
      'with a line, and a lot to say',
      () => screenOf(
        map: someSeats(box: 1, stalls: 0),
        event: someDetails(
          startsAt: startsAt,
          title: 'Encontro Nacional de Contadores de Histórias do Sertão',
          description: 'Três palcos. ' * 30,
          hasWaitingRoom: true,
        ),
      ),
    );
    testForEveryone('at the login, on the way to the line', isMoving: true, () {
      sessions.delay = never();
      return screenOf(
        map: someSeats(),
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
        after: (viewModel) => unawaited(viewModel.joinLine.execute()),
      );
    });
    testForEveryone(
      'with no seat left',
      () => screenOf(map: someSeats(box: 0, stalls: 0)),
    );
    testForEveryone(
      'after it began',
      () => screenOf(now: startsAt, map: someSeats()),
    );
    testForEveryone('with something left halfway', () {
      pending.items = [halfway(.hold)];
      return screenOf(map: someSeats());
    });
    for (final item in [place, pass]) {
      testForEveryone('in a line, with a ${item.kind.name}', () {
        pending.items = [item];
        return screenOf(
          map: someSeats(),
          event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
        );
      });
    }
    testForEveryone('before the seats', isMoving: true, screenOf);
    testForEveryone('the wait', isMoving: true, () {
      events.delay = never();
      return screenOf();
    });
    testForEveryone('no internet', () {
      events.failure = const OfflineFailure();
      return screenOf();
    });
    testForEveryone('an event that does not exist', () {
      events.failure = _notFound;
      return screenOf();
    });
  });

  Future<void> open(
    WidgetTester tester, {
    EventDetails? event,
    DateTime? now,
    SeatMap? map,
  }) => pumpScreen(
    tester,
    screenOf(event: event, now: now, map: map ?? someSeats()),
  );

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pumpAndSettle();
  }

  /// The first frame brings the news to the screen, that shows it on the next.
  Future<void> hear(WidgetTester tester, LiveSeats news) async {
    seats.say(news);
    await tester.pump();
    await tester.pump();
  }

  Future<void> change(WidgetTester tester, List<AppLifecycleState> states) {
    states.forEach(tester.binding.handleAppLifecycleStateChanged);
    return tester.pump();
  }

  bool isOff(WidgetTester tester) =>
      tester.widget<ActionButton>(find.byType(ActionButton)).onPressed == null;

  testWidgets('tells what, when and where', (tester) async {
    await open(
      tester,
      event: someDetails(
        startsAt: startsAt,
        description: 'Três bandas e um palco.',
      ),
    );

    expect(find.byType(PosterTitle), findsOneWidget);
    expect(
      find.bySemanticsLabel('Sábado, 16 de janeiro, às 21:00'),
      findsOneWidget,
    );
    expect(find.text('Arena Recife'), findsOneWidget);
    expect(find.text('Av. do Cais, 500, Recife'), findsOneWidget);
    expect(find.text('Três bandas e um palco.'), findsOneWidget);
  });

  group('with a column for the action', () {
    const lying = Size(915, 412);

    testWidgets('the sectors go to the top of it', (tester) async {
      await pumpScreen(tester, screenOf(map: someSeats()), size: lying);

      final column = tester.getRect(find.byType(SideArea));
      final sectors = tester.getRect(find.byType(SectorList));
      final action = tester.getRect(find.text('Escolher assentos'));
      expect(column.contains(sectors.center), isTrue);
      expect(column.contains(action.center), isTrue);
      expect(sectors.top, lessThan(action.top));

      await touch(tester, 'Escolher assentos');
      expect(asked, ['seats of null']);
    });

    testWidgets('it is there before the event, for nothing to move', (
      tester,
    ) async {
      events.delay = never();
      await pumpScreen(tester, screenOf(), size: lying, isMoving: true);

      expect(find.byType(BlankLines), findsOneWidget);
      expect(find.byType(SideArea), findsOneWidget);
    });

    testWidgets('it is not there when the event is not', (tester) async {
      events.failure = _notFound;
      await pumpScreen(tester, screenOf(), size: lying);

      expect(find.byType(SideArea), findsNothing);
    });

    testWidgets('a tablet has it only when it is lying down', (tester) async {
      const standing = Size(800, 1280);
      await pumpScreen(tester, screenOf(map: someSeats()), size: standing);
      expect(find.byType(SideArea), findsNothing);

      tester.view.physicalSize = standing.flipped;
      await tester.pumpAndSettle();
      expect(find.byType(SideArea), findsOneWidget);
      expect(find.byType(SectorList), findsOneWidget);
    });
  });

  group('beside the list', () {
    const side = Size(920, 800);

    testWidgets('closes, and keeps the action below', (tester) async {
      await pumpScreen(
        tester,
        screenOf(map: someSeats(), isBesideList: true),
        size: side,
      );
      expect(find.byType(SideArea), findsNothing);
      expect(find.text('Escolher assentos'), findsOneWidget);

      await tester.tap(find.byTooltip('Fechar'));
      expect(asked, ['back']);
    });

    testWidgets('keeps the color of the top, whatever happens', (tester) async {
      events.failure = _notFound;
      await pumpScreen(tester, screenOf(isBesideList: true), size: side);

      final bar = tester.widget<AdaptiveBar>(find.byType(AdaptiveBar));
      expect(bar.paper, AppColors.vermilion);
    });
  });

  testWidgets('goes back', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });

  testWidgets('shares it from where the button is', (tester) async {
    await open(tester);
    final button = tester.getRect(find.byTooltip('Compartilhar'));

    await tester.tap(find.byTooltip('Compartilhar'));

    final (title, from) = asked.single! as (String, Rect);
    expect(title, 'Noite do Rock');
    expect(from.overlaps(button), isTrue);
  });

  testWidgets('the name goes to the bar when the poster leaves', (
    tester,
  ) async {
    bool isInTheBar() =>
        tester.widget<AdaptiveBar>(find.byType(AdaptiveBar)).showsTitle;
    await open(
      tester,
      event: someDetails(startsAt: startsAt, description: 'Um palco. ' * 80),
    );
    expect(isInTheBar(), isFalse);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(isInTheBar(), isTrue);

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(isInTheBar(), isFalse);
  });

  group('the map of the phone', () {
    testWidgets('opens where it is', (tester) async {
      await open(tester);

      await touch(tester, 'Ver no mapa');

      expect(asked, ['map of Arena Recife']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('says so when there is none', (tester) async {
      hasMap = false;
      await open(tester);

      await touch(tester, 'Ver no mapa');

      expect(
        find.text('Não deu para abrir o mapa neste aparelho.'),
        findsOneWidget,
      );
    });
  });

  group('what there is to do', () {
    testWidgets('with no line, choose the seats', (tester) async {
      await open(tester);

      expect(find.text('Até 4 por pedido'), findsOneWidget);
      await touch(tester, 'Escolher assentos');

      expect(asked, ['seats of null']);
    });

    testWidgets('with a line, join it', (tester) async {
      await open(
        tester,
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
      );

      expect(find.text('Você escolhe os assentos na sua vez.'), findsOneWidget);
      await touch(tester, 'Entrar na fila');

      expect(asked, ['line']);
    });

    testWidgets('the login comes first, and the line right after', (
      tester,
    ) async {
      await open(
        tester,
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
      );
      final page = Completer<void>();
      sessions.delay = page.future;

      await tester.tap(find.text('Entrar na fila'));
      await tester.pump();
      expect(find.text('Entrando…'), findsOneWidget);
      expect(asked, isEmpty);

      page.complete();
      await tester.pumpAndSettle();
      expect(sessions.opened, hasLength(1));
      expect(asked, ['line']);
      expect(find.text('Entrar na fila'), findsOneWidget);
    });

    testWidgets('whoever gives up on the login is not in the line', (
      tester,
    ) async {
      sessions.answer = const Ok(false);
      await open(
        tester,
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
      );

      await touch(tester, 'Entrar na fila');

      expect(asked, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      expect(isOff(tester), isFalse);
    });

    testWidgets('a login that did not work says why', (tester) async {
      sessions.answer = const Failed(OfflineFailure());
      await open(
        tester,
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
      );

      await touch(tester, 'Entrar na fila');

      expect(asked, isEmpty);
      expect(
        find.text('Sem internet. Confira a conexão e tente de novo.'),
        findsOneWidget,
      );
    });

    for (final (item, words) in [
      (halfway(.hold), 'Guardados até as 20:09'),
      (halfway(.hold, seatCount: 1), 'Guardado até as 20:09'),
      (halfway(.pix), 'O Pix vence às 20:09'),
      (halfway(.card), 'O banco está conferindo o cartão'),
    ]) {
      testWidgets('with ${item.kind.name}, go on with it: $words', (
        tester,
      ) async {
        pending.items = [item];
        await open(tester);
        expect(find.text(words), findsOneWidget);
        expect(find.text('Escolher assentos'), findsNothing);

        await touch(tester, 'Continuar o pagamento');

        expect(asked, ['on with order-1']);
      });
    }

    for (final (item, action, support) in [
      (place, 'Ver meu lugar', 'Sua vez por volta das 20:09'),
      (pass, 'Escolher assentos', 'Seu passe vale até as 20:09'),
    ]) {
      testWidgets('with a ${item.kind.name}: $action', (tester) async {
        pending.items = [item];
        await open(
          tester,
          event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
        );
        expect(find.text(support), findsOneWidget);
        expect(find.text('Entrar na fila'), findsNothing);

        await touch(tester, action);

        expect(asked, ['on with event-1']);
      });
    }

    testWidgets('with a pass and no seat left, wait for one', (tester) async {
      pending.items = [pass];
      await open(
        tester,
        event: someDetails(startsAt: startsAt, hasWaitingRoom: true),
        map: someSeats(box: 0, stalls: 0),
      );

      expect(isOff(tester), isTrue);
      expect(find.text('Esgotado'), findsWidgets);
    });

    testWidgets('with no seat left, wait for one', (tester) async {
      await open(tester, map: someSeats(box: 0, stalls: 0));

      expect(isOff(tester), isTrue);
      expect(
        find.text('Se alguém desistir, o lugar volta a aparecer aqui.'),
        findsOneWidget,
      );

      seats.say(LiveSeats(isLive: true, map: someSeats(box: 1, stalls: 0)));
      await tester.pumpAndSettle();

      expect(isOff(tester), isFalse);
      expect(find.text('1 livre'), findsOneWidget);
    });

    testWidgets('is said when it changes, and not on arrival', (tester) async {
      await open(tester);
      final reader = ListeningReader(tester);
      expect(reader.heard(), isEmpty);

      Future<void> change({required int box}) async {
        seats.say(LiveSeats(isLive: true, map: someSeats(box: box, stalls: 0)));
        await tester.pump();
        await tester.pump();
      }

      await change(box: 0);
      await tester.pump(const Duration(seconds: 4));
      expect(reader.heard(), [
        'Esgotado\nSe alguém desistir, o lugar volta a aparecer aqui.',
      ]);

      // Somebody takes the seat as soon as it is back.
      await change(box: 1);
      await change(box: 0);
      await tester.pump(const Duration(seconds: 4));
      expect(reader.heard(), isEmpty);

      await change(box: 1);
      await tester.pump(const Duration(seconds: 4));
      expect(reader.heard(), ['Escolher assentos\nAté 4 por pedido']);
    });

    testWidgets('is said when what was halfway is over', (tester) async {
      pending.items = [halfway(.hold)];
      await open(tester);
      final reader = ListeningReader(tester);

      await pending.forget();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(reader.heard(), ['Escolher assentos\nAté 4 por pedido']);
    });

    testWidgets('after it began, nothing', (tester) async {
      await open(tester, now: startsAt);

      expect(isOff(tester), isTrue);
      expect(find.text('Este evento já começou.'), findsOneWidget);
      await touch(tester, 'Camarote');
      expect(asked, isEmpty);
    });
  });

  group('the sectors', () {
    testWidgets('tell the seats left as they change', (tester) async {
      await open(tester);
      expect(find.text('14 livres'), findsOneWidget);
      expect(find.text('132 livres'), findsOneWidget);

      seats.say(LiveSeats(isLive: true, map: someSeats(box: 0)));
      await tester.pumpAndSettle();

      expect(find.text('14 livres'), findsNothing);
      expect(find.text('Esgotado'), findsOneWidget);
    });

    testWidgets('lead to their seats', (tester) async {
      await open(tester);

      await touch(tester, 'Camarote');

      expect(asked, ['seats of box']);
    });

    testWidgets('say when the numbers are not from now', (tester) async {
      await open(tester);
      expect(find.text('Reconectando…'), findsNothing);

      await hear(tester, LiveSeats(isLive: false, map: someSeats()));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Reconectando…'), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Reconectando…'), findsOneWidget);
      expect(find.text('14 livres'), findsOneWidget);
    });

    testWidgets('say when nobody knows yet, and do not grow after', (
      tester,
    ) async {
      await pumpScreen(tester, screenOf(), isMoving: true);
      expect(find.text('Buscando os lugares livres…'), findsOneWidget);
      double between(String one, String other) =>
          tester.getTopLeft(find.text(other)).dy -
          tester.getTopLeft(find.text(one)).dy;
      final before = between('Camarote', 'Cadeira Inferior');

      seats.say(LiveSeats(isLive: true, map: someSeats()));
      await tester.pumpAndSettle();

      expect(find.text('Buscando os lugares livres…'), findsNothing);
      expect(between('Camarote', 'Cadeira Inferior'), before);
    });
  });

  testWidgets('watches the seats only while somebody looks', (tester) async {
    await open(tester);
    expect(seats.watched, ['event-1']);

    await change(tester, [.inactive, .hidden, .paused]);
    expect(seats.watched, isEmpty);

    await change(tester, [.hidden, .inactive, .resumed]);
    expect(seats.watched, ['event-1']);
  });

  group('while it does not come', () {
    testWidgets('the poster is there, and then the rest', (tester) async {
      events.delay = never();
      await pumpScreen(tester, screenOf(), isMoving: true);

      expect(find.byType(BlankLines), findsOneWidget);
      expect(find.byType(ActionButton), findsNothing);
      expect(find.byType(LongWaitNote), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byType(LongWaitNote), findsOneWidget);
    });

    testWidgets('the poster has what the list knew', (tester) async {
      events
        ..delay = never()
        ..listedBefore = someEvent(1, title: 'Noite do Rock');
      await pumpScreen(tester, screenOf(), isMoving: true);

      expect(find.byType(PosterTitle), findsOneWidget);
      expect(find.byType(PosterDate), findsOneWidget);
      expect(find.byType(BlankLines), findsOneWidget);
      // A page with no name is opened in silence.
      expect(
        find.semantics.byLabel('Noite do Rock'),
        isSemantics(namesRoute: true),
      );
    });

    testWidgets('a name that comes after the page is said', (tester) async {
      final answer = Completer<void>();
      events.delay = answer.future;
      await pumpScreen(tester, screenOf(), isMoving: true);
      final news = find.ancestor(
        of: find.byType(PosterTitle),
        matching: find.byType(SaidOnce),
      );
      expect(find.byType(PosterTitle), findsNothing);

      answer.complete();
      await tester.pump();
      await tester.pump();
      expect(tester.getSemantics(news), isSemantics(isLiveRegion: true));

      // Once is enough.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(tester.getSemantics(news), isSemantics(isLiveRegion: false));
    });

    testWidgets('with no internet, it still tells what it is', (tester) async {
      events
        ..failure = const OfflineFailure()
        ..listedBefore = someEvent(1, title: 'Noite do Rock');
      await open(tester);

      expect(find.byType(PosterTitle), findsNothing);
      // Hidden in the bar, it would be hidden from who listens too.
      expect(find.semantics.byLabel('Noite do Rock'), findsOne);
    });

    testWidgets('with no internet, tries again when asked', (tester) async {
      events.failure = const OfflineFailure();
      await open(tester);
      expect(find.text('Sem internet'), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).foregroundColor,
        AppColors.ink,
      );

      events.failure = null;
      await tester.tap(find.text('Tentar de novo'));
      await hear(tester, LiveSeats(isLive: true, map: someSeats()));

      expect(find.text('Sem internet'), findsNothing);
      expect(find.text('Escolher assentos'), findsOneWidget);
      expect(find.text('14 livres'), findsOneWidget);
    });

    testWidgets('one that does not exist leads to the others', (tester) async {
      events.failure = _notFound;
      await open(tester);
      expect(find.text('Evento não encontrado.'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsNothing);

      await touch(tester, 'Ver eventos');

      expect(asked, ['back']);
    });
  });
}
