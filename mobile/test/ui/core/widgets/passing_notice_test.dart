import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/passing_notice.dart';

import '../../for_everyone.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showPassingNotice(context, 'Você saiu da conta.'),
            child: const Text('Sair'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Sair'));
    await tester.pump();
  }

  /// What a screen reader has to say by itself.
  Iterable<String> news() => find.semantics
      .byPredicate((node) => node.flagsCollection.isLiveRegion)
      .evaluate()
      .map((node) => node.label)
      .where((label) => label.isNotEmpty);

  testWidgets('is seen at once, and heard after the title of the screen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);

    expect(find.text('Você saiu da conta.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    expect(news(), isEmpty);

    await tester.pump(const Duration(milliseconds: 100));
    expect(news(), ['Você saiu da conta.']);
    semantics.dispose();
  });

  testWidgets('leaves by itself', (tester) async {
    await open(tester);

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Você saiu da conta.'), findsNothing);
  });

  testWidgets('may leave before it is heard', (tester) async {
    await open(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
