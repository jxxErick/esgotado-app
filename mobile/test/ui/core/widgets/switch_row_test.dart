import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/switch_row.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  Widget row({required bool? isOn, ValueChanged<bool>? onChanged}) => SwitchRow(
    label: 'O dia do evento',
    support: 'Toca 3 horas antes de começar',
    isOn: isOn,
    onChanged: onChanged ?? (_) {},
  );

  await goldenTest(
    'the switch of each system',
    fileName: 'switch_row',
    builder: () => onBothPhones({
      'on': row(isOn: true),
      'off': row(isOn: false),
      'not known yet': row(isOn: null),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: row(isOn: true),
      ),
    }),
  );

  Future<List<bool>> pump(WidgetTester tester, {required bool? isOn}) async {
    final changes = <bool>[];
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(
          child: row(isOn: isOn, onChanged: changes.add),
        ),
      ),
    );
    return changes;
  }

  testWidgets('any point of the line turns it', (tester) async {
    for (final isOn in [true, false]) {
      final changes = await pump(tester, isOn: isOn);

      await tester.tap(find.text('O dia do evento'));
      await tester.tap(find.byType(Switch));

      expect(changes, [!isOn, !isOn]);
    }
  });

  testWidgets('is only one thing to whoever listens, or uses the keys', (
    tester,
  ) async {
    final changes = await pump(tester, isOn: false);

    expect(
      tester.getSemantics(find.byType(Switch)),
      isSemantics(
        label: 'O dia do evento\nToca 3 horas antes de começar',
        hasToggledState: true,
        isToggled: false,
        hasTapAction: true,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, [true]);
  });

  testWidgets('until it is known, there is nothing to touch', (tester) async {
    final changes = await pump(tester, isOn: null);

    await tester.tap(find.text('O dia do evento'), warnIfMissed: false);

    expect(find.byType(Switch), findsNothing);
    expect(changes, isEmpty);
  });
}
