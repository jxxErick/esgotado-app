import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/seat_map.dart';
import 'package:soldout/domain/models/seat_situation.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/features/seats/views/seat_list.dart';
import 'package:soldout/ui/features/seats/views/seat_number.dart';

import '../../../../fakes/some_seats.dart';
import '../../../for_everyone.dart';
import '../../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}
  const price = Money(18000);

  final numbers = Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (number, situation) in <(int, SeatSituation)>[
        (1, .free),
        (7, .chosen),
        (8, .kept),
        (9, .held),
        (12, .sold),
        (118, .free),
        (120, .chosen),
      ])
        SeatNumber(
          number: number,
          situation: situation,
          label: 'Fileira C, assento $number',
          onTap: touch,
        ),
    ],
  );
  await goldenTest(
    'the numbers of a row',
    fileName: 'seat_number',
    builder: () => onBothPhones({
      'every situation': numbers,
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: numbers,
      ),
    }),
  );

  late List<String> touched;
  setUp(() => touched = []);

  /// The [mine] ones are of the person. When it is there already, it changes.
  Future<void> show(
    WidgetTester tester,
    SectorSeats seats, {
    Set<String> mine = const {},
  }) => pumpScreen(
    tester,
    Scaffold(
      body: SeatList(
        seats: seats,
        price: price,
        situationOf: (seat) => switch (seat.status) {
          _ when mine.contains('${seat.row}${seat.number}') => .chosen,
          .available => .free,
          .held => .held,
          .sold || .unknown => .sold,
        },
        onTouch: (seat) => touched.add('${seat.row}${seat.number}'),
      ),
    ),
  );

  /// The numbers in sight, from the first row to the last.
  List<int> numbersOf(WidgetTester tester) => [
    for (final it in tester.widgetList<SeatNumber>(find.byType(SeatNumber)))
      it.number,
  ];

  SeatNumber numberOf(WidgetTester tester, int number) => tester
      .widgetList<SeatNumber>(find.byType(SeatNumber))
      .singleWhere((it) => it.number == number);

  final sector = wideSector(
    'stalls',
    rows: 30,
    seatsPerRow: 5,
    statuses: {
      for (var number = 1; number <= 5; number++) 'A$number': .sold,
      'B1': .held,
      'B4': .sold,
    },
  );

  testWidgets('opens the first row with room, and only what is free in it', (
    tester,
  ) async {
    await show(tester, sector);

    expect(numbersOf(tester), [2, 3, 5]);
    expect(find.text('nenhum livre'), findsOneWidget);
    expect(find.text('3 livres'), findsOneWidget);
    // Above the open one, and still in sight.
    expect(find.text('Fileira A').hitTestable(), findsOneWidget);
    expect(
      tester.getRect(find.text('nenhum livre')).right,
      tester.getRect(find.text('3 livres')).right,
    );
  });

  testWidgets('opens the row of the person, wherever it is', (tester) async {
    await show(tester, sector, mine: {'T2'});

    expect(numbersOf(tester), [1, 2, 3, 4, 5]);
    expect(find.text('Fileira T').hitTestable(), findsOneWidget);
    expect(find.text('Fileira S').hitTestable(), findsOneWidget);
    expect(find.text('Fileira B').hitTestable(), findsNothing);
  });

  testWidgets('with nothing free, no row opens', (tester) async {
    final full = wideSector(
      'stalls',
      rows: 1,
      seatsPerRow: 2,
      statuses: {'A1': .sold, 'A2': .held},
    );
    await show(tester, full);

    await tester.tap(find.text('Fileira A'));
    await tester.pumpAndSettle();

    expect(numbersOf(tester), isEmpty);
  });

  testWidgets('a row opens and closes, and the others do not mind', (
    tester,
  ) async {
    await show(tester, sector);

    await tester.tap(find.text('Fileira C'));
    await tester.pumpAndSettle();
    expect(numbersOf(tester), [2, 3, 5, 1, 2, 3, 4, 5]);

    await tester.tap(find.text('Fileira B'));
    await tester.pumpAndSettle();
    expect(numbersOf(tester), [1, 2, 3, 4, 5]);
  });

  testWidgets('a touch on a number is for its seat', (tester) async {
    await show(tester, sector);

    await tester.tap(find.text('3'));
    await tester.tap(find.text('5'));

    expect(touched, ['B3', 'B5']);
  });

  testWidgets('what somebody takes stays where it is, until the row closes', (
    tester,
  ) async {
    await show(tester, sector);
    final before = tester.getRect(find.text('5'));

    final later = wideSector(
      'stalls',
      rows: 30,
      seatsPerRow: 5,
      statuses: {'B1': .held, 'B3': .held, 'B4': .available},
    );
    await show(tester, later);
    expect(numbersOf(tester), [2, 3, 5]);
    expect(numberOf(tester, 3).situation, SeatSituation.held);
    expect(tester.getRect(find.text('5')), before);

    await tester.tap(find.text('Fileira B'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fileira B'));
    await tester.pumpAndSettle();
    expect(numbersOf(tester), [2, 4, 5]);
  });

  testWidgets('a seat that the person gets is there, even in an open row', (
    tester,
  ) async {
    await show(tester, sector);

    await show(tester, sector, mine: {'B1'});

    expect(numbersOf(tester), [1, 2, 3, 5]);
    expect(numberOf(tester, 1).situation, SeatSituation.chosen);
  });

  testWidgets('says the whole of it to who listens', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, sector, mine: {'B3'});

    expect(
      tester.getSemantics(find.text('Fileira B')),
      isSemantics(
        label: 'Fileira B\n3 livres',
        isButton: true,
        hasExpandedState: true,
        isExpanded: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Fileira C')),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    // Nothing happens to this one.
    expect(
      tester.getSemantics(find.text('Fileira A')),
      isSemantics(label: 'Fileira A\nnenhum livre', isButton: false),
    );
    expect(
      tester.getSemantics(find.text('2')),
      isSemantics(
        label: 'Fileira B, assento 2, ${price.words}, livre',
        isButton: true,
        isSelected: false,
      ),
    );
    expect(
      tester.getSemantics(find.text('3')),
      isSemantics(
        label: 'Fileira B, assento 3, ${price.words}, sua escolha',
        isSelected: true,
      ),
    );
    semantics.dispose();
  });
}
