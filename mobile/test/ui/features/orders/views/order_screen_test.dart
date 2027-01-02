import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/theme/app_motion.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';
import 'package:soldout/ui/core/widgets/ticket_paper.dart';
import 'package:soldout/ui/features/orders/view_models/order_view_model.dart';
import 'package:soldout/ui/features/orders/views/order_screen.dart';
import 'package:soldout/ui/features/orders/views/order_summary.dart';

import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_seats.dart';
import '../../../for_everyone.dart';
import '../../../whole_screen.dart';

Future<void> main() async {
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeTicketRepository tickets;
  late FakeSessionRepository sessions;
  late List<String> asked;
  late List<OrderViewModel> open;

  void start() {
    orders = FakeOrderRepository(orders: [someOrder()]);
    pending = FakePendingRepository();
    tickets = FakeTicketRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    asked = [];
    open = [];
  }

  setUp(start);

  /// As in the drawing, 6:12 before the end.
  final now = DateTime.utc(2027, 1, 10, 13, 27, 48);
  Future<void> never() => Completer<void>().future;

  Widget screenOf({DateTime? at}) {
    final viewModel = OrderViewModel(
      orderId: 'order-1',
      orders: orders,
      pending: pending,
      tickets: tickets,
      sessions: sessions,
      clock: ServerClock()..learn(at ?? now, trip: Duration.zero),
    );
    open.add(viewModel);
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute());
    return OrderScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onSeeEvents: () => asked.add('events'),
      onChooseAgain: (order) => asked.add('seats of ${order.eventId}'),
      onOpenBank: (pix) => asked.add('bank ${pix.id}'),
      onSeeTickets: () => asked.add('tickets'),
    );
  }

  /// The screen asks again by itself every two seconds, so it never settles.
  Future<void> show(
    WidgetTester tester, {
    DateTime? at,
    Size size = const Size(360, 640),
  }) => pumpScreen(tester, screenOf(at: at), size: size, isMoving: true);

  Future<void> nextAnswer(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pump();
  }

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.ensureVisible(find.text(words));
    await tester.pump();
    await tester.tap(find.text(words));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  group('for everyone:', () {
    testForEveryone('to pay by Pix', isMoving: true, screenOf);
    testForEveryone('while the bank makes the Pix', isMoving: true, () {
      orders.charge = null;
      return screenOf();
    });
    testForEveryone('to pay by Pix, with no internet', isMoving: true, () {
      orders.lookFailures.addAll(const [OfflineFailure(), OfflineFailure()]);
      unawaited(orders.mine());
      return screenOf();
    });
    testForEveryone('paid by card', isMoving: true, () {
      orders.orders = [someOrder(method: .card)];
      return screenOf();
    });
    testForEveryone(
      'when the time is over',
      isMoving: true,
      () => screenOf(at: DateTime.utc(2027, 1, 10, 13, 34)),
    );
    for (final status in const <OrderStatus>[
      .refused,
      .expired,
      .refunding,
      .refunded,
      .unknown,
    ]) {
      testForEveryone('when it is ${status.name}', isMoving: true, () {
        orders.change('order-1', status);
        return screenOf();
      });
    }
    testForEveryone('when it is paid', () {
      orders.change('order-1', .confirmed);
      return screenOf();
    });
    testForEveryone('when a lot is paid, and is not here yet', () {
      tickets.failure = const OfflineFailure();
      orders.orders = [
        someOrder(
          status: .confirmed,
          eventTitle: 'Encontro Nacional de Contadores de Histórias do Sertão',
          startsAt: DateTime(2035, 12, 26, 21),
          seats: [
            for (final row in const ['A', 'B', 'C', 'D', 'E', 'F'])
              bought(aSeat('${row}12')),
          ],
          ticketEmail: 'maria.aparecida.de.albuquerque.cavalcanti@example.com',
        ),
      ];
      return screenOf();
    });
    testForEveryone('with nobody in', () {
      sessions.session.value = null;
      return screenOf();
    });
    testForEveryone('an order that does not exist', () {
      orders.orders = [];
      return screenOf();
    });
    testForEveryone('the wait', isMoving: true, () {
      orders.delay = never();
      return screenOf();
    });
  });

  for (final (name, platform, size) in const <(String, TargetPlatform, Size)>[
    ('android', .android, Size(402, 874)),
    ('iphone', .iOS, Size(402, 874)),
    ('tablet', .iOS, Size(1000, 700)),
  ]) {
    await screenGoldenTest(
      'the Pix to pay, as it was drawn',
      fileName: 'order_pix_$name',
      platform: platform,
      size: size,
      pumpBeforeTest: (tester) async {
        await tester.pump();
        await tester.pump();
      },
      screen: () {
        start();
        return screenOf();
      },
    );
  }

  for (final (name, platform, size) in const <(String, TargetPlatform, Size)>[
    ('android', .android, Size(402, 874)),
    ('iphone', .iOS, Size(402, 874)),
    ('small', .android, Size(360, 640)),
  ]) {
    await screenGoldenTest(
      'the order that was paid, as it was drawn',
      fileName: 'order_paid_$name',
      platform: platform,
      size: size,
      screen: () {
        start();
        orders.orders = [
          someOrder(status: .confirmed, startsAt: DateTime(2027, 1, 16, 21)),
        ];
        return screenOf();
      },
    );
  }

  await screenGoldenTest(
    'the same, with the code for another phone',
    fileName: 'order_pix_qr',
    platform: .android,
    size: const Size(402, 1060),
    pumpBeforeTest: (tester) async {
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Pagar com outro aparelho'));
      await tester.pump();
    },
    screen: () {
      start();
      return screenOf();
    },
  );

  testWidgets('goes back', (tester) async {
    await show(tester);

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });

  late List<MethodCall> calls;
  setUp(() => calls = []);

  /// What was asked of the phone itself: the clipboard and the vibration.
  void listenToThePhone(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        const ours = ['Clipboard.setData', 'HapticFeedback.vibrate'];
        if (ours.contains(call.method)) calls.add(call);
        return null;
      },
    );
  }

  group('the Pix', () {
    testWidgets('says what is bought, and for how much', (tester) async {
      await show(tester);

      expect(find.text('Noite do Rock'), findsOneWidget);
      expect(find.text('C7 inteira e C8 meia'), findsOneWidget);
      expect(find.text('R\$\u{a0}267,30'), findsOneWidget);
      expect(find.text('O Pix vence em'), findsOneWidget);
    });

    testWidgets('with a column, what is bought goes to the top of it', (
      tester,
    ) async {
      await show(tester, size: const Size(915, 412));

      final column = tester.getRect(find.byType(SideArea));
      final summary = tester.getRect(find.byType(OrderSummary));
      final copy = tester.getRect(find.text('Copiar código Pix'));
      expect(column.contains(summary.center), isTrue);
      expect(column.contains(copy.center), isTrue);
      expect(summary.bottom, lessThan(copy.top));
    });

    testWidgets('with nothing to touch, there is no column', (tester) async {
      orders.orders = [someOrder(method: .card)];
      await show(tester, size: const Size(915, 412));

      expect(find.text('Assentos guardados por'), findsOneWidget);
      expect(find.byType(SideArea), findsNothing);
    });

    testWidgets('is copied with one touch, and says so', (tester) async {
      final semantics = tester.ensureSemantics();
      await show(tester);
      listenToThePhone(tester);

      await touch(tester, 'Copiar código Pix');

      expect(find.text('Copiado'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Copiado')),
        isSemantics(label: 'Copiado', isLiveRegion: true, isButton: true),
      );
      expect(calls.map((call) => call.method), [
        'Clipboard.setData',
        'HapticFeedback.vibrate',
      ]);
      expect(calls.first.arguments, {'text': FakeOrderRepository.pix.code});

      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Copiar código Pix'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('opens the app of the bank', (tester) async {
      await show(tester);

      await touch(tester, 'Abrir o app do banco (simulado)');

      expect(asked, ['bank charge-1']);
    });

    testWidgets('has no button to touch before there is a code', (
      tester,
    ) async {
      orders.charge = null;
      await show(tester);
      expect(find.text('Gerando o Pix…'), findsOneWidget);
      for (final button in tester.widgetList<ActionButton>(
        find.byType(ActionButton),
      )) {
        expect(button.onPressed, isNull);
      }

      orders.charge = FakeOrderRepository.pix;
      await nextAnswer(tester);
      expect(find.text('Gerando o Pix…'), findsNothing);
    });

    testWidgets('says by itself that the code is there to copy', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      orders.charge = null;
      await show(tester);

      orders.charge = FakeOrderRepository.pix;
      await nextAnswer(tester);
      final code = find.text(FakeOrderRepository.pix.code);
      const words = 'Código Pix copia e cola, pronto para copiar';
      expect(
        tester.getSemantics(code),
        isSemantics(label: words, isLiveRegion: true),
      );

      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.getSemantics(code),
        isSemantics(label: words, isLiveRegion: false),
      );
      semantics.dispose();
    });

    testWidgets('on a tablet shows the code to the phone, until asked not to', (
      tester,
    ) async {
      await show(tester, size: const Size(800, 1280));
      expect(find.byType(QrDrawing), findsOneWidget);

      await touch(tester, 'Pagar com outro aparelho');
      expect(find.byType(QrDrawing), findsNothing);
    });

    testWidgets('shows the code to another phone only when asked', (
      tester,
    ) async {
      await show(tester);
      expect(find.byType(QrDrawing), findsNothing);

      await touch(tester, 'Pagar com outro aparelho');
      expect(find.byType(QrDrawing), findsOneWidget);

      await touch(tester, 'Pagar com outro aparelho');
      expect(find.byType(QrDrawing), findsNothing);
    });

    testWidgets('stays on the screen with no internet, that is told', (
      tester,
    ) async {
      await show(tester);
      orders.lookFailures.add(const OfflineFailure());
      await nextAnswer(tester);

      expect(
        find.text(
          'Sem internet. Quando ela voltar, esta tela confirma sozinha.',
        ),
        findsOneWidget,
      );
      expect(find.text('Copiar código Pix'), findsOneWidget);
    });
  });

  testWidgets('the card waits for the bank, with nothing to touch', (
    tester,
  ) async {
    orders.orders = [someOrder(method: .card)];
    await show(tester);

    expect(
      find.text('Esperando o banco responder sobre o cartão…'),
      findsOneWidget,
    );
    expect(find.byType(DeadlineStrip), findsOneWidget);
    expect(find.byType(ActionButton), findsNothing);
  });

  testWidgets('nobody pays after the time is over', (tester) async {
    await show(tester, at: DateTime.utc(2027, 1, 10, 13, 33, 57));
    expect(find.text('Copiar código Pix'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(find.byType(DeadlineStrip), findsNothing);
    expect(find.byType(ActionButton), findsNothing);
    expect(
      find.text('O prazo acabou. Conferindo se o pagamento chegou a tempo…'),
      findsOneWidget,
    );
  });

  for (final (status, seats, words)
      in const <(OrderStatus, List<String>, String)>[
        (.refused, ['C7'], 'O assento voltou'),
        (.refused, ['C7', 'C8'], 'Os assentos voltaram'),
        (.expired, ['C7'], 'O assento voltou'),
        (.expired, ['C7', 'C8'], 'Os assentos voltaram'),
        (.refunding, ['C7'], 'O assento já tinha voltado'),
        (.refunding, ['C7', 'C8'], 'Os assentos já tinham voltado'),
      ]) {
    testWidgets('${status.name} says that ${seats.join(' and ')} went back', (
      tester,
    ) async {
      orders.orders = [
        someOrder(
          status: status,
          seats: [for (final seat in seats) bought(aSeat(seat))],
        ),
      ];
      await show(tester);

      expect(find.textContaining('$words à venda'), findsOneWidget);
    });
  }

  for (final (status, words, action) in const <(OrderStatus, String, String)>[
    (.refused, 'O banco recusou o pagamento', 'Tentar de novo'),
    (.expired, 'O prazo para pagar acabou', 'Escolher de novo'),
    (.refunding, 'O pagamento chegou depois do prazo', 'Escolher de novo'),
    (.refunded, 'Dinheiro devolvido', 'Escolher de novo'),
  ]) {
    testWidgets('${status.name} says why, and what to do', (tester) async {
      await show(tester);
      orders.change('order-1', status);
      await nextAnswer(tester);

      expect(find.text(words), findsOneWidget);
      expect(find.byType(DeadlineStrip), findsNothing);
      // Whoever cannot see it is told of it.
      expect(
        tester.getSemantics(find.text(words)),
        isSemantics(isLiveRegion: true),
      );

      await touch(tester, action);
      expect(asked, ['seats of event-1']);
    });
  }

  group('the payment that went through', () {
    double torn(WidgetTester tester) =>
        tester.widget<TearingTicket>(find.byType(TearingTicket)).tearing.value;

    /// The answer of the bank, with the person looking.
    Future<void> hear(WidgetTester tester) async {
      await show(tester);
      listenToThePhone(tester);
      orders.change('order-1', .confirmed);
      await nextAnswer(tester);
      // The scene counts its time from the frame after the page.
      await tester.pump();
    }

    /// What takes this long is over in the frame that comes after.
    Future<void> pass(WidgetTester tester, Duration time) async {
      await tester.pump(time);
      await tester.pump(const Duration(milliseconds: 16));
    }

    testWidgets('takes the stub off, and the phone feels it', (tester) async {
      await hear(tester);
      expect(torn(tester), 0);
      expect(calls, isEmpty);

      await pass(tester, AppMotion.change);
      expect(calls.single.arguments, 'HapticFeedbackType.successNotification');
      expect(torn(tester), 0);

      await tester.pump();
      await tester.pump(AppMotion.tear ~/ 2);
      expect(torn(tester), inExclusiveRange(0, 1));

      await pass(tester, AppMotion.tear);
      expect(torn(tester), 1);
      expect(calls, hasLength(1));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('has nothing falling for who asked for less motion', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await hear(tester);
      expect(torn(tester), 1);

      // The page still comes softly.
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byType(TearingTicket),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      await tester.pump(AppMotion.change ~/ 2);
      expect(opacity(), inExclusiveRange(0, 1));
      await pass(tester, AppMotion.change ~/ 2);
      expect(opacity(), 1);
      expect(calls.single.arguments, 'HapticFeedbackType.successNotification');
    });

    testWidgets('is told to who listens, once', (tester) async {
      final semantics = tester.ensureSemantics();
      await hear(tester);
      await tester.pump(AppMotion.change);
      expect(
        tester.getSemantics(find.text('Pagamento aprovado')),
        isSemantics(label: 'Pagamento aprovado', isLiveRegion: true),
      );

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(
        tester.getSemantics(find.text('Pagamento aprovado')),
        isSemantics(label: 'Pagamento aprovado', isLiveRegion: false),
      );
      semantics.dispose();
    });

    testWidgets('has no party for who opens it later', (tester) async {
      orders.change('order-1', .confirmed);
      listenToThePhone(tester);
      await show(tester);

      expect(torn(tester), 1);
      expect(calls, isEmpty);
    });

    testWidgets('says what was bought, and that it is here', (tester) async {
      orders.orders = [
        someOrder(status: .confirmed, startsAt: DateTime(2027, 1, 16, 21)),
      ];
      await show(tester);

      expect(
        find.bySemanticsLabel('Sábado, 16 de janeiro, às 21:00'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('2 ingressos'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Cadeira Inferior, fileira C\nC7 inteira, C8 meia',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Guardados neste aparelho: abrem sem internet.'),
        findsOneWidget,
      );
      expect(find.byType(DeadlineStrip), findsNothing);

      await touch(tester, 'Ver ingressos');
      await tester.tap(find.byTooltip('Fechar'));

      expect(asked, ['tickets', 'back']);
    });

    testWidgets('when it is not here, says where else it goes', (tester) async {
      tickets.failure = const OfflineFailure();
      orders.orders = [someOrder(status: .confirmed)];
      await show(tester);

      expect(
        find.text('Eles também vão por e-mail para ana@example.com.'),
        findsOneWidget,
      );
      expect(find.textContaining('Guardado'), findsNothing);
    });

    testWidgets('nothing jumps when the tickets arrive', (tester) async {
      final semantics = tester.ensureSemantics();
      final slow = Completer<void>();
      tickets.delay = slow.future;
      orders.orders = [someOrder(status: .confirmed)];
      await show(tester);
      final here = find.bySemanticsLabel(RegExp('^Guardados neste aparelho'));
      double stub() => tester.getRect(find.byType(TearingTicket)).bottom;
      final before = stub();
      expect(here, findsNothing);

      slow.complete();
      await tester.pump();
      await tester.pump();

      expect(here, findsOneWidget);
      expect(stub(), before);
      semantics.dispose();
    });

    testWidgets('speaks of a single ticket in the singular', (tester) async {
      orders.orders = [
        someOrder(status: .confirmed, seats: [bought(aSeat('C7'))]),
      ];
      await show(tester);
      expect(
        find.text('Guardado neste aparelho: abre sem internet.'),
        findsOneWidget,
      );

      tickets.failure = const OfflineFailure();
      await tester.pumpWidget(const SizedBox());
      await show(tester);
      expect(
        find.text('Ele também vai por e-mail para ana@example.com.'),
        findsOneWidget,
      );
    });

    testWidgets('promises no e-mail when there is none', (tester) async {
      tickets.failure = const OfflineFailure();
      orders.orders = [
        someOrder(
          status: .confirmed,
          seats: [bought(aSeat('C7'))],
          ticketEmail: null,
        ),
      ];
      await show(tester);

      expect(find.bySemanticsLabel('1 ingresso'), findsOneWidget);
      expect(find.textContaining('e-mail'), findsNothing);
    });
  });

  group('when there is nothing to show', () {
    testWidgets('nobody is in', (tester) async {
      sessions
        ..session.value = null
        ..answer = const Ok(true);
      await show(tester);
      expect(find.text('Entre para ver o seu pedido.'), findsOneWidget);

      await touch(tester, 'Entrar');
      await tester.pump();

      expect(find.text('Noite do Rock'), findsOneWidget);
    });

    testWidgets('it is not of this person', (tester) async {
      orders.orders = [];
      await show(tester);
      expect(find.text('Pedido não encontrado.'), findsOneWidget);

      await touch(tester, 'Ver eventos');

      expect(asked, ['events']);
    });

    testWidgets('it does not come', (tester) async {
      orders.delay = never();
      await show(tester);

      expect(find.byType(BlankLines), findsOneWidget);
    });
  });

  testWidgets('asks nothing while the person is in the app of the bank', (
    tester,
  ) async {
    await show(tester);
    final looks = orders.looks;
    const <AppLifecycleState>[
      .inactive,
      .hidden,
      .paused,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump(const Duration(minutes: 1));
    expect(orders.looks, looks);

    orders.change('order-1', .confirmed);
    const <AppLifecycleState>[
      .hidden,
      .inactive,
      .resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    await tester.pump();

    expect(find.text('Pagamento aprovado'), findsOneWidget);
  });
}
