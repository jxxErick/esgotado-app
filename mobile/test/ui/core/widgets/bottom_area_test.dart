import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/bottom_area.dart';

import '../../for_everyone.dart';

void main() {
  Widget withLines(int count) => Scaffold(
    bottomNavigationBar: BottomArea(
      child: Column(
        children: [for (var i = 1; i <= count; i++) Text('linha $i')],
      ),
    ),
  );

  testWidgets('takes only the room that it needs', (tester) async {
    await pumpScreen(tester, withLines(1));

    expect(tester.getSize(find.byType(BottomArea)).height, lessThan(60));
  });

  testWidgets('never takes more than half of the screen, and rolls', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    await pumpScreen(tester, withLines(30));
    expect(tester.getSize(find.byType(BottomArea)).height, 640 / 2);
    expect(find.text('linha 30').hitTestable(), findsNothing);

    await tester.drag(find.byType(BottomArea), const Offset(0, -900));
    await tester.pumpAndSettle();

    final end = find.text('linha 30').hitTestable();
    expect(tester.getRect(end).bottom, lessThan(640 - 48));
  });
}
