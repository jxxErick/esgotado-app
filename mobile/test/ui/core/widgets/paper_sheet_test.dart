import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/paper_sheet.dart';
import 'package:soldout/ui/core/widgets/ruled_list.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}
  PaperSheet sheetWith(int rows, {bool isTall = false}) => PaperSheet(
    title: 'Cidade',
    isTall: isTall,
    children: [
      RuledList(
        children: [
          for (var i = 1; i <= rows; i++)
            ListRow(label: 'Cidade $i', isSelected: i == 1, onTap: touch),
        ],
      ),
    ],
  );

  await goldenTest(
    'the sheet',
    fileName: 'paper_sheet',
    builder: () => onBothPhones({
      'with a choice': ColoredBox(
        color: AppColors.card,
        child: PaperSheet(
          title: 'Cidade',
          children: [
            RuledList(
              children: [
                ListRow(label: 'Qualquer cidade', onTap: touch),
                ListRow(
                  label: 'Recife',
                  isSelected: true,
                  icon: .chosen,
                  onTap: touch,
                ),
              ],
            ),
          ],
        ),
      ),
    }, height: 180),
  );

  Future<void> open(WidgetTester tester, PaperSheet sheet) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showPaperSheet<void>(context, sheet: (_) => sheet),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('is as tall as what it has', (tester) async {
    await open(tester, sheetWith(2));

    expect(tester.getSize(find.byType(PaperSheet)).height, lessThan(320));
  });

  testWidgets('the tall one stays still while its rows come and go', (
    tester,
  ) async {
    await open(tester, sheetWith(2, isTall: true));

    expect(tester.getRect(find.byType(PaperSheet)).top, lessThan(100));
  });

  testWidgets('with too many rows, they roll below the title', (tester) async {
    await open(tester, sheetWith(40));
    final title = tester.getRect(find.text('Cidade'));

    await tester.drag(find.text('Cidade 5'), const Offset(0, -4000));
    await tester.pumpAndSettle();

    expect(find.text('Cidade 40').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Cidade')), title);
  });

  testWidgets('the keyboard does not cover it', (tester) async {
    await open(tester, sheetWith(2));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text('Cidade 2')).bottom, lessThan(640 - 300));
  });

  testWidgets('goes away with its button, a drag or a touch outside', (
    tester,
  ) async {
    for (final leave in <Future<void> Function()>[
      () => tester.tap(find.byTooltip('Fechar')),
      () => tester.fling(find.text('Cidade'), const Offset(0, 300), 1500),
      () => tester.tapAt(const Offset(180, 20)),
    ]) {
      await open(tester, sheetWith(2));

      await leave();
      await tester.pumpAndSettle();

      expect(find.byType(PaperSheet), findsNothing);
    }
  });
}
