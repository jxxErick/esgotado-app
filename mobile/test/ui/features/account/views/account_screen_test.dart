import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/session.dart';
import 'package:soldout/domain/models/sign_in_page.dart';
import 'package:soldout/domain/models/wallet.dart';
import 'package:soldout/domain/use_cases/sign_out_use_case.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/switch_row.dart';
import 'package:soldout/ui/features/account/view_models/account_view_model.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/account/views/demo_note.dart';
import 'package:soldout/ui/features/account/views/demo_switches.dart';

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
import '../../../for_everyone.dart';

void main() {
  final starts = DateTime.utc(2027, 1, 17);
  late FakeSessionRepository sessions;
  late FakePendingRepository pending;
  late FakeTicketRepository tickets;
  late FakeSettingsRepository settings;
  late FakeNoticeRepository notices;
  late List<String> asked;

  setUp(() {
    sessions = FakeSessionRepository();
    pending = FakePendingRepository();
    tickets = FakeTicketRepository();
    settings = FakeSettingsRepository();
    notices = FakeNoticeRepository();
    asked = [];
  });

  AccountScreen screenOf({
    Session? whoIsIn,
    ValueNotifier<bool>? demoInternet,
    ValueNotifier<bool>? demoCrowd,
    void Function(AccountViewModel viewModel)? after,
  }) {
    sessions.session.value = whoIsIn;
    final clock = ServerClock()..learn(starts, trip: Duration.zero);
    final viewModel = AccountViewModel(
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
    addTearDown(viewModel.dispose);
    after?.call(viewModel);
    return AccountScreen(
      viewModel: viewModel,
      demo: demoInternet == null
          ? null
          : DemoSwitches(
              internet: demoInternet,
              crowd: demoCrowd ?? ValueNotifier(false),
              onHurryLines: () => asked.add('hurry'),
              onChangePerson: () => asked.add('change'),
            ),
      version: '0.1.0',
      onSeeOrders: () => asked.add('orders'),
      onSeeLicenses: () => asked.add('licenses'),
    );
  }

  group('for everyone:', () {
    testForEveryone('with nobody in', screenOf);
    testForEveryone(
      'with nobody in the demo',
      () => screenOf(demoInternet: ValueNotifier(true)),
    );
    testForEveryone(
      'in the demo with no internet',
      () => screenOf(demoInternet: ValueNotifier(false)),
    );
    testForEveryone(
      'in the demo with a crowd',
      () => screenOf(
        demoInternet: ValueNotifier(true),
        demoCrowd: ValueNotifier(true),
      ),
    );
    testForEveryone('in a line of the demo', () {
      pending.items = [somePendingPlace(somePlace())];
      return screenOf(
        whoIsIn: FakeSessionRepository.ana,
        demoInternet: ValueNotifier(true),
      );
    });
    testForEveryone(
      'with whoever works at the gate of the demo',
      () => screenOf(
        whoIsIn: FakeSessionRepository.paula,
        demoInternet: ValueNotifier(true),
      ),
    );
    testForEveryone(
      'with somebody in',
      () => screenOf(whoIsIn: FakeSessionRepository.ana),
    );
    testForEveryone('with a Pix to pay', () {
      pending.items = [somePending()];
      return screenOf(whoIsIn: FakeSessionRepository.ana);
    });
    for (final (name, allows) in const <(String, NoticeAccess)>[
      ('with the notices blocked', .denied),
      ('with a notice that may be late', .late),
    ]) {
      testForEveryone(name, () {
        settings.notices[.turn] = true;
        notices.allows = allows;
        return screenOf(whoIsIn: FakeSessionRepository.ana);
      });
    }
    testForEveryone(
      'with a long name, in the demo',
      () => screenOf(
        demoInternet: ValueNotifier(true),
        whoIsIn: const Session(
          name: 'Maria Aparecida dos Santos Albuquerque Cavalcanti',
          email: 'maria.aparecida.dos.santos.albuquerque@example.com',
        ),
      ),
    );
    testForEveryone('at the page of the login', isMoving: true, () {
      sessions.delay = Completer<void>().future;
      return screenOf(after: (it) => unawaited(it.signIn.execute(.signIn)));
    });
    for (final failure in const <Failure>[OfflineFailure(), SignInFailure()]) {
      testForEveryone('after ${failure.runtimeType}', () {
        sessions.answer = Failed(failure);
        return screenOf(after: (it) => unawaited(it.signIn.execute(.signIn)));
      });
    }
  });

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pumpAndSettle();
  }

  ActionButton buttonOf(WidgetTester tester, String label) => tester
      .widgetList<ActionButton>(find.byType(ActionButton))
      .firstWhere((button) => button.label == label);

  for (final (label, page) in [
    ('Entrar', SignInPage.signIn),
    ('Criar conta', SignInPage.createAccount),
  ]) {
    testWidgets('"$label" brings the person in', (tester) async {
      await pumpScreen(tester, screenOf());
      expect(find.bySemanticsLabel('Conta'), findsOneWidget);

      await touch(tester, label);

      expect(sessions.opened, [page]);
      expect(find.bySemanticsLabel('Ana Souza'), findsOneWidget);
      expect(find.text('ana@example.com'), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);
    });
  }

  testWidgets('while the page is open, there is no other door', (tester) async {
    await pumpScreen(tester, screenOf());
    final page = Completer<void>();
    sessions.delay = page.future;

    await tester.tap(find.text('Entrar'));
    await tester.pump();

    expect(find.text('Entrando…'), findsOneWidget);
    expect(buttonOf(tester, 'Criar conta').onPressed, isNull);
    page.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('giving up is no reason for a complaint', (tester) async {
    sessions.answer = const Ok(false);
    await pumpScreen(tester, screenOf());

    await touch(tester, 'Entrar');

    expect(buttonOf(tester, 'Entrar').onPressed, isNotNull);
    expect(find.textContaining('Não deu'), findsNothing);
  });

  testWidgets('says why it did not work, and lets try again', (tester) async {
    sessions.answer = const Failed(SignInFailure());
    await pumpScreen(tester, screenOf());

    await touch(tester, 'Entrar');
    expect(find.text('Não deu para entrar'), findsOneWidget);

    sessions.answer = const Ok(true);
    await touch(tester, 'Entrar');
    expect(find.bySemanticsLabel('Ana Souza'), findsOneWidget);
    expect(find.text('Não deu para entrar'), findsNothing);
  });

  testWidgets('signing out says that it is done', (tester) async {
    await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));

    await tester.tap(find.text('Sair deste aparelho'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Você saiu da conta neste aparelho.'), findsOneWidget);
    expect(find.text('ana@example.com'), findsNothing);
    expect(buttonOf(tester, 'Entrar').onPressed, isNotNull);
    await tester.pumpAndSettle();
  });

  group('with tickets on the phone', () {
    Future<void> leave(WidgetTester tester, {int count = 2}) async {
      tickets.wallet = Wallet(
        events: [
          someTickets(
            startsAt: starts,
            tickets: [aTicket('C7'), aTicket('C8')].take(count).toList(),
          ),
        ],
      );
      await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));
      await touch(tester, 'Sair deste aparelho');
    }

    testWidgets('asks before erasing them', (tester) async {
      await leave(tester);
      expect(find.text('Sair deste aparelho?'), findsOneWidget);
      expect(
        find.textContaining('Os 2 ingressos guardados saem daqui também.'),
        findsOneWidget,
      );

      await touch(tester, 'Ficar');
      expect(find.text('ana@example.com'), findsOneWidget);
      expect(tickets.wallet.events, hasLength(1));

      await touch(tester, 'Sair deste aparelho');
      await touch(tester, 'Sair');
      expect(find.text('ana@example.com'), findsNothing);
      expect(tickets.wallet.events, isEmpty);
    });

    testWidgets('speaks of a single one in the singular', (tester) async {
      await leave(tester, count: 1);

      expect(
        find.textContaining('O ingresso guardado sai daqui também.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('an account with no e-mail has no empty line', (tester) async {
    await pumpScreen(tester, screenOf(whoIsIn: const Session(name: 'ana')));

    expect(find.bySemanticsLabel('ana'), findsOneWidget);
    expect(find.text(''), findsNothing);
  });

  testWidgets('the way out is down there, far from the rest', (tester) async {
    await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));

    final list = tester.getRect(find.text('Licenças'));
    final wayOut = tester.getRect(find.byType(ActionButton));

    expect(wayOut.top - list.bottom, greaterThan(AppSpacing.xxl));
    expect(wayOut.bottom, greaterThan(500));
  });

  group('the notices', () {
    Switch switchOf(WidgetTester tester, String label) => tester.widget(
      find.descendant(
        of: find.ancestor(
          of: find.text(label),
          matching: find.byType(SwitchRow),
        ),
        matching: find.byType(Switch),
      ),
    );
    const turn = 'A sua vez na fila';
    const day = 'O dia do evento';

    testWidgets('are of no use to who is not in', (tester) async {
      await pumpScreen(tester, screenOf());

      expect(find.byType(SwitchRow), findsNothing);
    });

    testWidgets('each has a switch', (tester) async {
      await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));

      expect(switchOf(tester, turn).value, isFalse);
      expect(switchOf(tester, day).value, isTrue);
    });

    testWidgets('go on and off with a touch', (tester) async {
      tickets.wallet = Wallet(
        events: [someTickets(startsAt: starts.add(const Duration(days: 7)))],
      );
      await pending.keep(somePendingPlace(somePlace()));
      await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));
      expect(notices.scheduled.keys.map((it) => it.kind), [
        NoticeKind.eventDay,
      ]);

      await touch(tester, turn);
      await touch(tester, day);

      expect(switchOf(tester, turn).value, isTrue);
      expect(switchOf(tester, day).value, isFalse);
      expect(notices.scheduled.keys.map((it) => it.kind), [NoticeKind.turn]);
    });

    testWidgets('that the phone blocks say so, and lead to the settings', (
      tester,
    ) async {
      const blocked = 'Os avisos estão bloqueados neste aparelho';
      notices.allows = .denied;
      await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));
      // Nobody asked for anything yet, so there is nothing to complain about.
      expect(find.text(blocked), findsNothing);

      await touch(tester, day);
      expect(find.text(blocked), findsOneWidget);
      expect(switchOf(tester, day).value, isFalse);

      await touch(tester, 'Abrir os ajustes');
      expect(notices.asked, ['to notify', 'for the settings']);

      notices.allows = .onTime;
      const <AppLifecycleState>[
        .inactive,
        .hidden,
        .inactive,
        .resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pumpAndSettle();
      expect(find.text(blocked), findsNothing);
      expect(switchOf(tester, day).value, isTrue);
    });

    testWidgets('the one of the turn asks to be on time too', (tester) async {
      notices
        ..allows = .late
        ..allowsAfterAlarms = .onTime;
      await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));

      await touch(tester, turn);
      await touch(tester, 'Deixar assim');
      expect(switchOf(tester, turn).value, isTrue);
      expect(find.textContaining('pode atrasar 1 hora'), findsOneWidget);

      await touch(tester, turn);
      await touch(tester, turn);
      await touch(tester, 'Abrir os ajustes');
      expect(notices.asked.last, 'to be on time');
      expect(find.textContaining('pode atrasar 1 hora'), findsNothing);
    });
  });

  testWidgets('leads to the orders, and says if one is not paid', (
    tester,
  ) async {
    await pumpScreen(tester, screenOf(whoIsIn: FakeSessionRepository.ana));
    expect(find.textContaining('esperando'), findsNothing);

    await pending.keep(somePending());
    await tester.pumpAndSettle();
    expect(find.text('1 esperando o Pix'), findsOneWidget);
    await touch(tester, 'Meus pedidos');

    expect(asked, ['orders']);
  });

  testWidgets('who is not in has no orders to see', (tester) async {
    await pumpScreen(tester, screenOf());

    expect(find.text('Meus pedidos'), findsNothing);
  });

  testWidgets('only the demo says that it is one', (tester) async {
    await pumpScreen(tester, screenOf(demoInternet: ValueNotifier(true)));
    expect(find.byType(DemoNote), findsOneWidget);
    expect(find.textContaining('cliente de exemplo'), findsOneWidget);

    await pumpScreen(tester, screenOf());
    expect(find.byType(DemoNote), findsNothing);
    expect(find.textContaining('A conta é a mesma do site'), findsOneWidget);
  });

  testWidgets('the demo loses its internet, and gets it back', (tester) async {
    final internet = ValueNotifier(true);
    await pumpScreen(tester, screenOf(demoInternet: internet));

    // The words change far from the finger, so the reader has to say them.
    void expectWords(String words, {required bool areSaid}) => expect(
      tester.getSemantics(find.textContaining(words)),
      isSemantics(isLiveRegion: areSaid),
      reason: words,
    );
    expectWords('são de mentira', areSaid: false);

    await touch(tester, 'Cortar a internet');
    expect(internet.value, isFalse);
    expectWords('Agora ela está sem internet', areSaid: true);

    await touch(tester, 'Ligar a internet');
    expect(internet.value, isTrue);
    expectWords('são de mentira', areSaid: true);
  });

  testWidgets('a crowd comes to the demo, and goes away', (tester) async {
    final internet = ValueNotifier(true);
    final crowd = ValueNotifier(false);
    await pumpScreen(
      tester,
      screenOf(demoInternet: internet, demoCrowd: crowd),
    );

    await touch(tester, 'Chamar uma multidão');
    expect(crowd.value, isTrue);
    expect(
      tester.getSemantics(find.textContaining('uma multidão comprando')),
      isSemantics(isLiveRegion: true),
    );

    // It could not buy either.
    internet.value = false;
    await tester.pumpAndSettle();
    expect(find.textContaining('multidão'), findsNothing);
    internet.value = true;
    await tester.pumpAndSettle();

    await touch(tester, 'Dispensar a multidão');
    expect(crowd.value, isFalse);

    // Who is at the gate has nothing to buy.
    sessions.session.value = FakeSessionRepository.paula;
    await tester.pumpAndSettle();
    expect(find.text('Chamar uma multidão'), findsNothing);
  });

  testWidgets('a line of the demo may go faster, while there is one', (
    tester,
  ) async {
    final internet = ValueNotifier(true);
    await pumpScreen(
      tester,
      screenOf(demoInternet: internet, whoIsIn: FakeSessionRepository.ana),
    );
    expect(find.text('Acelerar a fila'), findsNothing);

    await pending.keep(somePendingPlace(somePlace()));
    await tester.pumpAndSettle();
    await touch(tester, 'Acelerar a fila');
    expect(asked, ['hurry']);

    // It would change nothing that the person can see.
    await touch(tester, 'Cortar a internet');
    expect(find.text('Acelerar a fila'), findsNothing);
    internet.value = true;
    await pending.keep(somePendingPass(somePass()));
    await tester.pumpAndSettle();
    expect(find.text('Acelerar a fila'), findsNothing);
  });

  testWidgets('the demo may be seen from both sides of the gate', (
    tester,
  ) async {
    final internet = ValueNotifier(true);
    await pumpScreen(tester, screenOf(demoInternet: internet));
    await touch(tester, 'Trabalhar na portaria');
    expect(asked, ['change']);

    sessions.session.value = FakeSessionRepository.paula;
    await tester.pumpAndSettle();
    expect(find.text('Trabalhar na portaria'), findsNothing);
    await touch(tester, 'Voltar a comprar');
    expect(asked, ['change', 'change']);

    // Nobody comes in without it.
    internet.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Voltar a comprar'), findsNothing);
  });

  testWidgets('tells the version, and leads to the licenses', (tester) async {
    await pumpScreen(tester, screenOf());
    expect(
      tester.getSemantics(find.text('Versão')),
      isSemantics(label: 'Versão\n0.1.0', isButton: false),
    );

    final row = find.text('Licenças');
    expect(
      tester.getSemantics(row),
      isSemantics(label: 'Licenças', isButton: true, hasTapAction: true),
    );
    await tester.tap(row);

    expect(asked, ['licenses']);
  });
}
