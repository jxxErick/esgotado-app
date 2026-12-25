import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}
  Widget link() => Align(
    alignment: Alignment.centerLeft,
    child: LinkButton(label: 'Ver no mapa', onPressed: touch),
  );

  await goldenTest(
    'the words that lead somewhere',
    fileName: 'link_button',
    builder: () => onBothPhones({
      'usual': link(),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: link(),
      ),
    }),
  );

  await goldenTest(
    'the words that the keyboard is on',
    fileName: 'link_button_focused',
    whilePerforming: (tester) async {
      Focus.of(tester.element(find.text('Ver no mapa').first)).requestFocus();
      await tester.pumpAndSettle();
      return null;
    },
    builder: () => onBothPhones({'focused': link()}),
  );
}
