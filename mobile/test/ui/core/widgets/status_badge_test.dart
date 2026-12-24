import 'package:alchemist/alchemist.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/status_badge.dart';

import '../../on_both_phones.dart';

Future<void> main() async {
  await goldenTest(
    'the badges',
    fileName: 'status_badge',
    builder: () => onBothPhones({
      'side by side': const Wrap(
        spacing: 8,
        children: [
          StatusBadge('Com fila', color: AppColors.amber),
          StatusBadge('Válido', color: AppColors.green),
          StatusBadge('Meia'),
        ],
      ),
      'larger letters': MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        child: const Wrap(children: [StatusBadge('Com fila')]),
      ),
    }),
  );

  testWidgets('a screen reader hears words, not letters', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: StatusBadge('Com fila')),
      ),
    );

    expect(find.text('COM FILA'), findsOneWidget);
    expect(find.bySemanticsLabel('Com fila'), findsOneWidget);
  });
}
