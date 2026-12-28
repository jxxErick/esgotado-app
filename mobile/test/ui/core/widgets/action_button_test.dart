import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}

  await goldenTest(
    'every state of the button',
    fileName: 'action_button',
    pumpBeforeTest: pumpNTimes(2, const Duration(milliseconds: 400)),
    builder: () => onBothPhones({
      'primary': ActionButton(label: 'Reservar 2 assentos', onPressed: touch),
      'secondary': ActionButton(
        label: 'Ver eventos',
        kind: .secondary,
        onPressed: touch,
      ),
      'with an icon': ActionButton(
        label: 'Copiar código Pix',
        icon: .copy,
        onPressed: touch,
      ),
      'working': ActionButton(
        label: 'Reservar 2 assentos',
        working: 'Reservando…',
        onPressed: touch,
      ),
      'off': const ActionButton(
        label: 'Reservar',
        missing: 'Escolha até 4 assentos.',
        onPressed: null,
      ),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: ActionButton(
          label: 'Continuar o pagamento da reserva',
          onPressed: touch,
        ),
      ),
    }),
  );

  await goldenTest(
    'the button under the finger',
    fileName: 'action_button_pressed',
    whilePerforming: press(find.byType(ActionButton)),
    builder: () => onBothPhones({
      'primary': ActionButton(label: 'Reservar 2 assentos', onPressed: touch),
      'secondary': ActionButton(
        label: 'Ver eventos',
        kind: .secondary,
        onPressed: touch,
      ),
    }),
  );

  await goldenTest(
    'the button that the keyboard is on',
    fileName: 'action_button_focused',
    whilePerforming: (tester) async {
      final label = find.text('Reservar 2 assentos').first;
      Focus.of(tester.element(label)).requestFocus();
      await tester.pumpAndSettle();
      return null;
    },
    builder: () => onBothPhones({
      'primary': ActionButton(label: 'Reservar 2 assentos', onPressed: touch),
    }),
  );

  Future<void> pump(WidgetTester tester, Widget button) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(.android),
      home: Scaffold(body: button),
    ),
  );

  testWidgets('runs what it says', (tester) async {
    var touches = 0;
    await pump(
      tester,
      ActionButton(label: 'Pagar', onPressed: () => touches++),
    );

    await tester.tap(find.text('Pagar'));

    expect(touches, 1);
  });

  testWidgets('takes no touch while working', (tester) async {
    var touches = 0;
    await pump(
      tester,
      ActionButton(
        label: 'Pagar',
        working: 'Pagando…',
        onPressed: () => touches++,
      ),
    );

    expect(find.text('Pagar'), findsNothing);
    await tester.tap(find.text('Pagando…'));

    expect(touches, 0);
  });

  testWidgets('a screen reader tells by itself that the work began', (
    tester,
  ) async {
    await pump(
      tester,
      ActionButton(label: 'Pagar', working: 'Pagando…', onPressed: touch),
    );

    expect(
      tester.getSemantics(find.text('Pagando…')),
      isSemantics(label: 'Pagando…', isLiveRegion: true),
    );
  });

  testWidgets('says what is missing only when it is off', (tester) async {
    const missing = 'Escolha até 4 assentos.';
    await pump(
      tester,
      const ActionButton(label: 'Reservar', missing: missing, onPressed: null),
    );
    expect(find.text(missing), findsOneWidget);

    await pump(
      tester,
      ActionButton(label: 'Reservar', missing: missing, onPressed: touch),
    );
    expect(find.text(missing), findsNothing);
  });
}
