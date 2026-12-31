import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/order.dart';
import 'package:soldout/domain/models/pending_item.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/domain/use_cases/check_pending_use_case.dart';
import 'package:soldout/ui/core/date_words.dart';
import 'package:soldout/ui/core/widgets/adaptive_tabs.dart';
import 'package:soldout/ui/features/pending/view_models/pending_view_model.dart';
import 'package:soldout/ui/features/pending/views/pending_bar.dart';
import 'package:soldout/ui/features/pending/views/pending_strip.dart';

import '../../../../fakes/fake_hold_repository.dart';
import '../../../../fakes/fake_order_repository.dart';
import '../../../../fakes/fake_pending_repository.dart';
import '../../../../fakes/fake_ticket_repository.dart';
import '../../../../fakes/fake_waiting_room_repository.dart';
import '../../../../fakes/line_follower.dart';
import '../../../../fakes/some_orders.dart';
import '../../../../fakes/some_pending.dart';
import '../../../../fakes/some_seats.dart';
import '../../../../fakes/some_spots.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  /// As in the drawing, 6:12 before the end.
  final now = DateTime.utc(2027, 1, 10, 13, 27, 48);
  final seats = somePending(
    id: 'hold-9',
    kind: .hold,
    eventId: 'event-9',
    eventTitle: 'Encontro Nacional de Contadores de Histórias do Sertão',
    expiresAt: DateTime.utc(2027, 1, 10, 13, 36),
  );

  late FakeOrderRepository orders;
  late FakePendingRepository pending;
  late FakeWaitingRoomRepository line;
  late List<String> asked;

  /// About a quarter of an hour before the turn.
  final place = somePlace(
    turnAt: now.add(const Duration(minutes: 16)),
    heardAt: now,
  );
  final pass = somePass(expiresAt: now.add(const Duration(minutes: 15)));

  void start() {
    line = FakeWaitingRoomRepository();
    orders = FakeOrderRepository(orders: [someOrder()]);
    pending = FakePendingRepository(items: [somePending()]);
    asked = [];
  }

  setUp(start);

  /// Over the tabs, where it lives.
  Widget screenOf({List<PendingItem>? items, DateTime? at}) {
    pending.items = items ?? pending.items;
    final clock = ServerClock()..learn(at ?? now, trip: Duration.zero);
    final viewModel = PendingViewModel(
      pending: pending,
      check: CheckPendingUseCase(
        pending: pending,
        holds: FakeHoldRepository()..truth = someHold(id: 'hold-9'),
        orders: orders,
        tickets: FakeTicketRepository(),
        followLine: lineFollower(line: line, pending: pending),
        clock: clock,
      ),
      clock: clock,
    );
    addTearDown(viewModel.dispose);
    return AdaptiveTabs(
      tabs: const [
        (icon: .events, label: 'Eventos'),
        (icon: .tickets, label: 'Ingressos'),
        (icon: .account, label: 'Conta'),
      ],
      current: 0,
      onSelected: (_) {},
      overTabs: PendingBar(
        viewModel: viewModel,
        onOpen: (item) => asked.add(item.id),
      ),
      child: const Scaffold(body: Text('a tela da aba')),
    );
  }

  /// The bank may answer at any time, so the bar asks for as long as it is
  /// there, and never settles.
  Future<void> show(WidgetTester tester, {List<PendingItem>? items}) =>
      pumpScreen(tester, screenOf(items: items), isMoving: true);

  group('for everyone:', () {
    testForEveryone('a Pix to pay', isMoving: true, screenOf);
    testForEveryone(
      'more than one thing',
      isMoving: true,
      () => screenOf(items: [somePending(), seats]),
    );
    testForEveryone(
      'after the time to pay',
      isMoving: true,
      () => screenOf(at: DateTime.utc(2027, 1, 10, 13, 34)),
    );
    testForEveryone('something that ended', isMoving: true, () {
      orders.change('order-1', .refunding);
      return screenOf();
    });
    testForEveryone(
      'a place in a line',
      isMoving: true,
      () => screenOf(items: [somePendingPlace(place)]),
    );
    testForEveryone(
      'the turn, and other things',
      isMoving: true,
      () => screenOf(items: [somePendingPass(pass), somePending(), seats]),
    );
    testForEveryone('a turn that was lost', isMoving: true, () {
      line.answers = [Ok(someLostTurn())];
      return screenOf(items: [somePendingPass(pass)]);
    });
    testForEveryone('nothing', () => screenOf(items: const []));
  });

  await goldenTest(
    'the bar of what was left halfway',
    fileName: 'pending_strip',
    builder: () => onBothPhones(width: 360, {
      'a Pix': PendingStrip(
        icon: .bank,
        words: 'Pague o Pix',
        detail: 'R\$\u{a0}267,30 · Noite do Rock',
        left: const Duration(minutes: 6, seconds: 12),
        news: null,
        onTap: () {},
      ),
      'seats, and one more thing': PendingStrip(
        icon: .tickets,
        words: '2 assentos guardados',
        detail: seats.eventTitle,
        left: const Duration(minutes: 8, seconds: 41),
        others: 1,
        news: null,
        onTap: () {},
      ),
      'a line': PendingStrip(
        icon: .tickets,
        words: 'Noite do Rock, na fila',
        detail: 'Sua vez por volta das 10:20',
        place: place,
        news: null,
        onTap: () {},
      ),
      'the end': PendingStrip(
        icon: .info,
        words: 'O tempo da reserva acabou',
        detail: 'Noite do Rock',
        news: null,
        onTap: () {},
      ),
    }),
  );

  testWidgets('says what is left to do, with the time that runs', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('Pague o Pix'), findsOneWidget);
    expect(find.text('6:10'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('6:09'), findsOneWidget);
  });

  testWidgets('goes back to it with a touch', (tester) async {
    await show(tester);

    await tester.tap(find.text('Pague o Pix'));

    expect(asked, ['order-1']);
  });

  testWidgets('with more than one, a touch shows them all', (tester) async {
    await show(tester, items: [somePending(), seats]);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('2 assentos guardados'), findsNothing);

    await tester.tap(find.text('Pague o Pix'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Em andamento'), findsOneWidget);
    expect(find.text('2 assentos guardados'), findsOneWidget);

    await tester.tap(find.text('2 assentos guardados'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(asked, ['hold-9']);
    expect(find.text('Em andamento'), findsNothing);
  });

  testWidgets('the ones on the sheet leave it as they end', (tester) async {
    await show(tester, items: [somePending(), seats]);
    await tester.tap(find.text('Pague o Pix'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await pending.forget();
    await tester.pump();

    expect(find.text('Nada mais em andamento.'), findsOneWidget);
  });

  testWidgets('says how it ended, and leaves', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester);
    orders.change('order-1', .confirmed);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(find.text('Pagamento aprovado'), findsOneWidget);
    expect(find.text('Pague o Pix'), findsNothing);
    // Whoever cannot see it is told of it.
    expect(
      tester.getSemantics(find.byType(PendingStrip)),
      isSemantics(
        label: 'Pagamento aprovado. Noite do Rock',
        isButton: true,
        isLiveRegion: true,
      ),
    );

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(PendingStrip), findsNothing);
    semantics.dispose();
  });

  testWidgets('is heard as a whole, once, without a clock that never stops', (
    tester,
  ) async {
    Matcher isTheBar({required bool isSaid}) => isSemantics(
      label:
          'Pague o Pix. R\$\u{a0}267,30 · Noite do Rock. '
          'Falta cerca de 6 minutos',
      isButton: true,
      hasTapAction: true,
      isLiveRegion: isSaid,
    );
    final semantics = tester.ensureSemantics();
    await show(tester, items: []);

    // Whoever sees it knows at once that something was left halfway.
    await pending.keep(somePending());
    await tester.pump();
    final strip = find.byType(PendingStrip);
    expect(tester.getSemantics(strip), isTheBar(isSaid: true));

    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSemantics(strip), isTheBar(isSaid: false));
    semantics.dispose();
  });

  group('the line', () {
    late List<Object?> vibrations;

    setUp(() {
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

    testWidgets('says the place and the hour, and not how long is left', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final hour = place.turnAt.hourWords;
      await show(tester, items: [somePendingPlace(place)]);

      expect(find.text('Noite do Rock, na fila'), findsOneWidget);
      expect(find.text('Sua vez por volta das $hour'), findsOneWidget);
      expect(find.text('4.812º'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(PendingStrip)),
        isSemantics(
          label:
              'Noite do Rock, na fila. Sua vez por volta das $hour. '
              'Você é o número 4.812 da fila',
          isButton: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('that comes to an end is felt in the hand, once', (
      tester,
    ) async {
      line.answers = [Ok(pass)];
      await show(tester, items: [somePendingPlace(place)]);
      expect(vibrations, isEmpty);

      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(find.text('Chegou a sua vez'), findsOneWidget);
      expect(find.text('Noite do Rock'), findsOneWidget);
      expect(find.text('14:28'), findsOneWidget);
      expect(vibrations, ['HapticFeedbackType.successNotification']);

      await tester.pump(const Duration(minutes: 1));
      expect(vibrations, hasLength(1));
      await tester.tap(find.text('Chegou a sua vez'));
      expect(asked, ['event-1']);
    });

    testWidgets('comes after what runs out of time', (tester) async {
      await show(
        tester,
        items: [
          somePendingPlace(place),
          somePending(eventId: 'event-2'),
        ],
      );
      expect(find.text('Pague o Pix'), findsOneWidget);

      await tester.tap(find.text('Pague o Pix'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Noite do Rock, na fila'), findsOneWidget);
      expect(find.text('4.812º'), findsOneWidget);
    });
  });

  testWidgets('asks nothing under another screen', (tester) async {
    await show(tester);
    final tabs = tester.element(find.byType(PendingBar));
    Navigator.of(tabs)
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    final looks = orders.looks;

    await tester.pump(const Duration(minutes: 1));
    expect(orders.looks, looks);

    Navigator.of(tabs).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(orders.looks, looks + 1);
  });

  testWidgets('an order that this phone does not know leaves the bar', (
    tester,
  ) async {
    await show(tester);
    orders.change('order-1', OrderStatus.unknown);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(PendingStrip), findsNothing);
  });
}
