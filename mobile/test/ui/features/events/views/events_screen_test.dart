import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';

import '../../../for_everyone.dart';

void main() {
  testForEveryone('with nothing on sale', () => const EventsScreen());

  testWidgets('says that nothing is on sale', (tester) async {
    await pumpScreen(tester, const EventsScreen());

    expect(
      find.text('Nenhum evento à venda por enquanto. Volte daqui a pouco!'),
      findsOneWidget,
    );
  });
}
