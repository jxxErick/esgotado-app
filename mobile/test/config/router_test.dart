import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:soldout/app.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/dependencies.dart';
import 'package:soldout/config/router.dart';
import 'package:soldout/data/services/database/app_database.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:soldout/data/services/screen_service.dart';
import 'package:soldout/data/services/share_service.dart';
import 'package:soldout/demo/demo_bank_page.dart';
import 'package:soldout/demo/demo_events.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login.dart';
import 'package:soldout/demo/demo_login_page_service.dart';
import 'package:soldout/demo/demo_sample.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/account/views/demo_note.dart';
import 'package:soldout/ui/features/checkout/views/checkout_screen.dart';
import 'package:soldout/ui/features/events/views/event_screen.dart';
import 'package:soldout/ui/features/events/views/event_ticket.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';
import 'package:soldout/ui/features/gate/views/check_in_screen.dart';
import 'package:soldout/ui/features/gate/views/gate_screen.dart';
import 'package:soldout/ui/features/gate/views/qr_camera.dart';
import 'package:soldout/ui/features/orders/views/order_screen.dart';
import 'package:soldout/ui/features/orders/views/orders_screen.dart';
import 'package:soldout/ui/features/orders/views/pix_on_other_phone.dart';
import 'package:soldout/ui/features/seats/views/seat_number.dart';
import 'package:soldout/ui/features/seats/views/seats_screen.dart';
import 'package:soldout/ui/features/tickets/views/event_tickets_screen.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';
import 'package:soldout/ui/features/waiting_room/views/waiting_room_screen.dart';

import '../fakes/fake_notice_repository.dart';
import '../fakes/fake_phone.dart';
import '../fakes/fake_qr_camera.dart';
import 'real_time.dart';

void main() {
  const systems = TargetPlatformVariant({.android, .iOS});
  final rock = '/eventos/${demoEvents.first.id}';

  /// The first one of the demo with no line. It has a single sector.
  final sarau = '/eventos/${demoEvents[1].id}';
  final bought = demoEvents.singleWhere((event) => event.bought.isNotEmpty);
  late List<ShareParams> shared;
  late List<Uri> visited;
  late List<String> light;
  late bool hasBrowser;

  /// The last one that the app opened, and how it was.
  late FakeQrCamera camera;
  CameraProblem? cameraProblem;

  setUp(() {
    shared = [];
    visited = [];
    light = [];
    hasBrowser = true;
    cameraProblem = null;
  });

  /// What the phone does when somebody touches the icon, or a link.
  Future<GoRouter> open(
    WidgetTester tester, {
    String address = '/',
    AppConfig? config,
    http.Client? network,
    FakeNoticeRepository? notices,
    DemoLoginPageService? loginPage,
  }) async {
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    final about = config ?? AppConfig.demo();
    final phone = notices ?? FakeNoticeRepository();
    final router = buildRouter(
      about,
      notices: phone,
      openCamera: () => camera = FakeQrCamera(problem: cameraProblem),
    );
    addTearDown(router.dispose);
    final dependencies = await tester.runAsync(() async {
      await emptyPhone();
      return await buildDependencies(
        config: about,
        clock: ServerClock(),
        network: network ?? DemoHttpClient(),
        loginPage: loginPage ?? DemoLoginPageService(),
        // A query that closes later would outlive the test.
        database: AppDatabase(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        ),
        notices: phone,
      );
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ...?dependencies,
          Provider.value(
            value: ShareService(
              share: (what) async {
                shared.add(what);
                return ShareResult.unavailable;
              },
            ),
          ),
          Provider.value(
            value: ScreenService(
              brightness: ({required enable}) async =>
                  light.add(enable ? 'bright' : 'as it was'),
              wakelock: ({required enable}) async =>
                  light.add(enable ? 'awake' : 'may sleep'),
            ),
          ),
          Provider.value(
            value: LinkService(
              launch: (address, {mode = .platformDefault}) async {
                visited.add(address);
                return hasBrowser;
              },
            ),
          ),
        ],
        child: SoldoutApp(router: router, screenReader: const Stream.empty()),
      ),
    );
    await settleForReal(tester);
    return router;
  }

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await settleForReal(tester);
  }

  /// From wherever the person is, down to the end of the account.
  Future<void> signOut(WidgetTester tester, GoRouter router) async {
    router.go('/conta');
    await settleForReal(tester);
    await tester.scrollUntilVisible(
      find.text('Sair deste aparelho'),
      100,
      // The tabs come before it, on a wide screen.
      scrollable: find.byType(Scrollable).last,
    );
    await settleForReal(tester);
    await touch(tester, 'Sair deste aparelho');
    // There are the tickets of the demo too, and they are worth a question.
    await touch(tester, 'Sair');
  }

  testWidgets('opens on the events', (tester) async {
    await open(tester);

    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('each tab opens its screen', (tester) async {
    await open(tester);

    await touch(tester, 'Ingressos');
    expect(find.byType(TicketsScreen), findsOneWidget);
    await touch(tester, 'Conta');
    expect(find.byType(AccountScreen), findsOneWidget);
    await touch(tester, 'Eventos');
    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('a tab keeps the screen it was on', (tester) async {
    await open(tester, address: '/conta');
    await touch(tester, 'Licenças');
    expect(find.byType(LicensePage), findsOneWidget);

    await touch(tester, 'Eventos');
    expect(find.byType(LicensePage), findsNothing);

    await touch(tester, 'Conta');
    expect(find.byType(LicensePage), findsOneWidget);
  }, variant: systems);

  testWidgets('touching the open tab goes back to its first screen', (
    tester,
  ) async {
    await open(tester, address: '/conta/licencas');

    await touch(tester, 'Conta');

    expect(find.byType(LicensePage), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('a wallet with no ticket leads to the events', (tester) async {
    await open(tester, address: '/ingressos', network: _NothingBought());

    await touch(tester, 'Entrar');
    await touch(tester, 'Ver eventos');

    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('touching the open tab goes back to its start', (tester) async {
    await open(tester);
    final list = find.byType(CustomScrollView);
    final scrolls = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    double howFar() =>
        tester.state<ScrollableState>(scrolls.first).position.pixels;
    await tester.drag(list, const Offset(0, -900));
    await settleForReal(tester);
    expect(howFar(), greaterThan(0));

    await touch(tester, 'Eventos');

    expect(howFar(), 0);
  }, variant: systems);

  group('an event', () {
    testWidgets('opens over the tabs, and goes back to the list', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.bySemanticsLabel(RegExp('^Noite do Rock,')));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
      expect(find.text('Ingressos').hitTestable(), findsNothing);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsNothing);
      expect(find.byType(EventsScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('opens beside the list, on a tablet', (tester) async {
      addTearDown(tester.view.reset);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(1280, 800);
      final router = await open(tester);
      Future<void> touchTicket(String title) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^$title,')));
        await settleForReal(tester);
      }

      await touchTicket('Noite do Rock');
      expect(find.byType(EventsScreen), findsOneWidget);
      expect(find.byType(EventScreen), findsOneWidget);
      expect(find.text('Ingressos').hitTestable(), findsNothing);
      final list = tester.state(find.byType(EventsScreen));

      // Another one changes only the side of the event.
      await tester.enterText(find.byType(TextField), 'sarau');
      await tester.pump(const Duration(milliseconds: 300));
      await settleForReal(tester);
      await touchTicket('Sarau de Domingo');
      expect('${router.state.uri}', sarau);
      expect(tester.state(find.byType(EventsScreen)), list);

      // And what was searched for beside it is still there when it closes.
      await tester.tap(find.byTooltip('Fechar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsNothing);
      expect(find.text('Ingressos').hitTestable(), findsOneWidget);
      expect(find.text('sarau'), findsOneWidget);
      expect(find.byType(EventTicket), findsOneWidget);
    }, variant: systems);

    testWidgets('opens from a link, with the list behind it', (tester) async {
      await open(tester, address: rock);
      expect(find.byType(EventScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventsScreen), findsOneWidget);
    });

    testWidgets('another link opens another event over it', (tester) async {
      final router = await open(tester, address: rock);

      router.go('/eventos/${demoEvents[1].id}');
      await settleForReal(tester);

      expect(find.byType(EventScreen), findsOneWidget);
      expect(find.bySemanticsLabel(demoEvents[1].title), findsOneWidget);
    });

    testWidgets('an address with no event in it opens the list', (
      tester,
    ) async {
      await open(tester, address: '/eventos/%2e%2e%2fconta');

      expect(find.byType(EventScreen), findsNothing);
      expect(find.byType(EventsScreen), findsOneWidget);
    });

    testWidgets('that is gone leads to the others', (tester) async {
      await open(
        tester,
        address: '/eventos/00000000-0000-4000-8000-000000000000',
      );

      await touch(tester, 'Ver eventos');

      expect(find.byType(EventsScreen), findsOneWidget);
    });

    for (final (app, config, ending) in [
      (
        'the real app',
        AppConfig(site: 'https://esgotado.test'),
        'https://esgotado.test$rock',
      ),
      ('the demo', AppConfig.demo(), 'Arena Recife, Recife'),
    ]) {
      testWidgets('is shared from $app', (tester) async {
        await open(tester, address: rock, config: config);

        await tester.tap(find.byTooltip('Compartilhar'));

        expect(shared.single.subject, 'Noite do Rock');
        expect(shared.single.text, startsWith('Noite do Rock\n'));
        expect(shared.single.text, endsWith('\n$ending'));
      });
    }

    testWidgets('has its place on the map of the phone', (tester) async {
      await open(tester, address: rock);

      await touch(tester, 'Ver no mapa');

      expect(visited.single.queryParameters['q'], startsWith('Arena Recife, '));
    });
  });

  group('the line', () {
    /// Comes in from the event, with the login on the way.
    Future<GoRouter> join(
      WidgetTester tester, {
      AppConfig? config,
      http.Client? network,
      FakeNoticeRepository? notices,
    }) async {
      final router = await open(
        tester,
        address: rock,
        config: config,
        network: network,
        notices: notices,
      );
      await tester.tap(find.text('Entrar na fila'));
      await waitFor(tester, find.text('4.812º'));
      await settleForReal(tester);
      return router;
    }

    testWidgets('opens over the event, that leads back to it', (tester) async {
      await join(tester);
      expect(find.byType(WaitingRoomScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(WaitingRoomScreen), findsNothing);
      expect(find.byType(EventScreen), findsOneWidget);
      expect(find.text('Entrar na fila'), findsNothing);

      await touch(tester, 'Ver meu lugar');
      expect(find.text('4.812º'), findsOneWidget);
    }, variant: systems);

    testWidgets('is one touch away from any tab', (tester) async {
      final router = await join(tester);
      router.go('/ingressos');
      await settleForReal(tester);

      await touch(tester, 'Noite do Rock, na fila');

      expect(find.byType(WaitingRoomScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('gives no place to whoever only follows a link', (
      tester,
    ) async {
      final router = await open(tester, address: '/conta');
      await touch(tester, 'Entrar');

      router.go('$rock/fila');
      await settleForReal(tester);

      expect(find.text('Você não está na fila deste evento'), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
    });

    testWidgets('ends at the seats, with the event behind them', (
      tester,
    ) async {
      final network = _ShortLine();
      await join(tester, network: network);
      network.hasTurnCome = true;

      // As the server said, it is asked again in a second.
      await tester.pump(const Duration(seconds: 1));
      await waitFor(tester, find.byType(SeatsScreen));
      await settleForReal(tester);
      expect(find.byType(WaitingRoomScreen), findsNothing);
      expect(find.text('Seu passe vale por mais'), findsOneWidget);
      expect(
        find.text('Chegou a sua vez. Escolha seus assentos.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
      await touch(tester, 'Escolher assentos');
      expect(find.byType(SeatsScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('calls whoever is somewhere else', (tester) async {
      final network = _ShortLine();
      final router = await join(tester, network: network);
      router.go('/conta');
      await settleForReal(tester);
      network.hasTurnCome = true;

      await tester.pump(const Duration(seconds: 1));
      await waitFor(tester, find.text('Chegou a sua vez'));
      await touch(tester, 'Chegou a sua vez');

      expect(find.byType(SeatsScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
    });

    testWidgets('has the phone call the person, until they sign out', (
      tester,
    ) async {
      final notices = FakeNoticeRepository();
      final router = await join(tester, notices: notices);
      final turn = NoticeKey(kind: .turn, eventId: demoEvents.first.id);

      await touch(tester, 'Avise quando for a minha vez');
      expect(notices.scheduled.keys, contains(turn));
      expect(find.textContaining('Aviso ligado para as'), findsOneWidget);

      await signOut(tester, router);
      expect(notices.scheduled, isEmpty);
    });

    testWidgets('goes faster in the demo, and says so at once', (tester) async {
      final server = DemoHttpClient();
      final router = await join(
        tester,
        network: server,
        config: AppConfig.demo(hurryLines: server.hurryLines),
      );
      router.go('/conta');
      await settleForReal(tester);
      String turn() => tester
          .widget<Text>(find.textContaining('Sua vez por volta das'))
          .data!;
      final before = turn();

      await touch(tester, 'Acelerar a fila');

      expect(turn(), isNot(before));
    });
  });

  group('the seats', () {
    /// With no line either, and two sectors.
    final riso = demoEvents[2];

    testWidgets('open over the event, and go back to it', (tester) async {
      await open(tester, address: sarau);

      await touch(tester, 'Escolher assentos');
      expect(find.byType(SeatsScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(SeatsScreen), findsNothing);
      expect(find.byType(EventScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('open at the sector that was touched', (tester) async {
      await open(tester, address: '/eventos/${riso.id}');
      final sector = riso.venue.sectors.last.name;

      await tester.ensureVisible(find.text(sector));
      await touch(tester, sector);

      expect(find.text('$sector, ${const Money(4500).words}'), findsOneWidget);
    });

    testWidgets('open from a link, with the event behind them', (tester) async {
      await open(tester, address: '$sarau/assentos');
      expect(find.byType(SeatsScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(EventScreen), findsOneWidget);
    });

    testWidgets('of an event that is gone lead to the others', (tester) async {
      await open(
        tester,
        address: '/eventos/00000000-0000-4000-8000-000000000000/assentos',
      );

      await touch(tester, 'Ver eventos');

      expect(find.byType(EventsScreen), findsOneWidget);
    });
  });

  group('the payment', () {
    /// Takes the first free seat of the list, signs in on the way, and goes on
    /// to pay for it.
    Future<GoRouter> hold(
      WidgetTester tester, {
      AppConfig? config,
      http.Client? network,
    }) async {
      final router = await open(
        tester,
        address: '$sarau/assentos',
        config: config,
        network: network,
      );
      await touch(tester, 'Ver em lista');
      await tester.tap(find.byType(SeatNumber).first);
      await settleForReal(tester);
      await touch(tester, 'Reservar 1 assento');
      await touch(tester, 'Continuar o pagamento');
      expect(find.byType(CheckoutScreen), findsOneWidget);
      return router;
    }

    /// The bank takes a second to make the Pix.
    Future<GoRouter> order(
      WidgetTester tester, {
      AppConfig? config,
      http.Client? network,
    }) async {
      final router = await hold(tester, config: config, network: network);
      await tester.tap(find.text('Fechar pedido'));
      await waitFor(tester, find.byType(OrderScreen));
      await waitFor(tester, find.byType(PixOnOtherPhone));
      return router;
    }

    testWidgets('goes back to the map', (tester) async {
      await hold(tester);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);

      expect(find.byType(CheckoutScreen), findsNothing);
      expect(find.byType(SeatsScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('goes back there without the seats too', (tester) async {
      await hold(tester);
      await tester.scrollUntilVisible(
        find.text('Soltar o assento'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      // The list of an iPhone bounces before it stops.
      await settleForReal(tester);

      await touch(tester, 'Soltar o assento');
      await touch(tester, 'Soltar');

      expect(find.byType(CheckoutScreen), findsNothing);
      expect(find.byType(SeatsScreen), findsOneWidget);
      expect(find.textContaining('voltou à venda.'), findsOneWidget);
      expect(find.text('Continuar o pagamento'), findsNothing);
    }, variant: systems);

    testWidgets('leads to the order, with only the events behind it', (
      tester,
    ) async {
      await order(tester);
      expect(find.byType(CheckoutScreen), findsNothing);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);

      expect(find.byType(OrderScreen), findsNothing);
      expect(find.byType(EventsScreen), findsOneWidget);
      expect(find.text('Conta'), findsOneWidget);
    });

    testWidgets('is one touch away from the event, until it ends', (
      tester,
    ) async {
      final router = await hold(tester);
      router.go(sarau);
      await settleForReal(tester);

      await touch(tester, 'Continuar o pagamento');
      expect(find.byType(CheckoutScreen), findsOneWidget);

      await tester.tap(find.text('Fechar pedido'));
      await waitFor(tester, find.byType(PixOnOtherPhone));
      router.go(sarau);
      await settleForReal(tester);
      expect(find.textContaining('O Pix vence às'), findsOneWidget);

      await tester.tap(find.text('Continuar o pagamento'));
      await waitFor(tester, find.byType(PixOnOtherPhone));
      expect(find.byType(OrderScreen), findsOneWidget);
    });

    testWidgets('waits over the tabs for whoever leaves it', (tester) async {
      final router = await hold(tester);
      router.go('/conta');
      await settleForReal(tester);
      expect(find.text('1 assento guardado'), findsOneWidget);

      await touch(tester, '1 assento guardado');
      expect(find.byType(CheckoutScreen), findsOneWidget);
      await tester.tap(find.text('Fechar pedido'));
      await waitFor(tester, find.byType(PixOnOtherPhone));
      await tester.tap(find.byTooltip('Voltar'));
      await waitFor(tester, find.text('Pague o Pix'));
      await settleForReal(tester);
      expect(find.byType(OrderScreen), findsNothing);

      await tester.tap(find.text('Pague o Pix'));
      await waitFor(tester, find.byType(PixOnOtherPhone));
      expect(find.byType(OrderScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('leaves with the person who signs out', (tester) async {
      final router = await hold(tester);

      await signOut(tester, router);

      expect(find.text('Você saiu da conta neste aparelho.'), findsOneWidget);
      expect(find.text('1 assento guardado'), findsNothing);
      router.go('/ingressos');
      await settleForReal(tester);
      expect(find.text('Entre para ver seus ingressos.'), findsOneWidget);
      expect(find.text('Riso Solto'), findsNothing);
    });

    testWidgets('opens the bank, that is a page of the site', (tester) async {
      await order(tester, config: AppConfig(site: 'https://esgotado.test'));

      await tester.tap(find.text('Abrir o app do banco (simulado)'));
      await tester.pump();
      expect(
        '${visited.single}',
        matches(r'^https://esgotado\.test/banco/[0-9a-f-]{36}$'),
      );
      expect(find.byType(SnackBar), findsNothing);

      hasBrowser = false;
      await tester.tap(find.text('Abrir o app do banco (simulado)'));
      await waitFor(
        tester,
        find.text('Não deu para abrir o site neste aparelho.'),
      );
    });

    testWidgets('ends at the bank of the demo, which is on the phone', (
      tester,
    ) async {
      final server = DemoHttpClient();
      await order(
        tester,
        network: server,
        config: AppConfig.demo(
          bank: (id) => DemoBankPage(bank: server.bank, chargeId: id),
        ),
      );

      await touch(tester, 'Abrir o app do banco (simulado)');
      expect(find.byType(DemoBankPage), findsOneWidget);
      expect(visited, isEmpty);

      await tester.tap(find.textContaining('Pagar R'));
      await settleForReal(tester);
      await touch(tester, 'Voltar para o Esgotado');
      expect(find.byType(DemoBankPage), findsNothing);
      await waitFor(tester, find.text('Ver ingressos'));
    }, variant: systems);

    for (final place in const ['checkout', 'pedidos']) {
      testWidgets('/$place opens from a link, and has a way out', (
        tester,
      ) async {
        await open(
          tester,
          address: '/$place/3f1c9a52-7d0e-4b1a-9c55-1e2a70c4d8b6',
        );
        expect(find.text('Entrar'), findsOneWidget);

        await tester.tap(find.byTooltip('Voltar'));
        await settleForReal(tester);

        expect(find.byType(EventsScreen), findsOneWidget);
      });

      testWidgets('/$place with nothing in it opens the events', (
        tester,
      ) async {
        await open(tester, address: '/$place/1');

        expect(find.byType(EventsScreen), findsOneWidget);
      });
    }
  });

  group('the orders', () {
    testWidgets('open from the account, and go back to it', (tester) async {
      final router = await open(tester, address: '/conta');
      await touch(tester, 'Entrar');
      await touch(tester, 'Meus pedidos');
      expect(find.byType(OrdersScreen), findsOneWidget);

      // The demo comes with one, that is paid.
      await touch(tester, 'Riso Solto');
      expect(find.byType(OrderScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar'));
      await settleForReal(tester);
      expect(find.byType(OrderScreen), findsNothing);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);
      expect(find.byType(OrdersScreen), findsNothing);
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(router.canPop(), isFalse);
    }, variant: systems);

    testWidgets('open from a link, with the account to go back to', (
      tester,
    ) async {
      await open(tester, address: '/pedidos');
      expect(find.text('Entre para ver os seus pedidos.'), findsOneWidget);
      expect(find.text('Conta'), findsOneWidget);

      await tester.tap(find.byTooltip('Voltar'));
      await settleForReal(tester);

      expect(find.byType(AccountScreen), findsOneWidget);
    });
  });

  group('the tickets', () {
    /// The demo comes with two, for the one event that was bought.
    Future<GoRouter> signIn(WidgetTester tester) async {
      final router = await open(tester, address: '/ingressos');
      await touch(tester, 'Entrar');
      return router;
    }

    testWidgets('open over the tabs, and close to the wallet', (tester) async {
      await signIn(tester);

      await touch(tester, 'Abrir');
      expect(find.byType(EventTicketsScreen), findsOneWidget);
      expect(find.byType(QrDrawing), findsOneWidget);
      expect(find.text('Conta').hitTestable(), findsNothing);
      expect(light, ['bright', 'awake']);

      await tester.tap(find.byTooltip('Fechar'));
      await settleForReal(tester);
      expect(find.byType(EventTicketsScreen), findsNothing);
      expect(find.byType(TicketsScreen), findsOneWidget);
      expect(light, ['bright', 'awake', 'as it was', 'may sleep']);
    }, variant: systems);

    testWidgets('open from a link, with the wallet behind them', (
      tester,
    ) async {
      final router = await signIn(tester);

      router.go('/ingressos/${bought.id}');
      await settleForReal(tester);
      expect(find.byType(QrDrawing), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settleForReal(tester);
      expect(find.byType(TicketsScreen), findsOneWidget);
    });

    testWidgets('that are not on this phone lead to the wallet', (
      tester,
    ) async {
      await open(tester, address: '/ingressos/${demoEvents.first.id}');
      expect(find.byType(EventTicketsScreen), findsOneWidget);

      await touch(tester, 'Ver ingressos');

      expect(find.byType(TicketsScreen), findsOneWidget);
    });

    testWidgets('of no event at all open the wallet', (tester) async {
      await open(tester, address: '/ingressos/123');

      expect(find.byType(EventTicketsScreen), findsNothing);
      expect(find.byType(TicketsScreen), findsOneWidget);
    });
  });

  group('the gate', () {
    /// What the app asked of the phone.
    late List<String> asked;

    /// Whoever works there has just come in.
    Future<GoRouter> comeIn(WidgetTester tester, {http.Client? network}) async {
      const phone = MethodChannel('br.dev.erick.soldout/phone');
      final answer =
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
      asked = [];
      answer(phone, (call) async {
        asked.add([call.method, ?call.arguments].join(' '));
        return null;
      });
      addTearDown(() => answer(phone, null));
      final router = await open(
        tester,
        address: '/conta',
        network: network,
        loginPage: DemoLoginPageService()..callTheGate(),
      );
      await touch(tester, 'Entrar');
      return router;
    }

    /// And has the camera open.
    Future<GoRouter> work(WidgetTester tester, {http.Client? network}) async {
      final router = await comeIn(tester, network: network);
      await touch(tester, 'Portaria');
      await touch(tester, 'Noite do Rock');
      await tester.enterText(find.byType(TextField), 'Portão B');
      await settleForReal(tester);
      await touch(tester, 'Começar a ler');
      expect(find.byType(CheckInScreen), findsOneWidget);
      return router;
    }

    testWidgets('is a tab of whoever works there', (tester) async {
      await comeIn(tester);

      await touch(tester, 'Portaria');

      expect(find.byType(GateScreen), findsOneWidget);
    }, variant: systems);

    testWidgets('and of nobody else', (tester) async {
      await open(tester, address: '/conta');
      expect(find.text('Portaria'), findsNothing);

      await touch(tester, 'Entrar');

      expect(find.text('cliente@example.com'), findsOneWidget);
      expect(find.text('Portaria'), findsNothing);
    }, variant: systems);

    testWidgets('reads over the tabs, and closes back to its page', (
      tester,
    ) async {
      await work(tester);
      expect(find.text('Ingressos').hitTestable(), findsNothing);
      expect(light, ['awake']);

      camera.see(DemoSample.whole.code);
      await settleForReal(tester);
      expect(find.text('VÁLIDO'), findsOneWidget);
      expect(asked, ['vibrate 1']);

      await tester.tap(find.byTooltip('Fechar'));
      await settleForReal(tester);
      expect(find.byType(GateScreen), findsOneWidget);
      expect(camera.isDisposed, isTrue);
      expect(light, ['awake', 'may sleep']);
    });

    testWidgets('leads to where the camera is allowed', (tester) async {
      cameraProblem = .denied;
      await work(tester);

      await touch(tester, 'Abrir os ajustes');

      expect(asked, ['openSettings']);
    });

    testWidgets('its tab never opens the camera by itself', (tester) async {
      final router = await work(tester);
      // A notice may do this.
      router.go('/eventos');
      await settleForReal(tester);

      await touch(tester, 'Portaria');

      expect(find.byType(GateScreen), findsOneWidget);
      expect(find.byType(CheckInScreen), findsNothing);
    });

    testWidgets('a link does not open the camera either', (tester) async {
      final router = await comeIn(tester);

      router.go('/portaria/leitura');
      await settleForReal(tester);

      expect(find.byType(GateScreen), findsOneWidget);
      expect(find.byType(CheckInScreen), findsNothing);
    });

    testWidgets('is one touch away in the demo, and so is the way back', (
      tester,
    ) async {
      final loginPage = DemoLoginPageService();
      await open(
        tester,
        address: '/conta',
        config: AppConfig.demo(callTheGate: loginPage.callTheGate),
        loginPage: loginPage,
      );
      await touch(tester, 'Entrar');

      await touch(tester, 'Trabalhar na portaria');
      expect(find.byType(GateScreen), findsOneWidget);

      await touch(tester, 'Conta');
      expect(find.text('portaria@example.com'), findsOneWidget);
      await touch(tester, 'Voltar a comprar');
      expect(find.byType(EventsScreen), findsOneWidget);
      expect(find.text('Portaria'), findsNothing);

      await touch(tester, 'Conta');
      expect(find.text('cliente@example.com'), findsOneWidget);
    }, variant: systems);

    for (final address in ['/portaria', '/portaria/leitura']) {
      testWidgets('$address is the account, for everybody else', (
        tester,
      ) async {
        final router = await open(tester, address: address);
        expect(find.byType(AccountScreen), findsOneWidget);

        await touch(tester, 'Entrar');
        router.go(address);
        await settleForReal(tester);

        expect(find.byType(AccountScreen), findsOneWidget);
        expect(find.byType(GateScreen), findsNothing);
      });
    }

    for (final (reason, isStillIn, words) in [
      (
        'the account does not work there anymore',
        true,
        'Esta conta não trabalha mais na portaria.',
      ),
      (
        'the login is over',
        false,
        'Seu login terminou. Entre de novo para continuar.',
      ),
    ]) {
      testWidgets('closes with the camera open, when $reason', (tester) async {
        final network = _ClosingGate(isStillIn: isStillIn);
        await work(tester, network: network);
        network.isClosed = true;

        camera.see(DemoSample.whole.code);
        await settleForReal(tester);

        expect(find.text(words), findsOneWidget);
        expect(find.byType(CheckInScreen), findsNothing);
        expect(find.byType(AccountScreen), findsOneWidget);
        expect(find.text('Portaria'), findsNothing);
        expect(camera.isDisposed, isTrue);
      });
    }
  });

  group('a notice', () {
    for (final (kind, eventId, screen) in [
      (NoticeKind.turn, demoEvents.first.id, WaitingRoomScreen),
      (NoticeKind.eventDay, bought.id, EventTicketsScreen),
    ]) {
      final key = NoticeKey(kind: kind, eventId: eventId);

      testWidgets('opens the app where it leads: ${kind.name}', (tester) async {
        await open(tester, notices: FakeNoticeRepository(opening: key));

        expect(find.byType(screen), findsOneWidget);
      });

      testWidgets('leads there with the app open too: ${kind.name}', (
        tester,
      ) async {
        final notices = FakeNoticeRepository();
        await open(tester, address: '/conta', notices: notices);

        notices.touch(key);
        await settleForReal(tester);

        expect(find.byType(screen), findsOneWidget);
      });
    }
  });

  testWidgets('with no internet, the list leads to the tickets', (
    tester,
  ) async {
    await open(
      tester,
      network: MockClient((_) => throw const SocketException('No network')),
    );
    // It tries again by itself, twice, before giving up.
    await tester.pump(const Duration(seconds: 10));
    await settleForReal(tester);

    await touch(tester, 'Ver ingressos');

    expect(find.byType(TicketsScreen), findsOneWidget);
  });

  testWidgets('an address that leads nowhere opens the events', (tester) async {
    await open(tester, address: '/pedidos-antigos?de=2019');

    expect(find.byType(EventsScreen), findsOneWidget);
  });

  testWidgets('so does one that arrives with the app open', (tester) async {
    final router = await open(tester, address: '/conta');

    router.go('/pedidos-antigos?de=2019');
    await settleForReal(tester);

    expect(find.byType(EventsScreen), findsOneWidget);
  });

  for (final (app, config, note) in [
    ('the demo says that it is one', AppConfig.demo(), findsOneWidget),
    ('the real app does not', AppConfig.fromEnvironment(), findsNothing),
  ]) {
    testWidgets(app, (tester) async {
      await open(tester, address: '/conta', config: config);

      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.byType(DemoNote), note);
    });
  }

  testWidgets('turning the phone keeps the screen', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    await open(tester, address: '/conta/licencas');

    tester.view.physicalSize = const Size(800, 360);
    await settleForReal(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(LicensePage), findsOneWidget);
  }, variant: systems);

  testWidgets('back on Android goes up the tab, to the events and out', (
    tester,
  ) async {
    var isOut = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') isOut = true;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settleForReal(tester);
    }

    await open(tester, address: '/conta/licencas');

    await back();
    expect(find.byType(AccountScreen), findsOneWidget);
    await back();
    expect(find.byType(EventsScreen), findsOneWidget);
    expect(isOut, isFalse);
    await back();
    expect(isOut, isTrue);
  });
}

/// The demo, where the turn comes when the test says so.
class _ShortLine extends DemoHttpClient {
  bool hasTurnCome = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.pathSegments;
    if (!path.contains('waiting-room')) return await super.send(request);
    final now = DateTime.now().toUtc();
    return _answer(HttpStatus.ok, {
      'eventId': path[3],
      if (hasTurnCome) ...{
        'state': 'ADMITTED',
        'pass': 'pass-1',
        'passExpiresAt': now.add(const Duration(minutes: 15)).toIso8601String(),
      } else ...{
        'state': 'WAITING',
        'position': 4812,
        'estimatedWaitSeconds': 600,
        'retryAfterSeconds': 1,
      },
    });
  }
}

/// The demo, for somebody who has just arrived.
class _NothingBought extends DemoHttpClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      request.url.path == '/api/booking/tickets'
      ? _answer(HttpStatus.ok, const <Object>[])
      : await super.send(request);
}

/// The demo, where somebody stops working at the gate when the test says so.
class _ClosingGate({required final bool _isStillIn}) extends DemoHttpClient {
  bool isClosed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      switch (request.url.pathSegments) {
        [..., 'check-ins'] when isClosed => _answer(HttpStatus.forbidden, {
          'title': 'Acesso negado',
          'status': HttpStatus.forbidden,
          'detail': 'Sua conta não tem permissão para isso.',
        }),
        [..., 'token'] when isClosed && _isStillIn => _answer(
          HttpStatus.ok,
          DemoLogin.customer.toJson(isRenewal: true),
        ),
        [..., 'token'] when isClosed => _answer(HttpStatus.badRequest, {
          'error': 'invalid_grant',
        }),
        _ => await super.send(request),
      };
}

http.StreamedResponse _answer(int status, Object body) => http.StreamedResponse(
  Stream.value(utf8.encode(jsonEncode(body))),
  status,
  headers: {
    HttpHeaders.contentTypeHeader: status < HttpStatus.badRequest
        ? 'application/json'
        : 'application/problem+json',
  },
);
