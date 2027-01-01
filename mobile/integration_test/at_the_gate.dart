import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/main_demo.dart' as demo;
import 'package:soldout/ui/core/widgets/action_button.dart';

import 'support/on_the_phone.dart';
import 'support/photographer.dart';

/// Journey 4: a ticket goes in only once. And when the answer gets lost on the
/// way, whoever is at the door is told so, and then what to look at.
void atTheGate() => testWidgets('a ticket goes in only once', (tester) async {
  await cleanPhone();
  await demo.main();
  await touch(tester, find.text('Conta'));
  await touch(tester, find.text('Trabalhar na portaria'));
  await touch(tester, find.text('Noite do Rock'));
  await waitFor(find.byType(EditableText));
  await tester.enterText(find.byType(EditableText), 'Portão B');
  FocusManager.instance.primaryFocus?.unfocus();
  await waitFor(find.text('Começar a ler'));
  await photo(tester, 'portaria');

  await touch(tester, find.text('Começar a ler'));
  await touch(tester, _ticket('Inteira'));
  await waitFor(find.text('VÁLIDO'));
  await photo(tester, 'portaria-valido');
  await touch(tester, _ticket('Inteira'));
  await waitFor(find.text('JÁ USADO'));
  expect(find.text('pelo Portão B'), findsOneWidget);
  await photo(tester, 'portaria-usado');

  await touch(tester, _ticket('Sem resposta'));
  await waitFor(find.text('SEM RESPOSTA'));
  await touch(tester, _ticket('Sem resposta'));
  await waitFor(find.text('CONFIRA'));
  await photo(tester, 'portaria-confira');

  await touch(tester, find.byTooltip('Fechar'));
  await waitFor(find.text('Começar a ler'));
}, timeout: const Timeout(Duration(minutes: 10)));

/// One that may be held up to the camera. Right after it was, it is off.
Finder _ticket(String label) => find.byWidgetPredicate(
  (it) => it is ActionButton && it.label == label && it.onPressed != null,
  description: 'the ticket "$label", ready to be read',
);
