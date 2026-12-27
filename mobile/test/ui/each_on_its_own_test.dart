import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'each_on_its_own.dart';
import 'for_everyone.dart';

void main() {
  testWidgets('the name of a window is not joined to it', (tester) async {
    await pumpScreen(
      tester,
      Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: 'Alerta',
        child: const Text('Soltar os assentos?'),
      ),
    );

    final Evaluation(:passed) = const EachOnItsOwn().evaluate(tester);
    expect(passed, isTrue);
  });

  /// A page with a button and, above it, some words.
  Future<Evaluation> evaluate(WidgetTester tester, Widget words) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: [
            Column(
              children: [
                words,
                TextButton(onPressed: () {}, child: const Text('Plateia')),
              ],
            ),
          ],
        ),
      ),
    );
    return const EachOnItsOwn().evaluate(tester);
  }

  for (final isNews in [true, false]) {
    final words = isNews ? 'news' : 'words';

    testWidgets('$words on their own are only what they are', (tester) async {
      final evaluation = await evaluate(
        tester,
        Semantics(
          container: true,
          liveRegion: isNews,
          child: const Text('Reconectando…'),
        ),
      );

      expect(evaluation.passed, isTrue);
    });

    testWidgets('$words joined to the page are pointed at', (tester) async {
      final evaluation = await evaluate(
        tester,
        Semantics(liveRegion: isNews, child: const Text('Reconectando…')),
      );

      expect(evaluation.passed, isFalse);
      expect(evaluation.reason, contains('"Reconectando…" is joined'));
    });
  }
}
