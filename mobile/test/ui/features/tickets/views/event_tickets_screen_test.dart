import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';
import 'package:soldout/ui/features/tickets/view_models/event_tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/event_tickets_screen.dart';
import 'package:soldout/ui/features/tickets/views/open_tickets.dart';
import 'package:soldout/ui/features/tickets/views/page_dots.dart';
import 'package:soldout/ui/features/tickets/views/ticket_position.dart';
import 'package:soldout/ui/features/tickets/views/ticket_seat.dart';

import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/some_tickets.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  // In the hour of the phone, wherever this test runs.
  final now = DateTime(2027, 1, 16, 20, 40);
  final arrived = DateTime(2027, 1, 16, 20, 14);
  final c7 = aTicket('C7');
  final c8 = aTicket('C8', type: .half);
  final used = aTicket('C7', usedAt: arrived);

  EventTickets rock(List<Ticket> tickets) =>
      someTickets(startsAt: DateTime(2027, 1, 16, 21), tickets: tickets);

  late FakeTicketRepository tickets;
  late List<String> asked;
  late ServerClock clock;
  late EventTicketsViewModel viewModel;

  setUp(() {
    tickets = FakeTicketRepository(
      wallet: Wallet(
        events: [
          rock([c7, c8]),
        ],
      ),
    );
    asked = [];
    clock = ServerClock()..learn(now, trip: Duration.zero);
  });

  /// Each one is a visit of its own.
  Widget screenOf({String eventId = 'event-1'}) {
    viewModel = EventTicketsViewModel(
      eventId: eventId,
      tickets: tickets,
      clock: clock,
    );
    addTearDown(viewModel.dispose);
    return EventTicketsScreen(
      key: ObjectKey(viewModel),
      viewModel: viewModel,
      onClose: () => asked.add('close'),
      onLight: () => asked.add('light'),
      onDim: () => asked.add('dim'),
    );
  }

  group('for everyone:', () {
    testForEveryone('two tickets', screenOf);
    testForEveryone('a single one, used', () {
      tickets.wallet = Wallet(
        events: [
          rock([used]),
        ],
      );
      return screenOf();
    });
    testForEveryone('of an event that is over', () {
      clock.learn(DateTime(2027, 1, 18), trip: Duration.zero);
      return screenOf();
    });
    testForEveryone('none on this phone', () => screenOf(eventId: 'event-9'));
  });

  Widget phoneWith(
    List<Ticket> tickets, {
    Size size = const Size(393, 768),
    DateTime? at,
  }) => MediaQuery(
    data: MediaQueryData(size: size),
    child: OpenTickets(event: rock(tickets), now: at ?? now, onClose: () {}),
  );

  await goldenTest(
    'the open ticket of the drawings',
    fileName: 'open_ticket',
    builder: () => onBothPhones(width: 393, height: 768, {
      'the first of two': phoneWith([c7, c8]),
      'a half, with the friend already in': phoneWith([used, c8]),
      'used': phoneWith([used]),
      'of an event that is over': phoneWith([c7], at: DateTime(2027, 1, 18)),
    }),
  );

  await goldenTest(
    'on a short phone the seat gives its room to the code',
    fileName: 'open_ticket_short',
    builder: () => onBothPhones(width: 360, height: 592, {
      for (final (name, tickets) in [
        ('the first of two', [c7, c8]),
        ('used', [used]),
      ])
        name: phoneWith(size: const Size(360, 592), tickets),
    }),
  );

  const lyingDown = Size(740, 340);
  await goldenTest(
    'the code goes beside the seat when the phone lies down',
    fileName: 'open_ticket_lying_down',
    builder: () =>
        onBothPhones(width: lyingDown.width, height: lyingDown.height, {
          'the first of two': phoneWith(size: lyingDown, [c7, c8]),
          'used': phoneWith(size: lyingDown, [used]),
        }),
  );

  group('the code', () {
    // The camera at the gate has to come so near that the paper fills most of
    // what it sees. With half of this it would not even focus.
    for (final (phone, size, bars, width) in const [
      ('the smallest phone', Size(360, 640), FakeViewPadding(bottom: 48), 256),
      ('an iPhone SE', Size(375, 667), FakeViewPadding.zero, 343),
      ('a common phone', Size(360, 800), FakeViewPadding(bottom: 24), 328),
    ]) {
      testWidgets('is large on $phone, with nothing to scroll', (tester) async {
        tester.view.padding = FakeViewPadding(top: 24, bottom: bars.bottom);
        for (final count in [1, 2]) {
          tickets.wallet = Wallet(
            events: [
              rock([c7, c8].sublist(2 - count)),
            ],
          );
          await pumpScreen(tester, screenOf(), size: size);

          final code = tester.getRect(find.byType(QrDrawing));
          expect(code.shortestSide, greaterThanOrEqualTo(width));
          expect(code.bottom, lessThan(size.height - bars.bottom));
        }
      });
    }

    testWidgets('is the one of the ticket on the page', (tester) async {
      await pumpScreen(tester, screenOf());
      expect(codeInSight(tester), codeOf('C7'));

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(codeInSight(tester), codeOf('C8'));
    });

    testWidgets('is still there after the entry', (tester) async {
      tickets.wallet = Wallet(
        events: [
          rock([used]),
        ],
      );
      await pumpScreen(tester, screenOf());

      expect(find.text('ENTROU ÀS 20:14'), findsOneWidget);
      expect(codeInSight(tester), codeOf('C7'));
    });
  });

  group('from one ticket to another:', () {
    testWidgets('a touch goes to the next one, and round', (tester) async {
      await pumpScreen(tester, screenOf());
      expect(find.text('1 de 2'), findsOneWidget);

      await tester.tap(find.text('1 de 2'));
      await tester.pumpAndSettle();
      expect(codeInSight(tester), codeOf('C8'));

      await tester.tap(find.text('2 de 2'));
      await tester.pumpAndSettle();
      expect(codeInSight(tester), codeOf('C7'));
    });

    testWidgets('a screen reader hears which one came', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, screenOf());
      expect(
        tester.getSemantics(find.byType(TicketPosition)),
        isSemantics(
          label: 'Ingresso 1 de 2',
          hint: 'Passar para o próximo',
          isButton: true,
          hasTapAction: true,
          isLiveRegion: false,
        ),
      );

      await tester.tap(find.text('1 de 2'));
      await tester.pump();
      await tester.pump(AppMotion.page);
      expect(
        tester.getSemantics(find.byType(TicketPosition)),
        isSemantics(label: 'Ingresso 2 de 2', isLiveRegion: true),
      );
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    testWidgets('with a single one there is nowhere to go', (tester) async {
      tickets.wallet = Wallet(
        events: [
          rock([c7]),
        ],
      );
      await pumpScreen(tester, screenOf());

      expect(find.byType(TicketPosition), findsNothing);
      expect(find.byType(PageDots), findsNothing);
    });

    testWidgets('opens on the first one that nobody used', (tester) async {
      tickets.wallet = Wallet(
        events: [
          rock([used, c8]),
        ],
      );
      await pumpScreen(tester, screenOf());
      expect(codeInSight(tester), codeOf('C8'));

      // With all of them used, on the first.
      tickets.wallet = Wallet(
        events: [
          rock([used, aTicket('C8', usedAt: arrived)]),
        ],
      );
      await pumpScreen(tester, screenOf());
      expect(codeInSight(tester), codeOf('C7'));
    });

    testWidgets('stays on the page when somebody goes in', (tester) async {
      await pumpScreen(tester, screenOf());
      await tester.tap(find.text('1 de 2'));
      await tester.pumpAndSettle();

      tickets.next = Wallet(
        events: [
          rock([used, c8]),
        ],
      );
      await tester.runAsync(tickets.refresh);
      await tester.pumpAndSettle();

      expect(codeInSight(tester), codeOf('C8'));
    });
  });

  group('says', () {
    String seatOf(WidgetTester tester) =>
        tester.getSemantics(find.byType(TicketSeat)).label;

    testWidgets('where to sit, and what it is worth', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, screenOf());

      expect(
        seatOf(tester),
        'Cadeira Inferior, fileira C, assento 7, inteira, válido',
      );
      expect(find.text('Hoje, 21:00, Arena Recife'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('that a half needs a document, until the entry', (
      tester,
    ) async {
      final document = find.textContaining('Leve o documento da meia-entrada.');
      tickets.wallet = Wallet(
        events: [
          rock([c8]),
        ],
      );
      await pumpScreen(tester, screenOf());
      expect(document, findsOneWidget);

      tickets.wallet = Wallet(
        events: [
          rock([aTicket('C8', type: .half, usedAt: arrived)]),
        ],
      );
      await pumpScreen(tester, screenOf());
      expect(document, findsNothing);
    });

    testWidgets('nothing about what this version does not know', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tickets.wallet = Wallet(
        events: [
          rock([c7.copyWith(type: .unknown, status: .unknown)]),
        ],
      );
      await pumpScreen(tester, screenOf());

      expect(seatOf(tester), 'Cadeira Inferior, fileira C, assento 7');
      expect(find.byType(StatusBadge), findsNothing);
      semantics.dispose();
    });

    testWidgets('that the event is over, and never that it is valid', (
      tester,
    ) async {
      clock.learn(DateTime(2027, 1, 18), trip: Duration.zero);
      await pumpScreen(tester, screenOf());

      expect(find.text('JÁ PASSOU'), findsOneWidget);
      expect(find.text('VÁLIDO'), findsNothing);
    });
  });

  group('the light of the screen', () {
    testWidgets('goes up with the ticket, and back when it closes', (
      tester,
    ) async {
      await pumpScreen(tester, screenOf());
      expect(asked, ['light']);

      await tester.tap(find.byTooltip('Fechar'));
      expect(asked, ['light', 'close']);

      await tester.pumpWidget(const SizedBox());
      expect(asked, ['light', 'close', 'dim']);
    });

    testWidgets('stays up from one ticket to another', (tester) async {
      await pumpScreen(tester, screenOf());
      await tester.tap(find.text('1 de 2'));
      await tester.pumpAndSettle();

      expect(asked, ['light']);
    });

    testWidgets('is left alone for what is over, or is not here', (
      tester,
    ) async {
      await pumpScreen(tester, screenOf(eventId: 'event-9'));
      expect(asked, isEmpty);

      clock.learn(DateTime(2027, 1, 18), trip: Duration.zero);
      await pumpScreen(tester, screenOf());
      expect(asked, isEmpty);
    });
  });

  testWidgets('the bars of the system are white, over the poster', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf());

    final bars = SystemChrome.latestStyle;
    expect(bars?.statusBarIconBrightness, Brightness.light);
    expect(bars?.systemNavigationBarIconBrightness, Brightness.light);
  });

  testWidgets('without the ticket, says so and shows the way', (tester) async {
    await pumpScreen(tester, screenOf(eventId: 'event-9'));

    expect(
      find.text('Neste aparelho não há ingressos para esse evento.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ver ingressos'));
    expect(asked, ['close']);
  });
}

String codeInSight(WidgetTester tester) =>
    tester.widget<QrDrawing>(find.byType(QrDrawing)).data;
