import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/link_button.dart';
import 'package:soldout/ui/core/widgets/list_row.dart';
import 'package:soldout/ui/core/widgets/says_if_open.dart';

import '../../for_everyone.dart';
import '../../listening_reader.dart';

void main() {
  void touch() {}

  Widget rowThat({required bool? isOpen}) => Scaffold(
    body: SaysIfOpen(
      isOpen: isOpen,
      child: ListRow(label: 'Fileira C', value: '2 livres', onTap: touch),
    ),
  );

  Finder row() => find.byType(ListRow);

  for (final (isOpen, words) in [
    (true, 'Fileira C\n2 livres\nexpandido'),
    (false, 'Fileira C\n2 livres\nrecolhido'),
    (null, 'Fileira C\n2 livres'),
  ]) {
    testWidgets('with isOpen: $isOpen, it is one button that says so', (
      tester,
    ) async {
      await pumpScreen(tester, rowThat(isOpen: isOpen));

      expect(
        tester.getSemantics(row()),
        isSemantics(label: words, isButton: true, hasTapAction: true),
      );
    });
  }

  testWidgets('a touch is answered with what came of it', (tester) async {
    await pumpScreen(tester, rowThat(isOpen: false));
    final reader = ListeningReader(tester);
    expect(reader.heard(), isEmpty);

    await pumpScreen(tester, rowThat(isOpen: true));
    expect(reader.heard(), ['Fileira C\n2 livres\nexpandido']);

    await pumpScreen(tester, rowThat(isOpen: false));
    expect(reader.heard(), ['Fileira C\n2 livres\nrecolhido']);
  });

  testWidgets('nobody sees it', (tester) async {
    Future<(Size, Rect)> sizesOf(Widget button) async {
      await pumpScreen(tester, Scaffold(body: Align(child: button)));
      return (
        tester.getSize(find.byWidget(button)),
        tester.getRect(find.byType(LinkButton)),
      );
    }

    final alone = LinkButton(label: 'Tenho um cupom', onPressed: touch);
    final (size, place) = await sizesOf(alone);

    expect(await sizesOf(SaysIfOpen(isOpen: false, child: alone)), (
      size,
      place,
    ));
  });
}
