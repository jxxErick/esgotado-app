import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';
import 'package:soldout/ui/core/widgets/focus_ring.dart';

import '../../for_everyone.dart';
import '../../on_both_phones.dart';

Future<void> main() async {
  void touch() {}

  await goldenTest(
    'the bars',
    fileName: 'adaptive_bar',
    builder: () => onBothPhones(
      {
        'on paper': AdaptiveBar(title: 'Escolher assentos', onBack: touch),
        'at the end': AdaptiveBar(title: 'Pedido', isEnd: true, onBack: touch),
        'on a poster': AdaptiveBar(
          title: 'Encontro Nacional de Contadores de Histórias',
          paper: AppColors.vermilion,
          onBack: touch,
          actions: [
            AdaptiveIconButton(.share, label: 'Compartilhar', onPressed: touch),
          ],
        ),
      },
      width: 360,
      height: 52,
    ),
  );

  await goldenTest(
    'the bars of a screen that is open for hours',
    fileName: 'adaptive_bar_with_detail',
    builder: () {
      AdaptiveBar bar(String title, String detail) => AdaptiveBar(
        title: title,
        detail: detail,
        paper: AppColors.ink,
        isEnd: true,
        onBack: touch,
        actions: [
          AdaptiveIconButton(
            .light,
            label: 'Lanterna',
            isOnInk: true,
            onPressed: touch,
          ),
        ],
      );
      return onBothPhones(
        {
          'on ink': bar('Noite do Rock', 'Portão B'),
          'on ink, too long': bar(
            'Encontro Nacional de Contadores de Histórias',
            'Portão dos Fundos, ao Lado do Estacionam',
          ),
        },
        width: 360,
        height: 64,
      );
    },
  );

  group('with two lines, for everyone:', () {
    testForEveryone(
      'the bar',
      () => Scaffold(
        appBar: AdaptiveBar(
          title: 'Noite do Rock',
          detail: 'Portão B',
          paper: AppColors.ink,
          onBack: touch,
        ),
      ),
    );
  });

  testWidgets('the ring of the keyboard is seen on the black one', (
    tester,
  ) async {
    Future<Color?> ringOn(Color? paper) async {
      await pumpScreen(
        tester,
        Scaffold(
          appBar: AdaptiveBar(title: 'Portaria', paper: paper, onBack: touch),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = tester.widget<FocusRing>(
        find.descendant(
          of: find.byType(AdaptiveIconButton),
          matching: find.byType(FocusRing),
        ),
      );
      expect(ring.isOn, isTrue);
      return ring.isOnInk ? AppColors.card : AppColors.ink;
    }

    expect(await ringOn(AppColors.ink), AppColors.card);
    expect(await ringOn(AppColors.vermilion), AppColors.ink);
    expect(await ringOn(null), AppColors.ink);
  });

  testWidgets('a screen may have a name that the eyes do not need', (
    tester,
  ) async {
    Widget bar({String? detail}) => Scaffold(
      appBar: AdaptiveBar(
        title: 'Noite do Rock',
        name: 'Assentos, Noite do Rock',
        detail: detail,
        onBack: touch,
      ),
    );

    for (final detail in [null, 'Portão B']) {
      await pumpScreen(tester, bar(detail: detail));
      expect(find.text('Noite do Rock'), findsOneWidget);
      expect(
        find.semantics.byLabel(RegExp('^Assentos, Noite do Rock')),
        isSemantics(namesRoute: true, isHeader: true),
      );
    }
  });

  testWidgets('a hidden title is hidden from who listens too', (tester) async {
    Widget bar({required bool showsTitle}) => Scaffold(
      appBar: AdaptiveBar(
        title: 'Noite do Rock',
        showsTitle: showsTitle,
        onBack: touch,
      ),
    );
    final title = find.semantics.byLabel('Noite do Rock');

    await pumpScreen(tester, bar(showsTitle: false));
    expect(title, findsNothing);
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isHeader),
      findsNothing,
    );

    await pumpScreen(tester, bar(showsTitle: true));
    expect(title, isSemantics(isHeader: true));
  });
}
