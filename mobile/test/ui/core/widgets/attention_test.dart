import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/attention.dart';

void main() {
  late List<String> told;

  setUp(() => told = []);

  Widget screen({bool tellsAtFirst = false}) => Attention(
    tellsAtFirst: tellsAtFirst,
    onGone: () => told.add('gone'),
    onBack: () => told.add('back'),
    child: const SizedBox.expand(),
  );

  Future<void> be(WidgetTester tester, AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  testWidgets('goes away with the app, and comes back with it', (tester) async {
    await tester.pumpWidget(screen());
    expect(told, isEmpty);

    await be(tester, .inactive);
    expect(told, isEmpty, reason: 'It is still in sight');
    await be(tester, .hidden);
    await be(tester, .paused);
    expect(told, ['gone']);

    await be(tester, .hidden);
    await be(tester, .inactive);
    await be(tester, .resumed);
    expect(told, ['gone', 'back']);
  });

  testWidgets('may tell of the first look too', (tester) async {
    await tester.pumpWidget(screen(tellsAtFirst: true));
    expect(told, ['back']);

    await tester.pumpWidget(screen(tellsAtFirst: true));
    expect(told, ['back'], reason: 'It is still the same look');
  });

  testWidgets('goes away under another screen', (tester) async {
    await tester.pumpWidget(MaterialApp(home: screen()));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator))
      ..push(MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()));
    await tester.pumpAndSettle();
    expect(told, ['gone']);

    // Not one more word when the app also goes away, or comes back alone.
    for (final state in const <AppLifecycleState>[
      .inactive,
      .hidden,
      .inactive,
      .resumed,
    ]) {
      await be(tester, state);
    }
    expect(told, ['gone']);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(told, ['gone', 'back']);
  });

  testWidgets('a question on top of it does not hide it', (tester) async {
    await tester.pumpWidget(MaterialApp(home: screen()));

    showDialog<void>(
      context: tester.element(find.byType(SizedBox).first),
      builder: (_) => const Text('Soltar os assentos?'),
    );
    await tester.pumpAndSettle();

    expect(told, isEmpty);
  });
}
