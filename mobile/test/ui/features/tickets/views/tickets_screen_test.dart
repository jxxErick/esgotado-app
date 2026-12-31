import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_state.dart';
import 'package:soldout/ui/features/tickets/view_models/tickets_view_model.dart';
import 'package:soldout/ui/features/tickets/views/next_event_poster.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';
import 'package:soldout/ui/features/tickets/views/wallet_list.dart';
import 'package:soldout/ui/features/tickets/views/wallet_ticket.dart';

import '../../../../fakes/event_reminder.dart';
import '../../../../fakes/fake_notice_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/some_tickets.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  // In the hour of the phone, wherever this test runs.
  final now = DateTime(2027, 1, 16, 19, 38);
  final arrived = DateTime(2027, 1, 16, 19, 14);
  final updatedAt = DateTime(2027, 1, 16, 18, 2);

  final rock = someTickets(startsAt: DateTime(2027, 1, 16, 21));
  final comedy = someTickets(
    eventId: 'event-2',
    title: 'Riso Solto',
    venueName: 'Teatro da Esquina',
    startsAt: DateTime(2027, 1, 29, 20, 30),
    tickets: [aTicket('C7')],
  );
  final longNamed = someTickets(
    eventId: 'event-3',
    title: 'Encontro Nacional de Contadores de Histórias do Sertão',
    venueName: 'Centro de Convenções Governador Paulo Guerra',
    city: 'São José do Vale do Rio Preto',
    startsAt: DateTime(2027, 2, 6, 9),
  );
  final past = [
    someTickets(
      eventId: 'event-8',
      title: 'Viola e Luar',
      startsAt: DateTime(2025, 6, 24, 20),
    ),
    someTickets(
      eventId: 'event-9',
      title: 'Forró do Sertão',
      startsAt: DateTime(2026, 12, 19, 22),
      tickets: [aTicket('A1', usedAt: DateTime(2026, 12, 19, 21, 40))],
    ),
  ];
  final all = Wallet(
    events: [...past, rock, comedy, longNamed],
    updatedAt: updatedAt,
  );

  EventTickets usedOf(EventTickets event, {bool isAll = true}) =>
      event.copyWith(
        tickets: [
          for (final (index, ticket) in event.tickets.indexed)
            if (isAll || index == 0)
              ticket.copyWith(status: .used, usedAt: arrived)
            else
              ticket,
        ],
      );

  late FakeTicketRepository tickets;
  late FakeSessionRepository sessions;
  late FakeNoticeRepository notices;
  late List<String> asked;

  setUp(() {
    tickets = FakeTicketRepository(wallet: all);
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    notices = FakeNoticeRepository();
    asked = [];
  });

  Widget screenOf() {
    final clock = ServerClock()..learn(now, trip: Duration.zero);
    final viewModel = TicketsViewModel(
      tickets: tickets,
      sessions: sessions,
      remindOfEvents: eventReminder(
        tickets: tickets,
        notices: notices,
        clock: clock,
      ),
      clock: clock,
    );
    addTearDown(viewModel.dispose);
    return TicketsScreen(
      viewModel: viewModel,
      onOpen: (event) => asked.add(event.title),
      onSeeEvents: () => asked.add('events'),
    );
  }

  Future<void> show(WidgetTester tester) => pumpScreen(tester, screenOf());

  Future<void> pull(WidgetTester tester) async {
    await tester.fling(find.text('INGRESSOS'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
  }

  group('for everyone:', () {
    testForEveryone('tickets for several events', screenOf);
    testForEveryone('somebody already in', () {
      tickets.wallet = Wallet(
        events: [usedOf(rock, isAll: false), usedOf(comedy)],
        updatedAt: updatedAt,
      );
      return screenOf();
    });
    testForEveryone('everybody already in', () {
      tickets.wallet = Wallet(events: [usedOf(rock)], updatedAt: updatedAt);
      return screenOf();
    });
    testForEveryone('a reminder to offer', () {
      notices.allows = .denied;
      tickets.wallet = Wallet(events: [comedy], updatedAt: updatedAt);
      return screenOf();
    });
    testForEveryone('only what is over', () {
      tickets.wallet = Wallet(events: past, updatedAt: updatedAt);
      return screenOf();
    });
    testForEveryone('no ticket', () {
      tickets.wallet = Wallet(updatedAt: updatedAt);
      return screenOf();
    });
    testForEveryone('the first answer on its way', isMoving: true, () {
      tickets
        ..wallet = const Wallet()
        ..delay = Completer<void>().future;
      return screenOf();
    });
    testForEveryone('no internet for the first answer', () {
      tickets
        ..wallet = const Wallet()
        ..failure = const OfflineFailure();
      return screenOf();
    });
    testForEveryone('nobody in', () {
      tickets.wallet = const Wallet();
      sessions.session.value = null;
      return screenOf();
    });
    testForEveryone('a login that ended by itself', () {
      sessions.session.value = null;
      return screenOf();
    });
  });

  Widget listOf(List<EventTickets> events, {NoticeStatus? reminder}) =>
      WalletList(
        state: TicketsState(
          now: now,
          isIn: true,
          wallet: Wallet(events: events, updatedAt: updatedAt),
          reminder: reminder,
        ),
        onOpen: (_) {},
        onSeeEvents: () {},
        onReminder: (_) {},
      );

  await goldenTest(
    'the wallet of the drawings',
    fileName: 'wallet_list',
    builder: () => onBothPhones(height: 760, {
      'on the day': listOf([...past, rock, comedy]),
      'somebody is in': listOf([usedOf(rock, isAll: false), usedOf(comedy)]),
      'everybody is in': listOf([usedOf(rock), usedOf(longNamed)]),
    }),
  );

  await goldenTest(
    'with little to show',
    fileName: 'wallet_list_short',
    builder: () => onBothPhones(height: 400, {
      'before the day': listOf([longNamed]),
      'nothing ahead': listOf(past),
    }),
  );

  await goldenTest(
    'with a reminder to offer',
    fileName: 'wallet_list_reminder',
    builder: () => onBothPhones(height: 700, {
      'before the day': listOf([comedy], reminder: .unasked),
    }),
  );

  group('the reminder', () {
    const offer = 'Quer um lembrete no dia?';
    setUp(() {
      notices.allows = .denied;
      tickets.wallet = Wallet(events: [comedy], updatedAt: updatedAt);
    });

    Future<void> answer(WidgetTester tester, String words) async {
      await show(tester);
      await tester.scrollUntilVisible(find.text(words), 100);
      await tester.pumpAndSettle();
      await tester.tap(find.text(words));
      await tester.pumpAndSettle();
    }

    testWidgets('is offered once, and a yes is enough', (tester) async {
      notices.allowsAfterAsking = .onTime;

      await answer(tester, 'Quero');

      expect(
        find.text('Combinado: o celular avisa 3 horas antes.'),
        findsOneWidget,
      );
      expect(find.text(offer), findsNothing);
      expect(notices.scheduled.values, [comedy.reminder]);
    });

    testWidgets('to a no, says where it can be changed', (tester) async {
      await answer(tester, 'Não precisa');

      expect(
        find.text('Se mudar de ideia, é só ligar o aviso na Conta.'),
        findsOneWidget,
      );
      expect(find.text(offer), findsNothing);
      expect(notices.asked, isEmpty);
    });

    testWidgets('does not promise what the phone will not do', (tester) async {
      await answer(tester, 'Quero');

      expect(notices.asked, ['to notify']);
      expect(
        find.text(
          'Os avisos estão bloqueados neste celular. Dá para liberar pela '
          'Conta.',
        ),
        findsOneWidget,
      );
      expect(find.text(offer), findsNothing);
    });

    testWidgets('is not offered to who has it already', (tester) async {
      notices.allows = .onTime;
      await show(tester);

      expect(find.text(offer, skipOffstage: false), findsNothing);
    });
  });

  testWidgets('says the hour of what the phone has', (tester) async {
    await show(tester);

    expect(
      find.text('Guardados neste aparelho. Atualizado hoje às 18:02.'),
      findsOneWidget,
    );
  });

  testWidgets('the next event is the poster, and opens with a touch', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester);

    expect(
      tester.getSemantics(find.byType(NextEventPoster)),
      isSemantics(
        label:
            'Noite do Rock, Hoje, às 21:00, Arena Recife, Recife, 2 ingressos',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Abrir'));
    expect(asked, ['Noite do Rock']);
    semantics.dispose();
  });

  testWidgets('the ones after it are in the list', (tester) async {
    await show(tester);

    await tester.scrollUntilVisible(find.text('RISO SOLTO'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('RISO SOLTO'));

    expect(find.byType(NextEventPoster), findsOneWidget);
    expect(find.byType(WalletTicket), findsNWidgets(2));
    expect(asked, ['Riso Solto']);
  });

  testWidgets('what is over is folded, the latest first', (tester) async {
    await show(tester);
    expect(find.text('Forró do Sertão'), findsNothing);

    await tester.scrollUntilVisible(find.text('Já passaram'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Já passaram'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Viola e Luar'), 200);
    await tester.pumpAndSettle();

    expect(
      [
        for (final row in tester.widgetList<ListRow>(find.byType(ListRow)))
          row.label,
      ],
      ['Já passaram', 'Forró do Sertão', 'Viola e Luar'],
    );
    await tester.tap(find.text('Viola e Luar'));
    expect(asked, ['Viola e Luar']);
  });

  testWidgets('without internet it is the same, with no warning', (
    tester,
  ) async {
    tickets.failure = const OfflineFailure();
    await show(tester);

    expect(find.byType(NextEventPoster), findsOneWidget);
    expect(find.textContaining('Sem internet'), findsNothing);
  });

  testWidgets('who pulls it without internet is told', (tester) async {
    await show(tester);
    tickets.failure = const OfflineFailure();

    await pull(tester);

    expect(
      find.text('Sem internet. Os ingressos guardados continuam valendo.'),
      findsOneWidget,
    );
    expect(find.byType(NextEventPoster), findsOneWidget);
  });

  testWidgets('a pull brings what is new', (tester) async {
    await show(tester);
    final before = tickets.questions;
    tickets.next = Wallet(events: [comedy], updatedAt: now);

    await pull(tester);

    expect(tickets.questions, before + 1);
    expect(
      find.text('Guardados neste aparelho. Atualizado hoje às 19:38.'),
      findsOneWidget,
    );
  });

  testWidgets('with no ticket, leads to the events', (tester) async {
    tickets.wallet = Wallet(updatedAt: updatedAt);
    await show(tester);

    await tester.tap(find.text('Ver eventos'));

    expect(asked, ['events']);
  });

  testWidgets('without the first answer, does not say that there are none', (
    tester,
  ) async {
    tickets
      ..wallet = const Wallet()
      ..next = all
      ..failure = const OfflineFailure();
    await show(tester);
    expect(find.textContaining('ainda não tem ingressos'), findsNothing);

    tickets.failure = null;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();

    expect(find.byType(NextEventPoster), findsOneWidget);
  });

  group('with nobody in', () {
    setUp(() => sessions.session.value = null);

    testWidgets('and no ticket, asks for the login', (tester) async {
      tickets
        ..wallet = const Wallet()
        ..next = all;
      await show(tester);
      expect(find.text('Entre para ver seus ingressos.'), findsOneWidget);

      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.byType(NextEventPoster), findsOneWidget);
    });

    testWidgets('the tickets are still there, for who is at the door', (
      tester,
    ) async {
      await show(tester);

      expect(find.text('Seu login terminou'), findsOneWidget);
      expect(find.byType(NextEventPoster), findsOneWidget);

      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Seu login terminou'), findsNothing);
    });

    testWidgets('a login that does not work is told', (tester) async {
      sessions.answer = const Failed(OfflineFailure());
      await show(tester);

      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Sem internet. Confira a conexão e tente de novo.'),
        findsOneWidget,
      );
      expect(find.byType(NextEventPoster), findsOneWidget);
    });
  });
}
