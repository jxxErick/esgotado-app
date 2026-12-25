import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/widgets/wait_builder.dart';

void main() {
  Widget screen({required bool isWaiting}) => Directionality(
    textDirection: .ltr,
    child: WaitBuilder(
      isWaiting: isWaiting,
      builder: (_, wait) => Text(wait.name),
    ),
  );

  testWidgets('a wait is seen after a while, and gets long', (tester) async {
    await tester.pumpWidget(screen(isWaiting: true));
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.text('none'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('seen'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 4700));
    expect(find.text('long'), findsOneWidget);
  });

  testWidgets('with its end it is forgotten, and the next one starts over', (
    tester,
  ) async {
    await tester.pumpWidget(screen(isWaiting: true));
    await tester.pump(const Duration(seconds: 6));

    await tester.pumpWidget(screen(isWaiting: false));
    expect(find.text('none'), findsOneWidget);

    await tester.pumpWidget(screen(isWaiting: true));
    expect(find.text('none'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('seen'), findsOneWidget);
  });

  testWidgets('the screen may change without starting it over', (tester) async {
    await tester.pumpWidget(screen(isWaiting: true));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpWidget(screen(isWaiting: true));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('seen'), findsOneWidget);
  });
}
