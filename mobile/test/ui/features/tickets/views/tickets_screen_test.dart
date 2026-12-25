import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';

import '../../../for_everyone.dart';

void main() {
  testForEveryone('with no ticket', () => TicketsScreen(onSeeEvents: () {}));

  testWidgets('with no ticket, leads to the events', (tester) async {
    var asked = 0;
    await pumpScreen(tester, TicketsScreen(onSeeEvents: () => asked++));

    await tester.tap(find.text('Ver eventos'));

    expect(asked, 1);
  });
}
