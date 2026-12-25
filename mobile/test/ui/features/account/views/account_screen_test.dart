import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/account/views/demo_note.dart';

import '../../../for_everyone.dart';

void main() {
  testForEveryone(
    'in the app',
    () => AccountScreen(isDemo: false, onSeeLicenses: () {}),
  );
  testForEveryone(
    'in the demo',
    () => AccountScreen(isDemo: true, onSeeLicenses: () {}),
  );

  testWidgets('only the demo says that it is one', (tester) async {
    await pumpScreen(tester, AccountScreen(isDemo: true, onSeeLicenses: () {}));
    expect(find.byType(DemoNote), findsOneWidget);

    await pumpScreen(
      tester,
      AccountScreen(isDemo: false, onSeeLicenses: () {}),
    );
    expect(find.byType(DemoNote), findsNothing);
  });

  testWidgets('leads to the licenses', (tester) async {
    var asked = 0;
    await pumpScreen(
      tester,
      AccountScreen(isDemo: false, onSeeLicenses: () => asked++),
    );

    final row = find.text('Licenças');
    expect(
      tester.getSemantics(row),
      isSemantics(label: 'Licenças', isButton: true, hasTapAction: true),
    );
    await tester.tap(row);

    expect(asked, 1);
  });
}
