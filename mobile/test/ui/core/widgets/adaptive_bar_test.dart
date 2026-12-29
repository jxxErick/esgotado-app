import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/adaptive_bar.dart';
import 'package:soldout/ui/core/widgets/adaptive_icon_button.dart';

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
          isOnPoster: true,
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
