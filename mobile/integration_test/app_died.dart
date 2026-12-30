import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/main_demo.dart' as demo;

import 'support/on_the_phone.dart';
import 'support/photographer.dart';

/// Journey 3: the app dies halfway through the purchase, twice, and nothing is
/// lost. All that is left of it is what it wrote on the phone.
void appDied() =>
    testWidgets('the app dies halfway through the purchase', (tester) async {
      await cleanPhone();
      await demo.main();

      await touch(tester, find.text('Show'));
      await touch(tester, named('Forró do Sertão'));
      await touch(tester, find.text('Escolher assentos'));
      await touch(tester, find.text('Ver em lista'));
      await touch(tester, named('Mezanino'));
      // The others of the demo always buy the same seats, and never this one.
      await touch(tester, named('Fileira A, assento 2,'));
      await touch(tester, find.text('Reservar 1 assento'));
      await touch(tester, find.text('Continuar o pagamento'));
      await touch(tester, find.text('Meia'));
      await waitFor(_half);
      await photo(tester, 'pagamento');

      await closeApp(tester);
      await demo.main();
      await waitFor(find.text('1 assento guardado'));
      await photo(tester, 'barra-reserva');
      await touch(tester, find.text('1 assento guardado'));
      await waitFor(_half);
      await touch(tester, find.text('Fechar pedido'));
      // Only there once the code is.
      await waitFor(find.text('Pagar com outro celular'));
      await photo(tester, 'pix');

      await closeApp(tester);
      await demo.main();
      await waitFor(find.text('Pague o Pix'));
      await photo(tester, 'barra-pix');
      await touch(tester, find.text('Pague o Pix'));
      // The bank of the demo pays by itself, half a minute after the app opens.
      await waitFor(find.text('Ver ingressos'));
      // The stub is still falling.
      await Future<void>.delayed(const Duration(seconds: 2));
      await photo(tester, 'pago');

      await touch(tester, find.byTooltip('Fechar'));
      expect(find.text('Pague o Pix'), findsNothing);
      await touch(tester, find.text('Conta'));
      await touch(tester, find.text('Meus pedidos'));
      await waitFor(find.text('CONFIRMADO'));
      await photo(tester, 'pedidos');
    }, timeout: const Timeout(Duration(minutes: 15)));

/// A seat of R$ 50,00 and its fee, for who pays half.
final Finder _half = find.text('R\$\u{a0}27,50');
