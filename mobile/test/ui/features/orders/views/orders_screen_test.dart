import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/features/orders/view_models/orders_view_model.dart';
import 'package:soldout/ui/features/orders/views/orders_list.dart';
import 'package:soldout/ui/features/orders/views/orders_screen.dart';

import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_session_repository.dart';
import '../../../../fakes/some_orders.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  // In the hour of the phone, wherever this test runs.
  final now = DateTime(2027, 1, 10, 10, 28);

  /// One of each kind, the newest first.
  final all = [
    someOrder(createdAt: DateTime(2027, 1, 10, 10, 25)),
    someOrder(
      id: 'order-2',
      eventTitle: 'Encontro Nacional de Contadores de Histórias do Sertão',
      total: const Money(1234550),
      status: .confirmed,
      createdAt: DateTime(2027, 1, 9, 21, 4),
    ),
    for (final (index, status) in const <OrderStatus>[
      .refused,
      .expired,
      .refunding,
      .refunded,
      .unknown,
    ].indexed)
      someOrder(
        id: 'order-${index + 3}',
        eventTitle: 'Riso Solto',
        total: const Money(8800),
        status: status,
        createdAt: DateTime(2026, 12, 20 - index, 18, 2),
      ),
    someOrder(
      id: 'order-8',
      eventTitle: 'Forró do Sertão',
      status: .confirmed,
      createdAt: DateTime(2025, 6, 24, 20),
    ),
  ];

  late FakeOrderRepository orders;
  late FakeSessionRepository sessions;
  late List<String> asked;

  setUp(() {
    orders = FakeOrderRepository(orders: all);
    sessions = FakeSessionRepository(whoIsIn: FakeSessionRepository.ana);
    asked = [];
  });

  Widget screenOf() {
    final viewModel = OrdersViewModel(
      orders: orders,
      sessions: sessions,
      clock: ServerClock()..learn(now, trip: Duration.zero),
    );
    addTearDown(viewModel.dispose);
    unawaited(viewModel.load.execute());
    return OrdersScreen(
      viewModel: viewModel,
      onBack: () => asked.add('back'),
      onOpen: (order) => asked.add(order.id),
      onSeeEvents: () => asked.add('events'),
    );
  }

  /// While there is an order to be paid, the list asks again by itself.
  Future<void> show(WidgetTester tester) =>
      pumpScreen(tester, screenOf(), isMoving: true);

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pump();
    await tester.pump();
  }

  group('for everyone:', () {
    testForEveryone('orders of all kinds', isMoving: true, screenOf);
    testForEveryone('no order', () {
      orders.orders = const [];
      return screenOf();
    });
    testForEveryone('the wait', isMoving: true, () {
      orders.delay = Completer<void>().future;
      return screenOf();
    });
    testForEveryone('no internet', () {
      orders.lookFailures.add(const OfflineFailure());
      return screenOf();
    });
    testForEveryone('nobody in', () {
      sessions.session.value = null;
      return screenOf();
    });
  });

  await goldenTest(
    'the orders of the person',
    fileName: 'orders_list',
    builder: () => onBothPhones(width: 360, height: 700, {
      'as they come': OrdersList(
        orders: all,
        now: now,
        failure: null,
        isTryingAgain: false,
        onRefresh: () async {},
        onOpen: (_) {},
      ),
      'with no internet': OrdersList(
        orders: all,
        now: now,
        failure: const OfflineFailure(),
        isTryingAgain: false,
        onRefresh: () async {},
        onOpen: (_) {},
      ),
    }),
  );

  testWidgets('says what, when, how much, and how it went', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester);

    expect(
      tester.getSemantics(find.byType(ListRow).first),
      isSemantics(
        label:
            'Noite do Rock\nPedido de hoje\n'
            'Aguardando pagamento\nR\$\u{a0}267,30',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a touch opens the order', (tester) async {
    await show(tester);

    await touch(tester, 'Noite do Rock');

    expect(asked, ['order-1']);
  });

  testWidgets('an order that is paid meanwhile says so', (tester) async {
    orders.orders = [someOrder()];
    await show(tester);
    expect(find.text('AGUARDANDO PAGAMENTO'), findsOneWidget);

    orders.change('order-1', .confirmed);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(find.text('CONFIRMADO'), findsOneWidget);
    expect(find.text('AGUARDANDO PAGAMENTO'), findsNothing);
  });

  testWidgets('pulling the list asks for a newer one', (tester) async {
    orders.orders = [someOrder(status: .confirmed)];
    await show(tester);
    orders.orders = [
      someOrder(id: 'order-2', eventTitle: 'Riso Solto', status: .confirmed),
      ...orders.orders,
    ];

    await tester.fling(find.text('Noite do Rock'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Riso Solto'), findsOneWidget);
  });

  testWidgets('who never bought has somewhere to go', (tester) async {
    orders.orders = const [];
    await show(tester);
    expect(find.text('Você ainda não fez nenhum pedido.'), findsOneWidget);

    await touch(tester, 'Ver eventos');

    expect(asked, ['events']);
  });

  testWidgets('with no internet, says so and tries again', (tester) async {
    orders.lookFailures.addAll(const [OfflineFailure(), OfflineFailure()]);
    await show(tester);
    expect(find.text('Sem internet'), findsOneWidget);

    await touch(tester, 'Tentar de novo');
    expect(find.text('Sem internet'), findsOneWidget);

    await touch(tester, 'Tentar de novo');
    expect(find.text('Sem internet'), findsNothing);
    expect(find.text('Noite do Rock'), findsOneWidget);
  });

  testWidgets('when the internet falls, the list stays there', (tester) async {
    await show(tester);
    orders.lookFailures.add(const OfflineFailure());
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(
      find.text('Os pedidos podem ter mudado desde a última vez.'),
      findsOneWidget,
    );
    expect(find.text('Noite do Rock'), findsOneWidget);

    await touch(tester, 'Tentar de novo');
    expect(find.text('Sem internet'), findsNothing);
  });

  testWidgets('who is not in comes in right there', (tester) async {
    sessions.session.value = null;
    await show(tester);
    expect(find.text('Entre para ver os seus pedidos.'), findsOneWidget);

    await touch(tester, 'Entrar');

    expect(find.text('Noite do Rock'), findsOneWidget);
  });
}
