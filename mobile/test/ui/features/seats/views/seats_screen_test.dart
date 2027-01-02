import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/event_details.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/line_spot.dart';
import 'package:soldout/domain/models/live_seats.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/named_seat.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/seat.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_view.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/hold_seats_use_case.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';
import 'package:soldout/ui/features/seats/view_models/seats_view_model.dart';
import 'package:soldout/ui/features/seats/views/blank_seats.dart';
import 'package:soldout/ui/features/seats/views/seat_legend.dart';
import 'package:soldout/ui/features/seats/views/seat_list.dart';
import 'package:soldout/ui/features/seats/views/seats_screen.dart';
import 'package:soldout/ui/features/seats/views/sector_map.dart';
import 'package:soldout/ui/features/seats/views/sector_miniature.dart';

import '../../../../fakes/fake_event_repository.dart';
import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_seat_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_settings_repository.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_events.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';
import '../../../for_everyone.dart';
import '../../../listening_reader.dart';

const _hasAnother = ServerFailure(
  status: 409,
  type: 'urn:soldout:problem:active-hold',
  title: 'Reserva em aberto',
  detail: 'Você já tem uma reserva aberta para este evento.',
  extras: {'holdId': 'hold-0'},
);

const _notFound = ServerFailure(
  status: 404,
  type: 'urn:soldout:problem:not-found',
  title: 'Evento não encontrado.',
  detail: 'Ele pode ter saído do ar.',
);

void main() {
  late FakeEventRepository events;
  late FakeSeatRepository seats;
  late FakeHoldRepository holds;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;
  late FakeSessionRepository sessions;
  late FakeSettingsRepository settings;
  late List<Object> asked;

  /// What the phone was asked to do in the hand of the person.
  late List<Object?> vibrations;

  setUp(() {
    events = FakeEventRepository();
    seats = FakeSeatRepository();
    holds = FakeHoldRepository();
    pending = FakePendingRepository();
    line = FakeWaitingRoomRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    settings = FakeSettingsRepository();
    asked = [];
    vibrations = [];
    final phone =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              vibrations.add(call.arguments);
            }
            return null;
          });
    addTearDown(
      () => phone.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  });

  /// Ten minutes before the end of the hold, and a week before the event.
  final now = DateTime.utc(2027, 1, 10, 13, 24);

  /// The hour of its end, where the test is running.
  final until = someHold().expiresAt.hourWords;
  Future<void> never() => Completer<void>().future;

  SeatMap mapOf({Map<String, SeatStatus> stalls = const {}}) => SeatMap(
    sectors: [
      wideSector('box', rows: 2, seatsPerRow: 6),
      wideSector('stalls', statuses: stalls),
    ],
  );
  LiveSeats live(SeatMap map) => LiveSeats(isLive: true, map: map);

  /// The screen as the router opens it, and what happens [after] that.
  Widget screenOf({
    SeatMap? map,
    EventDetails? event,
    DateTime? at,
    List<NamedSeat> chosen = const [],
    void Function(SeatsViewModel viewModel)? after,
  }) {
    if (event != null) events.event = event;
    seats.choices['event-1'] = chosen;
    final followLine = lineFollower(line: line, pending: pending);
    final viewModel = SeatsViewModel(
      eventId: 'event-1',
      events: events,
      seats: seats,
      holds: holds,
      holdSeats: HoldSeatsUseCase(
        holds: holds,
        pending: pending,
        line: line,
        followLine: followLine,
      ),
      line: line,
      followLine: followLine,
      pending: pending,
      sessions: sessions,
      settings: settings,
      clock: ServerClock()..learn(at ?? now, trip: Duration.zero),
      sectorId: 'stalls',
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute());
    if (map != null) seats.say(live(map));
    after?.call(viewModel);
    return SeatsScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onSeeEvents: () => asked.add('events'),
      onPay: (hold) => asked.add('pay ${hold.id}'),
      onJoinLine: () => asked.add('line'),
      onSeePlace: () => asked.add('place'),
    );
  }

  final two = [aSeat('C7'), aSeat('C8')];

  /// In the line, with ten minutes to go, and with the pass at last.
  final place = somePlace(turnAt: now.add(const Duration(minutes: 10)));
  final pass = somePass(expiresAt: now.add(const Duration(minutes: 11)));
  final lost = someLostTurn(endedAt: now.subtract(const Duration(minutes: 1)));

  group('for everyone:', () {
    testForEveryone('with nothing chosen', () => screenOf(map: mapOf()));
    testForEveryone(
      'with seats of two sectors',
      () => screenOf(
        map: mapOf(),
        chosen: [
          aSeat('A2', sector: 'box'),
          ...two,
        ],
      ),
    );
    testForEveryone('with the seats kept', () {
      holds.open.value = {'event-1': someHold()};
      return screenOf(map: mapOf());
    });
    testForEveryone('in a list', () {
      settings = FakeSettingsRepository(seatView: .list);
      return screenOf(map: mapOf(), chosen: two);
    });
    testForEveryone('in a list, with the seats kept', () {
      settings = FakeSettingsRepository(seatView: .list);
      holds.open.value = {'event-1': someHold()};
      return screenOf(map: mapOf());
    });
    testForEveryone(
      'with a line',
      () => screenOf(map: mapOf(), event: someDetails(hasWaitingRoom: true)),
    );
    for (final (name, spot) in <(String, LineSpot)>[
      ('with a place in the line', place),
      ('with a pass', pass),
      ('with a pass that ended', lost),
    ]) {
      testForEveryone(name, isMoving: spot is QueuePass, () {
        line = FakeWaitingRoomRepository(known: [spot])..answers = [Ok(spot)];
        return screenOf(map: mapOf(), event: someDetails(hasWaitingRoom: true));
      });
    }
    testForEveryone(
      'with no seat left',
      () => screenOf(map: someSeats(box: 0, stalls: 0)),
    );
    testForEveryone(
      'after it began',
      () => screenOf(map: mapOf(), at: DateTime.utc(2027, 1, 17)),
    );
    testForEveryone('at the login', isMoving: true, () {
      sessions = FakeSessionRepository()..delay = never();
      return screenOf(
        map: mapOf(),
        chosen: two,
        after: (viewModel) => unawaited(viewModel.reserve.execute()),
      );
    });
    testForEveryone('while the server is at it', isMoving: true, () {
      holds.delay = never();
      return screenOf(
        map: mapOf(),
        chosen: two,
        after: (viewModel) => unawaited(viewModel.reserve.execute()),
      );
    });
    testForEveryone('while it lets the seats go', isMoving: true, () {
      holds
        ..open.value = {'event-1': someHold()}
        ..delay = never();
      return screenOf(
        map: mapOf(),
        after: (viewModel) => unawaited(viewModel.release.execute()),
      );
    });
    testForEveryone('with a hold from before', () {
      holds
        ..failures.add(_hasAnother)
        ..truth = someHold(id: 'hold-0', seats: [aSeat('C4'), aSeat('C5')]);
      return screenOf(
        map: mapOf(),
        chosen: two,
        after: (viewModel) => unawaited(viewModel.reserve.execute()),
      );
    });
    testForEveryone('with an order from before', () {
      pending.items = [somePending()];
      holds
        ..failures.add(_hasAnother)
        ..truth = someHold(id: 'hold-0', seats: [aSeat('C4'), aSeat('C5')]);
      return screenOf(
        map: mapOf(),
        chosen: two,
        after: (viewModel) => unawaited(viewModel.reserve.execute()),
      );
    });
    testForEveryone(
      'with no connection',
      isMoving: true,
      () => screenOf(
        map: mapOf(),
        chosen: two,
        after: (_) => seats.say(const LiveSeats(isLive: false)),
      ),
    );
    testForEveryone('before the seats', isMoving: true, screenOf);
    testForEveryone('before the list of them', isMoving: true, () {
      settings = FakeSettingsRepository(seatView: .list);
      return screenOf();
    });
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
    SeatMap? map,
    EventDetails? event,
    DateTime? at,
    List<NamedSeat> chosen = const [],
  }) => pumpScreen(
    tester,
    screenOf(map: map ?? mapOf(), event: event, at: at, chosen: chosen),
  );

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pumpAndSettle();
  }

  /// The map draws its seats, so there is no piece to look for.
  Future<void> touchSeat(WidgetTester tester, String name) async {
    final map = find.byType(SectorMap);
    final SectorMap(:drawing, :camera) = tester.widget(map);
    final row = drawing.sector.rows.indexWhere((it) => name[0] == it.label);
    final seat = drawing.centerOf(row, int.parse(name.substring(1)) - 1);
    await tester.tapAt(
      tester.getTopLeft(map) + (seat - camera.origin) * camera.scale,
    );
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

  testWidgets('goes back', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });

  group('with a column for the action', () {
    const lying = Size(915, 412);

    /// How many pieces of this kind there are, and all of them in the column.
    void expectInColumn(WidgetTester tester, List<Type> types) {
      final column = find.byType(SideArea);
      for (final type in types) {
        expect(find.byType(type), findsOneWidget);
        expect(
          find.descendant(of: column, matching: find.byType(type)),
          findsOneWidget,
        );
      }
    }

    testWidgets('the map goes down to the end of the screen', (tester) async {
      await pumpScreen(
        tester,
        screenOf(map: mapOf(), chosen: two),
        size: lying,
      );

      expect(tester.getRect(find.byType(SectorMap)).bottom, lying.height);
      expectInColumn(tester, [SeatLegend, SectorMiniature, ActionButton]);
      await touch(tester, 'Reservar 2 assentos');
      expect(find.text('Continuar o pagamento'), findsOneWidget);
    });

    testWidgets('the list needs nothing to be read', (tester) async {
      settings = FakeSettingsRepository(seatView: .list);
      await pumpScreen(tester, screenOf(map: mapOf()), size: lying);

      expect(tester.getRect(find.byType(SeatList)).bottom, lying.height);
      expectInColumn(tester, [ActionButton]);
      expect(find.byType(SeatLegend), findsNothing);
      expect(find.byType(SectorMiniature), findsNothing);
    });

    testWidgets('turning the phone keeps the choice', (tester) async {
      await open(tester);
      await touchSeat(tester, 'C7');

      tester.view.physicalSize = lying;
      await tester.pumpAndSettle();
      await touchSeat(tester, 'C8');

      expectInColumn(tester, [ActionButton]);
      expect(find.text('Reservar 2 assentos'), findsOneWidget);
    });

    testWidgets('there is none when the seats did not come', (tester) async {
      events.failure = const OfflineFailure();
      await pumpScreen(tester, screenOf(), size: lying);

      expect(find.byType(SideArea), findsNothing);
    });
  });

  group('the choice', () {
    testWidgets('grows and shrinks with the touches on the map', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Escolha seus assentos'), findsOneWidget);
      expect(find.text('Até 4 por pedido'), findsOneWidget);
      expect(isOff(tester), isTrue);

      await touchSeat(tester, 'C8');
      await touchSeat(tester, 'C7');
      expect(find.text('C7 e C8'), findsOneWidget);
      expect(find.text(const Money(36000).words), findsOneWidget);
      expect(find.text('Reservar 2 assentos'), findsOneWidget);
      expect(isOff(tester), isFalse);

      await touchSeat(tester, 'C7');
      expect(find.text('C8'), findsOneWidget);
      expect(find.text('Reservar 1 assento'), findsOneWidget);
      expect(vibrations, List.filled(3, 'HapticFeedbackType.lightImpact'));
    });

    testWidgets('does not take what is taken, and says why', (tester) async {
      await open(tester, map: mapOf(stalls: {'C8': .sold, 'C9': .held}));

      await touchSeat(tester, 'C8');
      expect(find.text('C8 já foi vendido.'), findsOneWidget);

      await touchSeat(tester, 'C9');
      expect(
        find.text('C9 está reservado. Se a pessoa desistir, ele fica livre.'),
        findsOneWidget,
      );
      expect(find.text('Escolha seus assentos'), findsOneWidget);
      expect(vibrations, isEmpty);
    });

    testWidgets('loses what somebody else takes, and the phone shakes', (
      tester,
    ) async {
      await open(tester, chosen: two);

      await hear(tester, live(mapOf(stalls: {'C7': .held})));
      await tester.pumpAndSettle();

      expect(
        find.text('C7 acabou de ser reservado por outra pessoa.'),
        findsOneWidget,
      );
      expect(find.text('C8'), findsOneWidget);
      expect(find.text('Reservar 1 assento'), findsOneWidget);
      expect(vibrations, ['HapticFeedbackType.warningNotification']);
    });

    testWidgets('goes on in another sector, and names both', (tester) async {
      await open(tester, chosen: [aSeat('C7')]);

      await touch(tester, 'Camarote');
      expect(find.text('Cadeira Inferior C7'), findsOneWidget);
      await touchSeat(tester, 'A2');

      expect(find.text('Camarote A2, Cadeira Inferior C7'), findsOneWidget);
      expect(find.text(const Money(50000).words), findsOneWidget);
    });
  });

  group('the hold', () {
    testWidgets('takes the seats, and leads to the payment', (tester) async {
      final answer = Completer<void>();
      holds.delay = answer.future;
      await open(tester, chosen: two);

      await tester.tap(find.text('Reservar 2 assentos'));
      await tester.pump();
      expect(find.text('Reservando…'), findsOneWidget);

      answer.complete();
      await tester.pumpAndSettle();
      expect(holds.asked, [
        ['stalls-C7', 'stalls-C8'],
      ]);
      expect(find.text('C7 e C8'), findsOneWidget);
      expect(find.textContaining('Guardados para você até as'), findsOneWidget);
      expect(find.text('Guardado para você'), findsOneWidget);
      expect(find.text('Sua escolha'), findsNothing);

      await touch(tester, 'Continuar o pagamento');
      expect(asked, ['pay hold-1']);
    });

    testWidgets('is said when it is made, and not after each question', (
      tester,
    ) async {
      final deadline = find.textContaining('Guardados para você até as');
      await open(tester, chosen: two);

      await touch(tester, 'Reservar 2 assentos');
      expect(tester.getSemantics(deadline), isSemantics(isLiveRegion: true));
      await tester.pump(const Duration(seconds: 1));
      await touch(tester, 'Soltar os assentos');
      await touch(tester, 'Ficar com eles');

      expect(tester.getSemantics(deadline), isSemantics(isLiveRegion: false));
    });

    testWidgets('that did not work says why, and may be asked again', (
      tester,
    ) async {
      holds.failures.add(const OfflineFailure());
      await open(tester, chosen: two);

      await touch(tester, 'Reservar 2 assentos');

      expect(
        find.text('Sem internet. Confira a conexão e tente de novo.'),
        findsOneWidget,
      );
      expect(isOff(tester), isFalse);
    });

    testWidgets('lets the seats go, but only after a question', (tester) async {
      holds.open.value = {'event-1': someHold()};
      await open(tester);
      expect(find.text('Guardados para você até as $until'), findsOneWidget);

      await touch(tester, 'Soltar os assentos');
      expect(
        find.text('C7 e C8 voltam à venda, e outra pessoa pode pegar.'),
        findsOneWidget,
      );
      await touch(tester, 'Ficar com eles');
      expect(holds.released, isEmpty);

      final answer = Completer<void>();
      holds.delay = answer.future;
      await touch(tester, 'Soltar os assentos');
      await tester.tap(find.text('Soltar'));
      await tester.pump();
      expect(find.text('Soltando…'), findsOneWidget);
      expect(isOff(tester), isTrue);

      answer.complete();
      await tester.pumpAndSettle();
      expect(holds.released, ['hold-1']);
      expect(find.text('Escolha seus assentos'), findsOneWidget);
      expect(find.text('C7 e C8 voltaram à venda.'), findsOneWidget);
    });

    testWidgets('of one seat speaks of one', (tester) async {
      holds.open.value = {
        'event-1': someHold(seats: [aSeat('C7')]),
      };
      await open(tester);
      expect(find.text('Guardado para você até as $until'), findsOneWidget);

      await touch(tester, 'Soltar o assento');

      expect(find.text('Soltar o assento?'), findsOneWidget);
      expect(
        find.text('C7 volta à venda, e outra pessoa pode pegar.'),
        findsOneWidget,
      );
      expect(find.text('Ficar com ele'), findsOneWidget);
    });

    testWidgets('that is an order already is only there to be paid', (
      tester,
    ) async {
      holds.open.value = {'event-1': someHold()};
      pending.items = [somePending()];
      await open(tester);

      expect(find.text('Guardados para você até as $until'), findsOneWidget);
      expect(find.text('Soltar os assentos'), findsNothing);
      await touchSeat(tester, 'C9');
      expect(
        find.text('Para escolher outros, pague antes o pedido aberto.'),
        findsOneWidget,
      );

      await touch(tester, 'Continuar o pagamento');
      expect(asked, ['pay hold-1']);
    });

    testWidgets('may end somewhere else, and the map is back', (tester) async {
      final kept = someHold();
      holds.open.value = {'event-1': kept};
      await open(tester, map: mapOf(stalls: {'C7': .held, 'C8': .held}));

      holds.truth = kept.copyWith(status: HoldStatus.expired);
      await hear(tester, live(mapOf()));
      await tester.pumpAndSettle();

      expect(
        find.text('O tempo da reserva acabou e os assentos voltaram à venda.'),
        findsOneWidget,
      );
      await touchSeat(tester, 'C7');
      expect(find.text('Reservar 1 assento'), findsOneWidget);
    });
  });

  group('a hold from before', () {
    /// The server keeps C4 and C5, and the person has just asked for others.
    Future<void> meet(
      WidgetTester tester, {
      required List<NamedSeat> chosen,
    }) async {
      holds
        ..failures.add(_hasAnother)
        ..truth = someHold(id: 'hold-0', seats: [aSeat('C4'), aSeat('C5')]);
      await open(tester, chosen: chosen);
      await tester.tap(find.textContaining('Reservar '));
      await tester.pumpAndSettle();
      expect(find.text('Você já tem uma reserva aberta'), findsOneWidget);
    }

    testWidgets('may go on', (tester) async {
      await meet(tester, chosen: two);

      await touch(tester, 'Continuar a reserva');

      expect(find.text('C4 e C5'), findsOneWidget);
      expect(find.text('Continuar o pagamento'), findsOneWidget);
      expect(holds.released, isEmpty);
      expect(seats.choices['event-1'], isEmpty);
    });

    testWidgets('speaks of one when a single seat is asked for', (
      tester,
    ) async {
      await meet(tester, chosen: [aSeat('C7')]);

      expect(find.textContaining('Para ficar com C7,'), findsOneWidget);
      expect(find.text('Soltar e reservar este'), findsOneWidget);
    });

    testWidgets('may give its place to the new one', (tester) async {
      await meet(tester, chosen: two);

      expect(find.textContaining('Para ficar com C7 e C8,'), findsOneWidget);
      await touch(tester, 'Soltar e reservar estes');

      expect(holds.released, ['hold-0']);
      expect(holds.asked, hasLength(2));
      expect(find.text('C7 e C8'), findsOneWidget);
      expect(find.text('Continuar o pagamento'), findsOneWidget);
    });

    testWidgets('that is an order already does not give its place', (
      tester,
    ) async {
      pending.items = [somePending()];
      await meet(tester, chosen: two);

      expect(
        find.text(
          'É uma reserva por vez em cada evento, e a sua já virou um pedido. '
          'Para ficar com C7 e C8, pague antes o que está aberto.',
        ),
        findsOneWidget,
      );
      expect(find.text('Soltar e reservar estes'), findsNothing);
      await touch(tester, 'Continuar a reserva');

      expect(find.text('C4 e C5'), findsOneWidget);
    });

    testWidgets('may wait, and nothing is lost', (tester) async {
      await meet(tester, chosen: two);

      await tester.tap(find.byTooltip('Fechar'));
      await tester.pumpAndSettle();
      expect(find.text('C4 e C5'), findsOneWidget);

      await touch(tester, 'Soltar os assentos');
      await touch(tester, 'Soltar');
      expect(find.text('C7 e C8'), findsOneWidget);
      expect(find.text('Reservar 2 assentos'), findsOneWidget);
    });
  });

  group('the login', () {
    testWidgets('comes first, and the hold right after', (tester) async {
      final page = Completer<void>();
      sessions = FakeSessionRepository()..delay = page.future;
      await open(tester, chosen: two);

      await tester.tap(find.text('Reservar 2 assentos'));
      await tester.pump();
      expect(find.text('Entrando…'), findsOneWidget);
      expect(holds.asked, isEmpty);

      page.complete();
      await tester.pumpAndSettle();
      expect(find.text('Continuar o pagamento'), findsOneWidget);
    });

    testWidgets('left halfway keeps the choice', (tester) async {
      sessions = FakeSessionRepository()..answer = const Ok(false);
      await open(tester, chosen: two);

      await touch(tester, 'Reservar 2 assentos');

      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Reservar 2 assentos'), findsOneWidget);
      expect(isOff(tester), isFalse);
    });
  });

  group('with a line', () {
    final event = someDetails(hasWaitingRoom: true);

    testWidgets('the map is only for looking at', (tester) async {
      await open(tester, event: event);
      const words = 'Você escolhe os assentos na sua vez.';
      expect(find.text(words), findsOneWidget);

      await touchSeat(tester, 'C7');

      // Below the map and on the strip that passes.
      expect(find.text(words), findsNWidgets(2));
      expect(vibrations, isEmpty);
    });

    testWidgets('the way in goes through the login', (tester) async {
      sessions = FakeSessionRepository();
      await open(tester, event: event);

      await touch(tester, 'Entrar na fila');

      expect(sessions.opened, hasLength(1));
      expect(asked, ['line']);
    });

    testWidgets('without the login there is no place in it', (tester) async {
      sessions = FakeSessionRepository()..answer = const Ok(false);
      await open(tester, event: event);

      await touch(tester, 'Entrar na fila');
      expect(find.byType(SnackBar), findsNothing);

      sessions.answer = const Failed(OfflineFailure());
      await touch(tester, 'Entrar na fila');
      expect(
        find.text('Sem internet. Confira a conexão e tente de novo.'),
        findsOneWidget,
      );
      expect(asked, isEmpty);
    });

    void keep(LineSpot spot) =>
        line = FakeWaitingRoomRepository(known: [spot])..answers = [Ok(spot)];

    testWidgets('whoever is in it goes back to their place', (tester) async {
      keep(place);
      await open(tester, event: event);
      final hour = place.turnAt.hourWords;
      expect(find.text('Sua vez por volta das $hour'), findsOneWidget);
      expect(find.byType(DeadlineStrip), findsNothing);

      await touch(tester, 'Ver meu lugar');

      expect(asked, ['place']);
    });

    testWidgets('the pass opens the seats, and says how long it is good for', (
      tester,
    ) async {
      keep(pass);
      await pumpScreen(
        tester,
        screenOf(map: mapOf(), event: event),
        isMoving: true,
      );
      expect(find.text('Seu passe vale por mais'), findsOneWidget);
      expect(find.text('10:58'), findsOneWidget);

      await tester.tap(find.text('Ver em lista'));
      await tester.pump();
      await tester.tap(find.text('8').first);
      await tester.pump();
      await tester.tap(find.text('Reservar 1 assento'));
      await tester.pump();
      await tester.pump();

      // A screen never has two clocks, and now it is the seats that end.
      expect(holds.passes, [pass]);
      expect(find.text('Continuar o pagamento'), findsOneWidget);
      expect(find.byType(DeadlineStrip), findsNothing);
    });

    testWidgets('a pass that ends leads back to the line', (tester) async {
      keep(lost);
      await open(tester, event: event, chosen: two);
      expect(find.text('Seu passe venceu'), findsOneWidget);

      await touch(tester, 'Entrar na fila de novo');

      expect(asked, ['line']);
    });

    testWidgets('the turn that comes on the map is felt in the hand', (
      tester,
    ) async {
      line = FakeWaitingRoomRepository(known: [place])
        ..answers = [Ok(place), Ok(pass)];
      await pumpScreen(
        tester,
        screenOf(map: mapOf(), event: event),
        isMoving: true,
      );
      expect(vibrations, isEmpty);

      await tester.pump(const Duration(minutes: 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.text('Chegou a sua vez. Escolha seus assentos.'),
        findsOneWidget,
      );
      expect(vibrations, ['HapticFeedbackType.successNotification']);
    });
  });

  testWidgets('has not the same name as the page of the event', (tester) async {
    final isHere = isSemantics(namesRoute: true, isHeader: true);
    await open(tester);
    expect(find.text('Noite do Rock'), findsOneWidget);
    expect(find.semantics.byLabel('Assentos, Noite do Rock'), isHere);

    // It has one even before it knows of which event.
    events.delay = never();
    await pumpScreen(tester, screenOf(map: mapOf()), isMoving: true);
    expect(find.semantics.byLabel('Assentos'), isHere);
  });

  testWidgets('with no seat left, waits for one', (tester) async {
    await open(tester, map: someSeats(box: 0, stalls: 0));
    expect(isOff(tester), isTrue);
    expect(find.text('Esgotado'), findsOneWidget);

    await hear(tester, live(mapOf()));
    await tester.pumpAndSettle();

    expect(find.text('Esgotado'), findsNothing);
    expect(find.text('Escolha seus assentos'), findsOneWidget);
  });

  testWidgets('says when the last seat goes, and when one is back', (
    tester,
  ) async {
    await open(tester);
    final reader = ListeningReader(tester);

    await hear(tester, live(someSeats(box: 0, stalls: 0)));
    await tester.pump(const Duration(seconds: 4));
    expect(reader.heard(), [
      'Esgotado\nSe alguém desistir, o lugar volta a aparecer aqui.',
    ]);

    await hear(tester, live(mapOf()));
    await tester.pump(const Duration(seconds: 4));
    expect(reader.heard(), ['Escolha seus assentos\nAté 4 por pedido']);
  });

  testWidgets('says nothing of a seat that is back only for a blink', (
    tester,
  ) async {
    await open(tester, map: someSeats(box: 0, stalls: 0));
    final reader = ListeningReader(tester);

    await hear(tester, live(mapOf()));
    await hear(tester, live(someSeats(box: 0, stalls: 0)));
    await tester.pump(const Duration(seconds: 4));

    expect(reader.heard(), isEmpty);
  });

  testWidgets('after it began, there is nothing to choose', (tester) async {
    await open(tester, at: DateTime.utc(2027, 1, 17));
    expect(isOff(tester), isTrue);
    expect(find.text('Vendas encerradas'), findsOneWidget);

    await touchSeat(tester, 'C7');

    expect(
      find.text('As vendas acabaram: este evento já começou.'),
      findsOneWidget,
    );
  });

  group('the list', () {
    testWidgets('has the same choice as the map, and is remembered', (
      tester,
    ) async {
      await open(tester);
      await touchSeat(tester, 'C7');

      await touch(tester, 'Ver em lista');
      expect(find.byType(SectorMap), findsNothing);
      expect(await settings.seatView(), SeatView.list);
      await touch(tester, '8');
      expect(find.text('C7 e C8'), findsOneWidget);

      await touch(tester, 'Ver no mapa');
      expect(find.byType(SeatList), findsNothing);
      expect(await settings.seatView(), SeatView.map);
      expect(find.text('Reservar 2 assentos'), findsOneWidget);
    });

    testWidgets('is where the person left it', (tester) async {
      settings = FakeSettingsRepository(seatView: .list);
      await open(tester);

      expect(find.byType(SeatList), findsOneWidget);
    });

    testWidgets('opens by itself for who listens to the screen', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await open(tester);
      expect(find.byType(SeatList), findsOneWidget);

      // They may still ask for the map, for somebody beside them.
      await touch(tester, 'Ver no mapa');
      expect(find.byType(SectorMap), findsOneWidget);
    });

    testWidgets('of another sector is another one', (tester) async {
      settings = FakeSettingsRepository(seatView: .list);
      await open(tester, chosen: two);
      expect(find.text('Fileira B').hitTestable(), findsOneWidget);
      expect(find.text('Fileira J'), findsOneWidget);

      await touch(tester, 'Camarote');

      expect(find.text('Fileira J'), findsNothing);
      expect(find.text('Fileira A').hitTestable(), findsOneWidget);
    });
  });

  group('the map', () {
    testWidgets('comes back to the seats of the person', (tester) async {
      await open(tester, chosen: two);
      final before = tester.widget<SectorMap>(find.byType(SectorMap)).camera;
      final start = before.origin;
      await tester.drag(find.byType(SectorMap), const Offset(-300, -100));
      await tester.pumpAndSettle();
      expect(before.origin, isNot(start));

      await touch(tester, 'Ver em lista');
      await touch(tester, 'Ver no mapa');

      final camera = tester.widget<SectorMap>(find.byType(SectorMap)).camera;
      expect(camera.origin, start);
    });

    testWidgets('is made again only when a seat changes', (tester) async {
      Object drawing() =>
          tester.widget<SectorMap>(find.byType(SectorMap)).drawing;
      await open(tester);
      final before = drawing();

      await hear(tester, const LiveSeats(isLive: false));
      await tester.pump(const Duration(seconds: 1));
      expect(drawing(), same(before));

      await touchSeat(tester, 'C7');
      expect(drawing(), isNot(same(before)));
    });
  });

  testWidgets('waits for the connection, but only when it really fell', (
    tester,
  ) async {
    await open(tester, chosen: two);
    expect(find.text('Ao vivo'), findsOneWidget);

    await hear(tester, const LiveSeats(isLive: false));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Ao vivo'), findsOneWidget);
    expect(isOff(tester), isFalse);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Reconectando…'), findsOneWidget);
    expect(
      find.text('Dá para reservar assim que a conexão voltar.'),
      findsOneWidget,
    );
    expect(isOff(tester), isTrue);
    expect(find.byType(SectorMap), findsOneWidget);

    await hear(tester, live(mapOf()));
    expect(find.text('Ao vivo'), findsOneWidget);
    expect(isOff(tester), isFalse);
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
    testWidgets('shows where the seats are going to be', (tester) async {
      await pumpScreen(tester, screenOf(), isMoving: true);

      expect(find.byType(BlankSeats), findsOneWidget);
      expect(find.bySemanticsLabel('Carregando os assentos'), findsOneWidget);
      expect(find.text('Ao vivo'), findsNothing);
      expect(isOff(tester), isTrue);
      expect(find.byType(LongWaitNote), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      expect(find.byType(LongWaitNote), findsOneWidget);

      await hear(tester, live(mapOf()));
      expect(find.byType(BlankSeats), findsNothing);
      expect(find.byType(SectorMap), findsOneWidget);
    });

    testWidgets('with no internet, tries again when asked', (tester) async {
      events.failure = const OfflineFailure();
      await open(tester);
      expect(find.text('Sem internet'), findsOneWidget);
      expect(find.byType(ActionButton), findsOneWidget);

      events.failure = null;
      await tester.tap(find.text('Tentar de novo'));
      await hear(tester, live(mapOf()));

      expect(find.text('Sem internet'), findsNothing);
      expect(find.byType(SectorMap), findsOneWidget);
    });

    testWidgets('one that does not exist leads to the others', (tester) async {
      events.failure = _notFound;
      await open(tester);
      expect(find.text('Evento não encontrado.'), findsOneWidget);

      await touch(tester, 'Ver eventos');

      expect(asked, ['events']);
    });
  });
}
