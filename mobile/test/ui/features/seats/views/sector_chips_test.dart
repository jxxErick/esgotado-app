import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/domain/models/money.dart';
import 'package:soldout/domain/models/sector.dart';
import 'package:soldout/ui/core/money_words.dart';
import 'package:soldout/ui/features/seats/views/sector_chips.dart';

import '../../../for_everyone.dart';

void main() {
  const sectors = [
    Sector(id: 'box', name: 'Camarote', price: Money(32000)),
    Sector(id: 'floor', name: 'Pista Premium', price: Money(24000)),
    Sector(id: 'stalls', name: 'Cadeira Inferior', price: Money(18000)),
    Sector(id: 'stand', name: 'Arquibancada'),
  ];
  late List<String> opened;

  setUp(() => opened = []);

  Future<void> show(WidgetTester tester, String openId) => pumpScreen(
    tester,
    Scaffold(
      body: SectorChips(
        sectors: sectors,
        openId: openId,
        margins: const .symmetric(horizontal: 16),
        onOpen: opened.add,
      ),
    ),
  );

  testWidgets('only the open one tells its price', (tester) async {
    await show(tester, 'box');

    expect(find.text('Camarote, ${const Money(32000).words}'), findsOneWidget);
    expect(find.text('Pista Premium'), findsOneWidget);
  });

  testWidgets('one with no price has only its name', (tester) async {
    await show(tester, 'stand');

    expect(find.text('Arquibancada'), findsOneWidget);
  });

  testWidgets('a touch opens another one', (tester) async {
    await show(tester, 'box');

    await tester.tap(find.text('Pista Premium'));

    expect(opened, ['floor']);
  });

  testWidgets('the open one comes into sight', (tester) async {
    await show(tester, 'box');
    expect(find.text('Arquibancada').hitTestable(), findsNothing);

    await show(tester, 'stand');
    expect(find.text('Arquibancada').hitTestable(), findsOneWidget);
  });

  testWidgets('and is there from the start', (tester) async {
    await show(tester, 'stand');

    expect(find.text('Arquibancada').hitTestable(), findsOneWidget);
    expect(find.textContaining('Camarote').hitTestable(), findsNothing);
  });
}
