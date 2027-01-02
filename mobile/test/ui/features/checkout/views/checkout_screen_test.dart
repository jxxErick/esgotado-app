import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/hold.dart';
import 'package:soldout/domain/models/order_draft.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/models/ticket_type.dart';
import 'package:soldout/domain/use_cases/place_order_use_case.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/alert_note.dart';
import 'package:soldout/ui/core/widgets/deadline_strip.dart';
import 'package:soldout/ui/core/widgets/long_wait_note.dart';
import 'package:soldout/ui/core/widgets/side_area.dart';
import 'package:soldout/ui/features/checkout/view_models/checkout_view_model.dart';
import 'package:soldout/ui/features/checkout/views/checkout_screen.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_seats.dart';
import '../../../for_everyone.dart';
import '../../../whole_screen.dart';

const _c7 = 'stalls-C7';
const _c8 = 'stalls-C8';

/// The choices of the drawing: C8 is half, with the coupon.
const _drawn = OrderDraft(
  holdId: 'hold-1',
  types: {_c7: TicketType.full, _c8: TicketType.half},
  method: .pix,
  coupon: 'ROCK10',
);

const _notFound = ServerFailure(
  status: 404,
  type: 'urn:soldout:problem:not-found',
  title: 'Não encontrado',
  detail: 'Reserva não encontrada.',
);

Future<void> main() async {
  late FakeHoldRepository holds;
  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeSessionRepository sessions;

  /// What the person asked for, for the router to do.
  late List<String> asked;

  void start() {
    holds = FakeHoldRepository(open: someHold());
    orders = FakeOrderRepository();
    pending = FakePendingRepository();
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    asked = [];
  }

  setUp(start);

  /// As in the drawing, 8:41 before the end.
  final now = DateTime.utc(2027, 1, 10, 13, 25, 19);
  Future<void> never() => Completer<void>().future;

  /// The screen as the router opens it, and what happens [after] that.
  Widget screenOf({
    DateTime? at,
    void Function(CheckoutViewModel viewModel)? after,
  }) {
    final viewModel = CheckoutViewModel(
      holdId: 'hold-1',
      holds: holds,
      orders: orders,
      placeOrder: PlaceOrderUseCase(orders: orders, pending: pending),
      pending: pending,
      sessions: sessions,
      clock: ServerClock()..learn(at ?? now, trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute().then((_) => after?.call(viewModel)));
    return CheckoutScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onSeeEvents: () => asked.add('events'),
      onChooseAgain: (hold) => asked.add('seats of ${hold.eventId}'),

      onOrdered: (order) => asked.add('order ${order.id}'),
    );
  }

  group('for everyone:', () {
    testForEveryone('as it opens', screenOf);
    testForEveryone('with half, coupon and card', () {
      unawaited(pending.keepDraft(_drawn.copyWith(method: .card)));
      return screenOf();
    });
    testForEveryone(
      'in the last minute',
      () => screenOf(at: DateTime.utc(2027, 1, 10, 13, 33, 18)),
    );
    testForEveryone(
      'with the field of the coupon',
      () => screenOf(after: (viewModel) => viewModel.typeCoupon('')),
    );
    testForEveryone(
      'with a coupon that is not good',
      () => screenOf(
        after: (viewModel) {
          viewModel.typeCoupon('ROCK99');
          unawaited(viewModel.applyCoupon.execute());
        },
      ),
    );
    testForEveryone('while the coupon is checked', isMoving: true, () {
      return screenOf(
        after: (viewModel) {
          holds.delay = never();
          viewModel.typeCoupon('ROCK10');
          unawaited(viewModel.applyCoupon.execute());
        },
      );
    });
    testForEveryone('while it closes the order', isMoving: true, () {
      unawaited(pending.keepDraft(_drawn));
      return screenOf(
        after: (viewModel) {
          orders.delay = never();
          unawaited(viewModel.submit.execute());
        },
      );
    });
    testForEveryone('at the login', isMoving: true, () {
      return screenOf(
        after: (viewModel) {
          sessions
            ..session.value = null
            ..delay = never();
          unawaited(viewModel.submit.execute());
        },
      );
    });
    testForEveryone('with no answer', () {
      unawaited(pending.keepDraft(_drawn));
      orders.placeFailures.add(const NoAnswerFailure());
      return screenOf(
        after: (viewModel) => unawaited(viewModel.submit.execute()),
      );
    });
    testForEveryone('while it lets the seats go', isMoving: true, () {
      return screenOf(
        after: (viewModel) {
          holds.delay = never();
          unawaited(viewModel.release.execute());
        },
      );
    });
    for (final status in const <HoldStatus>[
      .expired,
      .released,
      .paid,
      .unknown,
    ]) {
      testForEveryone('when it is over, ${status.name}', () {
        holds.truth = someHold(status: status, seats: []);
        return screenOf();
      });
    }
    testForEveryone('with nobody in', () {
      sessions.session.value = null;
      return screenOf();
    });
    testForEveryone('with a login that did not work', () {
      sessions
        ..session.value = null
        ..answer = const Failed(SignInFailure());
      return screenOf(
        after: (viewModel) => unawaited(viewModel.signIn.execute()),
      );
    });
    testForEveryone('no internet', () {
      holds.priceFailures.add(const OfflineFailure());
      return screenOf();
    });
    testForEveryone('a hold that does not exist', () {
      holds
        ..open.value = const {}
        ..priceFailures.add(_notFound);
      return screenOf();
    });
    testForEveryone('the wait', isMoving: true, () {
      holds
        ..open.value = const {}
        ..delay = never();
      return screenOf();
    });
  });

  for (final (name, platform, size) in const <(String, TargetPlatform, Size)>[
    ('android', .android, Size(402, 874)),
    ('iphone', .iOS, Size(402, 874)),
    ('lying', .android, Size(874, 402)),
  ]) {
    await screenGoldenTest(
      'the payment, as it was drawn',
      fileName: 'checkout_$name',
      platform: platform,
      size: size,
      screen: () {
        start();
        unawaited(pending.keepDraft(_drawn));
        return screenOf();
      },
    );
  }

  /// The end of the list is not there until it is near.
  Future<void> touch(WidgetTester tester, String words) async {
    final text = find.text(words);
    if (!tester.any(text)) {
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(text, 100, scrollable: list);
    }
    await tester.ensureVisible(text.last);
    await tester.pumpAndSettle();
    await tester.tap(text.last);
    await tester.pumpAndSettle();
  }

  bool isOff(WidgetTester tester, String label) =>
      tester
          .widget<ActionButton>(find.widgetWithText(ActionButton, label))
          .onPressed ==
      null;

  testWidgets('goes back', (tester) async {
    await pumpScreen(tester, screenOf());

    await tester.tap(find.byTooltip('Voltar'));

    expect(asked, ['back']);
  });

  testWidgets('says what each seat costs, and all of them', (tester) async {
    await pumpScreen(tester, screenOf());

    expect(find.text('Cadeira Inferior, C7'), findsOneWidget);
    expect(find.text('R\$\u{a0}198,00'), findsNWidgets(2));
    expect(find.text('R\$\u{a0}396,00'), findsOneWidget);
    expect(find.text('Assentos guardados por'), findsOneWidget);
    expect(find.textContaining('Na meia'), findsNothing);

    await tester.tap(find.text('Meia').last);
    await tester.pumpAndSettle();

    expect(find.text('R\$\u{a0}99,00'), findsOneWidget);
    expect(find.text('R\$\u{a0}297,00'), findsOneWidget);
    expect(
      find.text('Na meia, leve o documento: a portaria confere.'),
      findsOneWidget,
    );
  });

  testWidgets('with a column, the account is all together in it', (
    tester,
  ) async {
    unawaited(pending.keepDraft(_drawn));
    await pumpScreen(tester, screenOf(), size: const Size(915, 412));

    final column = tester.getRect(find.byType(SideArea));
    final lines = [
      for (final words in const [
        'Ingressos',
        'Cupom ROCK10',
        'Taxa de serviço',
        'Total',
        'Fechar pedido',
      ])
        tester.getRect(find.text(words)),
    ];
    expect(lines.every((line) => column.contains(line.center)), isTrue);
    final tops = [for (final line in lines) line.top];
    expect(tops, [...tops]..sort());
  });

  testWidgets('with nothing to pay for, there is no column', (tester) async {
    holds.open.value = {
      'event-1': someHold().copyWith(status: .expired, seats: const []),
    };
    await pumpScreen(tester, screenOf(), size: const Size(915, 412));

    expect(find.text('Escolher assentos de novo'), findsOneWidget);
    expect(find.byType(SideArea), findsNothing);
  });

  testWidgets('says the new total to who cannot see it change', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, screenOf());
    final total = find.text('Total');
    expect(tester.getSemantics(total), isSemantics(isLiveRegion: false));

    await tester.tap(find.text('Meia').last);
    await tester.pump();

    expect(
      tester.getSemantics(total),
      isSemantics(label: 'Total\nR\$\u{a0}297,00', isLiveRegion: true),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    semantics.dispose();
  });

  testWidgets('warns that the card is not real', (tester) async {
    await pumpScreen(tester, screenOf());

    await touch(tester, 'Cartão');

    expect(
      find.text('O cartão é simulado: o banco responde em instantes.'),
      findsOneWidget,
    );
  });

  group('the coupon', () {
    testWidgets('is out of the way until somebody has one', (tester) async {
      await pumpScreen(tester, screenOf());
      expect(find.byType(TextField), findsNothing);

      await touch(tester, 'Tenho um cupom');
      expect(isOff(tester, 'Aplicar'), isTrue);
      await tester.enterText(find.byType(TextField), 'rock10');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('10% de desconto'), findsOneWidget);
      expect(find.text('Cupom ROCK10'), findsOneWidget);
      expect(find.text('−R\$\u{a0}36,00'), findsOneWidget);

      await touch(tester, 'Tirar');
      expect(find.text('Tenho um cupom'), findsOneWidget);
      expect(find.text('Cupom ROCK10'), findsNothing);
    });

    testWidgets('that is not good leaves the code there', (tester) async {
      await pumpScreen(tester, screenOf());
      await touch(tester, 'Tenho um cupom');
      await tester.enterText(find.byType(TextField), 'ROCK99');
      await tester.pump();

      await touch(tester, 'Aplicar');

      expect(
        find.text('O cupom ROCK99 não vale para este evento.'),
        findsOneWidget,
      );
      expect(find.text('ROCK99'), findsOneWidget);

      // Whoever gives up on it does not have to erase it.
      await tester.tap(find.text('Fechar pedido'));
      await tester.pump();
      await tester.pump();
      expect(orders.placed.single.coupon, isNull);
      expect(asked, ['order order-1']);
    });

    testWidgets('may be folded back', (tester) async {
      await pumpScreen(tester, screenOf());

      await touch(tester, 'Tenho um cupom');
      await touch(tester, 'Tenho um cupom');

      expect(find.byType(TextField), findsNothing);
    });
  });

  group('closing the order', () {
    testWidgets('takes one touch, and leads to the order', (tester) async {
      await pumpScreen(tester, screenOf());
      final answer = Completer<void>();
      orders.delay = answer.future;

      await tester.tap(find.text('Fechar pedido'));
      await tester.pump();
      await tester.tap(find.text('Fechando…'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(LongWaitNote), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(LongWaitNote), findsOneWidget);

      answer.complete();
      await tester.pump();
      await tester.pump();

      expect(orders.placed, hasLength(1));
      expect(asked, ['order order-1']);
      // Until the other screen comes, this one is still at it.
      expect(find.text('Fechando…'), findsOneWidget);
    });

    testWidgets('with no answer, holds the choices and asks again', (
      tester,
    ) async {
      orders.placeFailures.add(const NoAnswerFailure());
      await pumpScreen(tester, screenOf());

      await touch(tester, 'Fechar pedido');
      expect(find.byType(AlertNote), findsOneWidget);
      expect(find.text('Soltar os assentos'), findsNothing);

      await touch(tester, 'Meia');
      expect(find.textContaining('Na meia'), findsNothing);

      await tester.tap(find.text('Fechar pedido'));
      await tester.pump();
      expect(asked, ['order order-1']);
    });

    testWidgets('that is refused says why', (tester) async {
      orders.placeFailures.add(
        const ServerFailure(
          status: 422,
          type: 'urn:soldout:problem:business-rule',
          title: 'Não foi possível concluir',
          detail: 'As vendas deste evento acabaram.',
        ),
      );
      await pumpScreen(tester, screenOf());

      await touch(tester, 'Fechar pedido');

      expect(find.text('As vendas deste evento acabaram.'), findsOneWidget);
      expect(asked, isEmpty);
    });
  });

  group('letting go', () {
    testWidgets('asks first', (tester) async {
      await pumpScreen(tester, screenOf());

      await touch(tester, 'Soltar os assentos');
      expect(
        find.text(
          'Cadeira Inferior C7 e C8 voltam à venda, e outra pessoa pode '
          'pegar.',
        ),
        findsOneWidget,
      );
      await touch(tester, 'Ficar com eles');
      expect(holds.released, isEmpty);

      await touch(tester, 'Soltar os assentos');
      await touch(tester, 'Soltar');
      expect(holds.released, ['hold-1']);
      expect(
        find.text('Cadeira Inferior C7 e C8 voltaram à venda.'),
        findsOneWidget,
      );
      expect(asked, ['seats of event-1']);
    });

    testWidgets('with no answer, says to ask again', (tester) async {
      holds.releaseFailure = const NoAnswerFailure();
      await pumpScreen(tester, screenOf());

      await touch(tester, 'Soltar os assentos');
      await touch(tester, 'Soltar');

      expect(
        find.text('O servidor não respondeu. Toque em Soltar de novo.'),
        findsOneWidget,
      );
      expect(asked, isEmpty);
    });

    testWidgets('of one seat speaks of one', (tester) async {
      holds.open.value = {
        'event-1': someHold(seats: [aSeat('C7')]),
      };
      await pumpScreen(tester, screenOf());

      expect(find.text('Assento guardado por'), findsOneWidget);
      expect(find.text('Soltar o assento'), findsOneWidget);
    });
  });

  group('when there is nothing to pay for', () {
    testWidgets('the time is over, and the seats may be free still', (
      tester,
    ) async {
      await pumpScreen(tester, screenOf());
      holds.truth = someHold(status: .expired, seats: []);
      await tester.pump(const Duration(minutes: 8, seconds: 42));
      await tester.pumpAndSettle();

      expect(find.text('O tempo da reserva acabou'), findsOneWidget);
      expect(find.byType(DeadlineStrip), findsNothing);
      expect(find.text('Fechar pedido'), findsNothing);

      await touch(tester, 'Escolher assentos de novo');
      expect(asked, ['seats of event-1']);
    });

    testWidgets('it was paid somewhere else, and there is an order', (
      tester,
    ) async {
      holds.truth = someHold(status: .paid, seats: []);
      orders
        ..orders = [someOrder(status: .confirmed)]
        ..lookFailures.addAll(const [OfflineFailure(), OfflineFailure()]);
      await pumpScreen(tester, screenOf());
      expect(find.text('Essa reserva já virou um pedido'), findsOneWidget);

      await touch(tester, 'Ver o pedido');

      expect(asked, ['order order-1']);
    });

    testWidgets('nobody is in', (tester) async {
      sessions.session.value = null;
      await pumpScreen(tester, screenOf());
      expect(
        find.text('Entre para ver os assentos guardados para você.'),
        findsOneWidget,
      );

      await touch(tester, 'Entrar');

      expect(find.text('Fechar pedido'), findsOneWidget);
    });

    testWidgets('no internet, and the time still runs', (tester) async {
      holds.priceFailures.add(const OfflineFailure());
      await pumpScreen(tester, screenOf());
      expect(find.text('Sem internet'), findsOneWidget);
      expect(find.byType(DeadlineStrip), findsOneWidget);

      await touch(tester, 'Tentar de novo');

      expect(find.text('Sem internet'), findsNothing);
      expect(find.text('Fechar pedido'), findsOneWidget);
    });

    testWidgets('the hold is not of this person', (tester) async {
      holds
        ..open.value = const {}
        ..priceFailures.add(_notFound);
      await pumpScreen(tester, screenOf());
      expect(find.text('Reserva não encontrada.'), findsOneWidget);

      await touch(tester, 'Ver eventos');

      expect(asked, ['events']);
    });
  });
}
