import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/app.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/router.dart';
import 'package:soldout/ui/features/account/views/account_screen.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';
import 'package:soldout/ui/features/tickets/views/tickets_screen.dart';

void main() {
  const systems = TargetPlatformVariant({.android, .iOS});

  Future<GoRouter> open(WidgetTester tester, [String? address]) async {
    final router = buildRouter(AppConfig.demo());
    addTearDown(router.dispose);
    await tester.pumpWidget(SoldoutApp(router: router));
    if (address != null) router.go(address);
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> touch(WidgetTester tester, String words) async {
    await tester.tap(find.text(words));
    await tester.pumpAndSettle();
  }

  testWidgets('opens on the events', (tester) async {
    await open(tester);

    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('each tab opens its screen', (tester) async {
    await open(tester);

    await touch(tester, 'Ingressos');
    expect(find.byType(TicketsScreen), findsOneWidget);
    await touch(tester, 'Conta');
    expect(find.byType(AccountScreen), findsOneWidget);
    await touch(tester, 'Eventos');
    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('a tab keeps the screen it was on', (tester) async {
    await open(tester, '/conta');
    await touch(tester, 'Licenças');
    expect(find.byType(LicensePage), findsOneWidget);

    await touch(tester, 'Eventos');
    expect(find.byType(LicensePage), findsNothing);

    await touch(tester, 'Conta');
    expect(find.byType(LicensePage), findsOneWidget);
  }, variant: systems);

  testWidgets('touching the open tab goes back to its first screen', (
    tester,
  ) async {
    await open(tester, '/conta/licencas');

    await touch(tester, 'Conta');

    expect(find.byType(LicensePage), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('a wallet with no ticket leads to the events', (tester) async {
    await open(tester, '/ingressos');

    await touch(tester, 'Ver eventos');

    expect(find.byType(EventsScreen), findsOneWidget);
  }, variant: systems);

  testWidgets('an address that leads nowhere opens the events', (tester) async {
    await open(tester, '/pedidos-antigos?de=2019');

    expect(find.byType(EventsScreen), findsOneWidget);
  });

  testWidgets('turning the phone keeps the screen', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    await open(tester, '/conta/licencas');

    tester.view.physicalSize = const Size(800, 360);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(LicensePage), findsOneWidget);
  }, variant: systems);

  testWidgets('back on Android goes up the tab, to the events and out', (
    tester,
  ) async {
    var isOut = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') isOut = true;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await open(tester, '/conta/licencas');

    await back();
    expect(find.byType(AccountScreen), findsOneWidget);
    await back();
    expect(find.byType(EventsScreen), findsOneWidget);
    expect(isOut, isFalse);
    await back();
    expect(isOut, isTrue);
  });
}
