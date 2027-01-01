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
      'a part of the page': LabeledField(
        label: 'Nome do portão',
        help: 'Aparece para quem ler o mesmo ingresso em outro portão.',
        isSection: true,
        controller: TextEditingController(text: 'Portão B'),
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

  for (final scale in const [1.0, 1.3]) {
    testWidgets('what is wrong shows over the keyboard, letters × $scale', (
      tester,
    ) async {
      const wrong = 'Este cupom venceu em 20 de dezembro. Tente outro.';
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Widget form({String? error}) => MaterialApp(
        theme: AppTheme.of(.android),
        home: Scaffold(
          body: ListView(
            children: [
              const SizedBox(height: 400),
              LabeledField(label: 'Cupom', error: error),
              const SizedBox(height: 400),
            ],
          ),
        ),
      );
      await tester.pumpWidget(form());

      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      await tester.pumpWidget(form(error: wrong));
      await tester.pumpAndSettle();

      expect(tester.getBottomLeft(find.text(wrong)).dy, lessThan(640 - 320));
    });
  }

  testWidgets('takes no more than it was told to', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: const Scaffold(body: LabeledField(label: 'Nome', longest: 4)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'Ana1');
    expect(find.text('Ana1'), findsOneWidget);

    // Four drawings, and eight letters for the server.
    await tester.enterText(find.byType(TextField), '🎸🎸🎸🎸');
    expect(find.text('Ana1'), findsOneWidget);
  });

  testWidgets('a screen reader hears the name, the text and the error as one', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: Scaffold(
          body: LabeledField(
            label: 'Cupom',
            help: 'Vale para todos os ingressos.',
            controller: TextEditingController(text: 'ROCK10'),
            error: 'Este cupom venceu.',
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(TextField)),
      isSemantics(
        label: 'Cupom\nVale para todos os ingressos.\nEste cupom venceu.',
        value: 'ROCK10',
        isTextField: true,
        hasTapAction: true,
        // Told as soon as it comes up.
        isLiveRegion: true,
      ),
    );
  });
}
