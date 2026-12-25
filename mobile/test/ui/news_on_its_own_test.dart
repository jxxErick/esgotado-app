import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'for_everyone.dart';
import 'news_on_its_own.dart';

void main() {
  /// A page with a button and, above it, something that has just happened.
  Future<Evaluation> evaluate(
    WidgetTester tester, {
    required bool isOnItsOwn,
  }) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: ListView(
          children: [
            Column(
              children: [
                Semantics(
                  liveRegion: true,
                  container: isOnItsOwn,
                  child: const Text('Reconectando…'),
                ),
                TextButton(onPressed: () {}, child: const Text('Plateia')),
              ],
            ),
          ],
        ),
      ),
    );
    return const NewsOnItsOwn().evaluate(tester);
  }

  testWidgets('on its own, only it is said', (tester) async {
    expect((await evaluate(tester, isOnItsOwn: true)).passed, isTrue);
  });

  testWidgets('joined to the page, it is pointed at', (tester) async {
    final evaluation = await evaluate(tester, isOnItsOwn: false);

    expect(evaluation.passed, isFalse);
    expect(evaluation.reason, contains('"Reconectando…" is joined'));
  });
}
