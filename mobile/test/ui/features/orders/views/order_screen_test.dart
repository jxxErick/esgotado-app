import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/blank_lines.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/qr_drawing.dart';
import 'package:soldout/ui/features/orders/view_models/order_view_model.dart';
import 'package:soldout/ui/features/orders/views/order_screen.dart';

import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/some_orders.dart';
import '../../../for_everyone.dart';

Future<void> main() async {
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeSessionRepository sessions;
  late List<String> asked;
  late List<OrderViewModel> open;

  void start() {
    orders = FakeOrderRepository(orders: [someOrder()]);
    pending = FakePendingRepository();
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
    );
  }

  /// The screen asks again by itself every two seconds, so it never settles.
  Future<void> show(WidgetTester tester, {DateTime? at}) =>
      pumpScreen(tester, screenOf(at: at), isMoving: true);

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

  for (final (name, platform) in const <(String, TargetPlatform)>[
    ('android', .android),
    ('iphone', .iOS),
  ]) {
    await goldenTest(
      'the Pix to pay, as it was drawn',
      fileName: 'order_pix_$name',
      constraints: const BoxConstraints.tightFor(width: 402, height: 874),
      pumpBeforeTest: (tester) async {
        await tester.pump();
        await tester.pump();
      },
      builder: () {
        start();
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.of(platform),
          home: screenOf(),
        );
      },
    );
  }

  await goldenTest(
    'the same, with the code for another phone',
    fileName: 'order_pix_qr',
    constraints: const BoxConstraints.tightFor(width: 402, height: 1060),
    pumpBeforeTest: (tester) async {
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Pagar com outro celular'));
      await tester.pump();
    },
    builder: () {
      start();
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(.android),
        home: screenOf(),
      );
    },
  );

  testWidgets('goes back', (tester) async {
    await show(tester);

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });

  group('the Pix', () {
    late List<MethodCall> calls;

    setUp(() => calls = []);

    /// What was asked of the phone itself: the clipboard and the vibration.
    void listenToThePhone(WidgetTester tester) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          // The click of any button is not worth telling.
          if (call.method != 'SystemSound.play') calls.add(call);
          return null;
        },
      );
    }

    testWidgets('says what is bought, and for how much', (tester) async {
      await show(tester);

      expect(find.text('Noite do Rock'), findsOneWidget);
      expect(find.text('C7 inteira e C8 meia'), findsOneWidget);
      expect(find.text('R\$\u{a0}267,30'), findsOneWidget);
      expect(find.text('O Pix vence em'), findsOneWidget);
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

    testWidgets('shows the code to another phone only when asked', (
      tester,
    ) async {
      await show(tester);
      expect(find.byType(QrDrawing), findsNothing);

      await touch(tester, 'Pagar com outro celular');
      expect(find.byType(QrDrawing), findsOneWidget);

      await touch(tester, 'Pagar com outro celular');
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
