import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';

import '../../for_everyone.dart';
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
      'with an icon': Align(
        alignment: Alignment.centerLeft,
        child: LinkButton(label: 'Ver em lista', icon: .list, onPressed: touch),
      ),
      'working': Align(
        alignment: Alignment.centerLeft,
        child: LinkButton(
          label: 'Soltar os assentos',
          working: 'Soltando…',
          onPressed: touch,
        ),
      ),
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

  testWidgets('takes no touch while working, and says so by itself', (
    tester,
  ) async {
    var touches = 0;
    Future<void> show({String? working}) => pumpScreen(
      tester,
      Scaffold(
        body: LinkButton(
          label: 'Soltar',
          working: working,
          onPressed: () => touches++,
        ),
      ),
    );

    await show(working: 'Soltando…');
    await tester.tap(find.text('Soltando…'));
    expect(touches, 0);
    expect(
      tester.getSemantics(find.text('Soltando…')),
      isSemantics(label: 'Soltando…', isLiveRegion: true),
    );

    await show();
    await tester.tap(find.text('Soltar'));
    expect(touches, 1);
  });
}
