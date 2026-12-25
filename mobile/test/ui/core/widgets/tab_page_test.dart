import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/tab_page.dart';

import '../../for_everyone.dart';

void main() {
  testWidgets('a screen reader can jump to the title', (tester) async {
    await pumpScreen(tester, const TabPage(title: 'Conta', children: []));

    expect(
      tester.getSemantics(find.text('CONTA')),
      isSemantics(label: 'Conta', isHeader: true),
    );
  });

  for (final (screen, margin, column) in const [
    (360.0, 16.0, 328.0),
    (600.0, 24.0, 552.0),
    (1000.0, 180.0, 640.0),
  ]) {
    testWidgets('on ${screen.toInt()} dp, the column is ${column.toInt()} wide '
        'and in the middle', (tester) async {
      await pumpScreen(
        tester,
        const TabPage(title: 'Conta', children: [Placeholder()]),
        size: Size(screen, 640),
      );

      final piece = tester.getRect(find.byType(Placeholder));
      expect(piece.left, margin);
      expect(piece.width, column);
    });
  }

  testWidgets('on a phone lying down, dodges the camera', (tester) async {
    tester.view.padding = const FakeViewPadding(left: 44);
    await pumpScreen(
      tester,
      const TabPage(title: 'Conta', children: [Placeholder()]),
      size: const Size(640, 360),
    );

    final piece = tester.getRect(find.byType(Placeholder));
    expect(piece.left, 44 + 24);
    expect(piece.right, 640 - 24);
  });

  testWidgets('its end rolls up to above the bar of the system', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    await pumpScreen(
      tester,
      const TabPage(
        title: 'Conta',
        children: [SizedBox(height: 900), Text('o fim')],
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text('o fim')).bottom, lessThan(640 - 48));
  });
}
