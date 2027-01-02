import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/demo/demo_bank.dart';
import 'package:soldout/demo/demo_bank_page.dart';
import 'package:soldout/domain/models/money.dart';

import '../ui/for_everyone.dart';
import '../ui/whole_screen.dart';

Future<void> main() async {
  Widget page({DemoChargeStatus status = .open, int cents = 4950}) =>
      DemoBankPage(
        bank: _Bank((
          amount: Money(cents),
          expiresAt: DateTime(2027, 1, 10, 14, 32),
          status: status,
        )),
        chargeId: 'charge-1',
      );

  group('for everyone:', () {
    testForEveryone('a Pix to pay', page);
    testForEveryone('a large one', () => page(cents: 128000));
    testForEveryone('one that was paid', () => page(status: .paid));
    testForEveryone('one that is over', () => page(status: .over));
  });

  testWidgets('pays, says so, and leads back to the store', (tester) async {
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => page())),
          child: const Text('a loja'),
        ),
      ),
    );
    await tester.tap(find.text('a loja'));
    await tester.pumpAndSettle();
    expect(find.text('às 14:32'), findsOneWidget);

    await tester.tap(find.text('Pagar R\$\u{a0}49,50'));
    await tester.pump();
    expect(
      tester.getSemantics(find.text('Pix enviado')),
      isSemantics(isLiveRegion: true),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voltar para o Esgotado'));
    await tester.pumpAndSettle();
    expect(find.text('a loja'), findsOneWidget);
  });

  for (final (name, platform) in const <(String, TargetPlatform)>[
    ('android', .android),
    ('iphone', .iOS),
  ]) {
    await screenGoldenTest(
      'the bank of the demo',
      fileName: 'bank_$name',
      platform: platform,
      size: const Size(402, 720),
      screen: page,
    );
  }
}

class _Bank(var DemoCharge _charge) implements DemoBank {
  @override
  DemoCharge find(String chargeId) => _charge;

  @override
  void pay(String chargeId) => _charge = (
    amount: _charge.amount,
    expiresAt: _charge.expiresAt,
    status: .paid,
  );
}
