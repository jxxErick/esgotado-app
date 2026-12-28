import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:soldout/ui/core/widgets/two_way_choice.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  Widget choice({
    bool isHalf = false,
    ValueChanged<bool>? onChosen,
    bool isLocked = false,
  }) => TwoWayChoice(
    first: (value: false, label: 'Inteira'),
    second: (value: true, label: 'Meia'),
    chosen: isHalf,
    onChosen: isLocked ? null : onChosen ?? (_) {},
  );

  await goldenTest(
    'one of two',
    fileName: 'two_way_choice',
    builder: () => onBothPhones({
      'the first': choice(),
      'the second': choice(isHalf: true),
      'made for good': choice(isLocked: true),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: choice(),
      ),
    }),
  );

  await goldenTest(
    'one of two, with the keyboard on it',
    fileName: 'two_way_choice_focused',
    whilePerforming: (tester) async {
      final focus = FocusManager.instance
        ..highlightStrategy = .alwaysTraditional;
      Focus.of(tester.element(find.text('Inteira').first)).requestFocus();
      await tester.pumpAndSettle();
      return () async => focus.highlightStrategy = .automatic;
    },
    builder: () => onBothPhones({'the first': choice()}),
  );

  Future<List<bool>> pump(WidgetTester tester, {bool isLocked = false}) async {
    final chosen = <bool>[];
    var isHalf = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(.android),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => choice(
              isHalf: isHalf,
              isLocked: isLocked,
              onChosen: (value) => setState(() {
                isHalf = value;
                chosen.add(value);
              }),
            ),
          ),
        ),
      ),
    );
    return chosen;
  }

  testWidgets('changes with a touch, and not twice to the same', (
    tester,
  ) async {
    final chosen = await pump(tester);

    await tester.tap(find.text('Meia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inteira'));

    expect(chosen, [true, false]);
  });

  testWidgets('says which of the two it is', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    expect(
      tester.getSemantics(find.text('Inteira')),
      isSemantics(
        label: 'Inteira',
        isInMutuallyExclusiveGroup: true,
        isChecked: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Meia')),
      isSemantics(label: 'Meia', isChecked: false, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('goes from one to the other with the keyboard', (tester) async {
    final chosen = await pump(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);

    expect(chosen, [true]);
  });

  testWidgets('stays as it is when it cannot change', (tester) async {
    final semantics = tester.ensureSemantics();
    final chosen = await pump(tester, isLocked: true);

    await tester.tap(find.text('Meia'), warnIfMissed: false);

    expect(chosen, isEmpty);
    expect(
      tester.getSemantics(find.text('Meia')),
      isSemantics(isEnabled: false, hasTapAction: false),
    );
    semantics.dispose();
  });
}
