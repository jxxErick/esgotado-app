import 'package:flutter_test/flutter_test.dart';

import 'on_the_phone.dart';

/// The bank takes a moment to make the Pix. This is only there with its code.
Future<void> waitForCharge() => waitFor(find.text('Pagar com outro aparelho'));

/// From the order, once there is something to pay.
Future<void> openBank(WidgetTester tester) async {
  await waitForCharge();
  await touch(tester, find.text('Abrir o app do banco (simulado)'));
  await waitFor(_pay);
}

/// And back to the order, that hears of it by itself.
Future<void> payAtTheBank(WidgetTester tester) async {
  await touch(tester, _pay);
  await touch(tester, find.text('Voltar para o Esgotado'));
}

final Finder _pay = find.textContaining('Pagar R');
