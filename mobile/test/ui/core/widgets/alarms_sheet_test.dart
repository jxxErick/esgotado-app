import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/alarms_sheet.dart';

import '../../for_everyone.dart';

void main() {
  testForEveryone(
    'the sheet of the alarms',
    () => const Scaffold(
      body: Align(alignment: .bottomCenter, child: AlarmsSheet()),
    ),
  );

  Future<bool?> answer(WidgetTester tester, Future<void> Function() act) async {
    bool? isWanted;
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => isWanted = await explainAlarms(context),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('“Alarmes e lembretes”'), findsOneWidget);
    await act();
    await tester.pumpAndSettle();
    expect(find.byType(AlarmsSheet), findsNothing);
    return isWanted;
  }

  testWidgets('leads to the settings, or leaves it as it is', (tester) async {
    expect(
      await answer(tester, () => tester.tap(find.text('Abrir os ajustes'))),
      isTrue,
    );
    expect(
      await answer(tester, () => tester.tap(find.text('Deixar assim'))),
      isFalse,
    );
  });

  testWidgets('putting it away is a no', (tester) async {
    expect(
      await answer(tester, () => tester.tapAt(const Offset(10, 10))),
      isFalse,
    );
  });
}
