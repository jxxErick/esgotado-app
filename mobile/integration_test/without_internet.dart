import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/main_demo.dart' as demo;

import 'support/on_the_phone.dart';
import 'support/photographer.dart';

/// Journey 2: at the door there is no signal, and the app had been closed. The
/// tickets open all the same, and so does the last list of events.
void withoutInternet() =>
    testWidgets('the tickets open without internet', (tester) async {
      await cleanPhone();
      await demo.main();
      await waitFor(named('Noite do Rock'));
      await touch(tester, find.text('Conta'));
      await touch(tester, find.text('Entrar'));
      await waitFor(find.text('Sair deste aparelho'));
      await touch(tester, find.text('Ingressos'));
      await waitFor(named('Guardados neste aparelho'));
      await photo(tester, 'carteira');

      await touch(tester, find.text('Conta'));
      await touch(tester, find.text('Cortar a internet'));
      await waitFor(find.text('Ligar a internet'));
      await closeApp(tester);
      await demo.main();
      await waitFor(find.text('Sem internet'));
      await waitFor(named('Última lista'));
      await photo(tester, 'eventos-sem-internet');

      await touch(tester, find.text('Ver ingressos'));
      await waitFor(named('Guardados neste aparelho'));
      expect(find.text('Sem internet'), findsNothing);
      await touch(tester, named('Riso Solto'));
      await waitFor(find.bySemanticsLabel('QR code do ingresso'));
      expect(find.text('1 de 2'), findsOneWidget);
      await photo(tester, 'ingresso-sem-internet');
    }, timeout: const Timeout(Duration(minutes: 10)));
