import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/labeled_field.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  await goldenTest(
    'every state of the field',
    fileName: 'labeled_field',
    builder: () => onBothPhones({
      'empty': const LabeledField(label: 'Nome deste portão'),
      'filled': LabeledField(
        label: 'Nome deste portão',
        controller: TextEditingController(text: 'Portão A'),
      ),
      'refused': LabeledField(
        label: 'Cupom',
        controller: TextEditingController(text: 'ROCK10'),
        error: 'Este cupom venceu em 20 de dezembro. Tente outro.',
      ),
      'with an action': LabeledField(
        label: 'Código do cupom',
        controller: TextEditingController(text: 'ROCK10'),
        action: ActionButton(
          label: 'Aplicar',
          kind: .secondary,
          height: AppSizes.field,
          onPressed: () {},
        ),
      ),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: LabeledField(
          label: 'Nome deste portão',
          controller: TextEditingController(text: 'Portão A'),
        ),
      ),
    }),
  );

  await goldenTest(
    'the field that is being typed in',
    fileName: 'labeled_field_focused',
    pumpBeforeTest: pumpOnce,
    whilePerforming: (tester) async {
      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      return null;
    },
    builder: () => onBothPhones({'empty': const LabeledField(label: 'Cupom')}),
  );

  testWidgets('a screen reader hears the name, the text and the error as one', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: Scaffold(
          body: LabeledField(
            label: 'Cupom',
            controller: TextEditingController(text: 'ROCK10'),
            error: 'Este cupom venceu.',
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(TextField)),
      isSemantics(
        label: 'Cupom\nEste cupom venceu.',
        value: 'ROCK10',
        isTextField: true,
        hasTapAction: true,
        // Told as soon as it comes up.
        isLiveRegion: true,
      ),
    );
  });
}
