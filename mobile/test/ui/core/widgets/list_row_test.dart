import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}
  final sectors = RuledList(
    children: [
      ListRow(
        label: 'Camarote',
        support: '14 livres',
        value: r'R$ 320,00',
        icon: .next,
        onTap: touch,
      ),
      ListRow(
        label: 'Cadeira Inferior',
        support: 'Esgotado',
        value: r'R$ 180,00',
        icon: .next,
        onTap: touch,
      ),
    ],
  );

  await goldenTest(
    'the rows',
    fileName: 'list_row',
    builder: () => onBothPhones({
      'with a value': sectors,
      'a choice': RuledList(
        children: [
          ListRow(
            label: 'Recife',
            isSelected: true,
            icon: .chosen,
            onTap: touch,
          ),
          ListRow(label: 'Olinda', isSelected: false, onTap: touch),
        ],
      ),
      'with no detail': RuledList(
        isClosed: true,
        children: [
          const ListRow(label: 'Versão', value: '0.1.0', onTap: null),
          ListRow(label: 'Licenças', icon: .next, onTap: touch),
        ],
      ),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: sectors,
      ),
    }),
  );

  testWidgets('is one button, that says it all', (tester) async {
    var touches = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: ListRow(
          label: 'Camarote',
          support: '14 livres',
          value: r'R$ 320,00',
          onTap: () => touches++,
        ),
      ),
    );

    expect(
      tester.getSemantics(find.text('Camarote')),
      isSemantics(
        label:
            'Camarote\n14 livres\n'
            r'R$ 320,00',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text(r'R$ 320,00'));
    expect(touches, 1);
  });

  testWidgets('with nowhere to go, is not a button', (tester) async {
    await pumpScreen(
      tester,
      const Scaffold(body: ListRow(label: 'Camarote', onTap: null)),
    );

    expect(
      tester.getSemantics(find.text('Camarote')),
      isSemantics(isButton: false, hasTapAction: false),
    );
  });
}
