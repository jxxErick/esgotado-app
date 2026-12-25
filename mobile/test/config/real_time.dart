import 'package:flutter_test/flutter_test.dart';

/// The disk, the other isolates and the end of an answer of the network do not
/// care for the clock of a test. This gives them some turns to work, and draws
/// what comes out of it.
Future<void> settleForReal(WidgetTester tester) async {
  for (var turns = 10; turns > 0; turns--) {
    await _turn(tester);
  }
  await tester.pumpAndSettle();
}

/// The same, but only until the [piece] is on the screen.
Future<void> waitFor(WidgetTester tester, Finder piece) async {
  for (var turns = 500; turns > 0 && piece.evaluate().isEmpty; turns--) {
    await _turn(tester);
  }
  expect(piece, findsWidgets);
}

Future<void> _turn(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 5)),
  );
  await tester.pump(const Duration(milliseconds: 5));
}
