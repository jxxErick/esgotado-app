import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/widgets/said_once.dart';

import '../../for_everyone.dart';

void main() {
  Future<void> show(WidgetTester tester, String? news) =>
      pumpScreen(tester, SaidOnce(news: news, child: Text(news ?? 'nada')));
  void expectSaid(WidgetTester tester, String words, {required bool isNew}) =>
      expect(
        tester.getSemantics(find.text(words)),
        isSemantics(label: words, isLiveRegion: isNew),
      );

  testWidgets('what was there from the start is not news', (tester) async {
    await show(tester, 'C7 guardado');

    expectSaid(tester, 'C7 guardado', isNew: false);
  });

  testWidgets('unless it came in the place of something else', (tester) async {
    await pumpScreen(
      tester,
      const SaidOnce(
        news: 'ROCK10',
        isSaidAtFirst: true,
        child: Text('ROCK10'),
      ),
      isMoving: true,
    );

    expectSaid(tester, 'ROCK10', isNew: false);
  });

  testWidgets('what changes is news, but not for long', (tester) async {
    await show(tester, null);

    await show(tester, 'C7 guardado');
    expectSaid(tester, 'C7 guardado', isNew: true);

    await tester.pump(const Duration(seconds: 1));
    expectSaid(tester, 'C7 guardado', isNew: false);
  });

  testWidgets('one more change starts it over', (tester) async {
    await show(tester, null);
    await show(tester, 'C7 guardado');
    await tester.pump(const Duration(milliseconds: 700));

    await show(tester, 'C8 guardado');
    await tester.pump(const Duration(milliseconds: 700));

    expectSaid(tester, 'C8 guardado', isNew: true);
  });

  testWidgets('nothing left to tell is not news', (tester) async {
    await show(tester, 'C7 guardado');

    await show(tester, null);

    expectSaid(tester, 'nada', isNew: false);
  });
}
