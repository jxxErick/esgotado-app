import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/main_demo.dart' as demo;

import 'support/at_the_bank.dart';
import 'support/on_the_phone.dart';
import 'support/photographer.dart';

/// Journey 1: from the line to the tickets. Here the person stays in the app
/// until the turn comes, and the map opens by itself.
void wholePurchase() =>
    testWidgets('from the line to the tickets', (tester) async {
      await cleanPhone();
      await demo.main();
      await touch(tester, named('Noite do Rock'));
      await touch(tester, find.text('Entrar na fila'));
      await waitFor(find.text('4.812º'));
      await photo(tester, 'fila');

      await touch(tester, find.byTooltip('Voltar'));
      await touch(tester, find.byTooltip('Voltar'));
      await waitFor(_bar);
      await photo(tester, 'barra-fila');
      await touch(tester, find.text('Conta'));
      await touch(tester, find.text('Acelerar a fila'));
      await touch(tester, _bar);
      await waitFor(find.text('Seu passe vale por mais'));

      await touch(tester, find.text('Ver em lista'));
      await touch(tester, named('Cadeira Superior'));
      await touch(tester, find.text('Fileira B'));
      // The others of the demo leave these two for a long while.
      await touch(tester, named('Fileira B, assento 3,'));
      await touch(tester, named('Fileira B, assento 4,'));
      await photo(tester, 'assentos-com-passe');
      await touch(tester, find.text('Reservar 2 assentos'));
      await touch(tester, find.text('Continuar o pagamento'));
      await touch(tester, find.text('Fechar pedido'));
      await openBank(tester);
      await payAtTheBank(tester);
      await touch(tester, find.text('Ver ingressos'));
      await waitFor(named('Noite do Rock, .*, 2 ingressos'));
      await photo(tester, 'carteira-da-fila');
    }, timeout: const Timeout(Duration(minutes: 15)));

/// The one over the tabs. On a slow machine, the turn may come before anybody
/// touches it.
final Finder _bar = find.textContaining(
  RegExp('^(Noite do Rock, na fila|Chegou a sua vez)'),
);
