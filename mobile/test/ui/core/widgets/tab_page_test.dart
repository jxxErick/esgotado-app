import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';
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

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text('o fim')).bottom, lessThan(640 - 48));
  });

  testWidgets('even a short one can be pulled, when there is news to ask for', (
    tester,
  ) async {
    var asked = 0;
    await pumpScreen(
      tester,
      TabPage(
        title: 'Ingressos',
        onRefresh: () async => asked++,
        children: const [],
      ),
    );

    await tester.fling(find.text('INGRESSOS'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(asked, 1);
  });

  testWidgets('what moves the screen forward never rolls away', (tester) async {
    await pumpScreen(
      tester,
      const TabPage(
        title: 'Portaria',
        bottom: BottomArea(child: Text('Começar')),
        children: [SizedBox(height: 900), Text('o fim')],
      ),
    );
    expect(find.text('Começar').hitTestable(), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    final bottom = tester.getRect(find.byType(BottomArea));
    expect(bottom.bottom, 640);
    expect(tester.getRect(find.text('o fim')).bottom, lessThan(bottom.top));
  });

  group('the footer', () {
    Future<void> pump(WidgetTester tester, {required double height}) {
      tester.view.padding = const FakeViewPadding(bottom: 48);
      return pumpScreen(
        tester,
        TabPage(
          title: 'Conta',
          footer: const Text('o rodapé'),
          children: [
            SizedBox(height: height),
            const Text('o fim'),
          ],
        ),
      );
    }

    double howMuchRolls(WidgetTester tester) => tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .maxScrollExtent;

    testWidgets('goes down to the end of the screen', (tester) async {
      await pump(tester, height: 100);

      expect(tester.getRect(find.text('o rodapé')).bottom, 640 - 48 - 24);
      expect(howMuchRolls(tester), 0);
    });

    testWidgets('comes after everything when there is no room', (tester) async {
      await pump(tester, height: 900);
      expect(find.text('o rodapé').hitTestable(), findsNothing);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();

      final footer = tester.getRect(find.text('o rodapé'));
      expect(footer.bottom, 640 - 48 - 24);
      expect(footer.top, tester.getRect(find.text('o fim')).bottom + 24);
    });
  });
}
