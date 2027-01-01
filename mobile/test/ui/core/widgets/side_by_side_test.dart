import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/action_button.dart';
import 'package:soldout/ui/core/widgets/side_by_side.dart';

import '../../for_everyone.dart';

void main() {
  Future<List<Rect>> show(
    WidgetTester tester,
    List<String> labels, {
    double scale = 1,
  }) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Center(
          child: SideBySide(
            children: [
              for (final label in labels)
                ActionButton(label: label, kind: .secondary, onPressed: () {}),
            ],
          ),
        ),
      ),
      scale: scale,
    );
    return [
      for (final label in labels)
        tester.getRect(find.widgetWithText(ActionButton, label)),
    ];
  }

  testWidgets('a label with two lines makes the other button as high', (
    tester,
  ) async {
    final [one, two] = await show(tester, [
      'Cortar a internet',
      'Trabalhar na portaria',
    ]);

    expect(two.height, greaterThan(52));
    expect(one.size, two.size);
    expect(one.top, two.top);
    expect(one.right, lessThan(two.left));
  });

  testWidgets('with no room for the words, one goes above the other', (
    tester,
  ) async {
    for (final (labels, scale) in [
      (['Cortar a internet', 'Acelerar a fila', 'Voltar a comprar'], 1.0),
      (['Ver ingressos', 'Tentar de novo'], 1.5),
    ]) {
      final rects = await show(tester, labels, scale: scale);

      for (final [above, below] in [
        for (var i = 1; i < rects.length; i++) [rects[i - 1], rects[i]],
      ]) {
        expect(above.bottom, lessThan(below.top), reason: '$labels');
        expect(above.width, below.width, reason: '$labels');
      }
    }
  });
}
