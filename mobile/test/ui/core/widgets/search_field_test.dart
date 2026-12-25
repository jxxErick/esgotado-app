import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/search_field.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  SearchField fieldWith(String text, {ValueChanged<String>? onChanged}) =>
      SearchField(
        label: 'Buscar eventos',
        hint: 'Banda, peça, festival…',
        controller: TextEditingController(text: text),
        onChanged: onChanged ?? (_) {},
      );

  await goldenTest(
    'the search',
    fileName: 'search_field',
    builder: () => onBothPhones({
      'empty': fieldWith(''),
      'written': fieldWith('forró'),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: fieldWith('forró'),
      ),
    }),
  );

  testWidgets('one touch wipes it, and says so', (tester) async {
    final heard = <String>[];
    await pumpScreen(
      tester,
      Scaffold(body: fieldWith('forró', onChanged: heard.add)),
    );

    await tester.tap(find.byTooltip('Limpar'));
    await tester.pump();

    expect(heard, ['']);
    expect(find.byTooltip('Limpar'), findsNothing);
  });

  testWidgets('has a name, also with something written', (tester) async {
    for (final text in ['', 'forró']) {
      await pumpScreen(tester, Scaffold(body: fieldWith(text)));

      expect(
        find.semantics.byLabel(RegExp('^Buscar eventos')),
        isSemantics(isTextField: true, value: text),
      );
    }
  });

  testWidgets('is one thing, and the button is another', (tester) async {
    await pumpScreen(tester, Scaffold(body: fieldWith('forró')));

    expect(
      tester.getSemantics(find.byTooltip('Limpar')),
      isSemantics(isButton: true, isTextField: false, tooltip: 'Limpar'),
    );
    expect(
      tester.getSemantics(find.byType(TextField)),
      isSemantics(isTextField: true, isButton: false),
    );
  });
}
