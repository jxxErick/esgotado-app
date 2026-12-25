import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/paper_chip.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}

  await goldenTest(
    'the chips',
    fileName: 'paper_chip',
    builder: () => onBothPhones({
      'one of many': Row(
        spacing: 8,
        children: [
          PaperChip(label: 'Tudo', isSelected: true, onPressed: touch),
          PaperChip(label: 'Show', isSelected: false, onPressed: touch),
          PaperChip(label: 'Festival', isSelected: false, onPressed: touch),
        ],
      ),
      'opens something': Align(
        alignment: Alignment.centerLeft,
        child: PaperChip(
          label: 'Recife',
          before: .place,
          after: .options,
          onPressed: touch,
        ),
      ),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: Align(
          alignment: Alignment.centerLeft,
          child: PaperChip(
            label: 'São José do Rio Preto',
            before: .place,
            after: .options,
            onPressed: touch,
          ),
        ),
      ),
    }),
  );

  testWidgets('tells whether it is the one', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Row(
          children: [
            PaperChip(label: 'Tudo', isSelected: true, onPressed: touch),
            PaperChip(label: 'Show', isSelected: false, onPressed: touch),
            PaperChip(label: 'Recife', onPressed: touch),
          ],
        ),
      ),
    );

    for (final (label, isSelected) in [
      ('Tudo', true),
      ('Show', false),
      ('Recife', null),
    ]) {
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(
          label: label,
          isButton: true,
          hasSelectedState: isSelected != null,
          isSelected: isSelected ?? false,
        ),
      );
    }
  });

  testWidgets('is larger to the finger than to the eyes', (tester) async {
    var touches = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(
          child: PaperChip(label: 'Show', onPressed: () => touches++),
        ),
      ),
    );
    final paper = tester.getRect(
      find.descendant(
        of: find.byType(PaperChip),
        matching: find.byType(Material),
      ),
    );

    await tester.tapAt(paper.topCenter - const Offset(0, 5));

    expect(paper.height, 36);
    expect(touches, 1);
  });
}
