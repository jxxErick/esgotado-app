import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:soldout/app.dart';

void main() {
  late StreamController<bool> phone;
  setUp(() => phone = StreamController());
  tearDown(() => phone.close());

  /// The app with a single screen, which tells whether it believes that
  /// somebody is listening to it.
  Future<void> open(WidgetTester tester, {required bool flutterSays}) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(accessibleNavigation: flutterSays);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Text(
            MediaQuery.accessibleNavigationOf(context)
                ? 'alguém escuta'
                : 'ninguém escuta',
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      SoldoutApp(router: router, screenReader: phone.stream),
    );
  }

  testWidgets('a service that looks at the screen is not a screen reader', (
    tester,
  ) async {
    await open(tester, flutterSays: true);

    phone.add(false);
    await tester.pumpAndSettle();

    expect(find.text('ninguém escuta'), findsOneWidget);
  });

  testWidgets('a screen reader may come in the middle of it', (tester) async {
    await open(tester, flutterSays: true);
    phone.add(false);
    await tester.pumpAndSettle();

    phone.add(true);
    await tester.pumpAndSettle();

    expect(find.text('alguém escuta'), findsOneWidget);
  });

  testWidgets('with no word from the phone, the one of Flutter is good', (
    tester,
  ) async {
    await open(tester, flutterSays: true);
    expect(find.text('alguém escuta'), findsOneWidget);

    await open(tester, flutterSays: false);
    await tester.pumpAndSettle();
    expect(find.text('ninguém escuta'), findsOneWidget);
  });
}
