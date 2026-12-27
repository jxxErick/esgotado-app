import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/demo/demo_http_client.dart';
import 'package:soldout/demo/demo_login_page_service.dart';
import 'package:soldout/ui/features/events/views/event_ticket.dart';

import '../fakes/fake_phone.dart';
import 'real_time.dart';

void main() {
  /// Starts the app on a phone that says yes to all, and tells what it asked.
  Future<List<MethodCall>> start(
    WidgetTester tester, {
    bool hasScreenReader = false,
  }) async {
    final asked = <MethodCall>[];
    final answer =
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
    answer(SystemChannels.platform, (call) async {
      asked.add(call);
      return null;
    });
    addTearDown(() => answer(SystemChannels.platform, null));
    await tester.runAsync(() async {
      await emptyPhone(hasScreenReader: hasScreenReader);
      await startApp(
        AppConfig.demo(),
        network: DemoHttpClient(),
        loginPage: const DemoLoginPageService(),
      );
    });
    await waitFor(tester, find.byType(EventTicket));
    return asked;
  }

  /// On its way out the app closes the database, and lets the file go.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await settleForReal(tester);
  }

  testWidgets('opens the app from edge to edge, with its events', (
    tester,
  ) async {
    final asked = await start(tester);

    expect(find.byType(EventTicket), findsWidgets);
    expect(
      asked,
      contains(
        isMethodCall(
          'SystemChrome.setEnabledSystemUIMode',
          arguments: 'SystemUiMode.edgeToEdge',
        ),
      ),
    );
    await leave(tester);
  });

  testWidgets('knows from the phone that somebody listens to it', (
    tester,
  ) async {
    await start(tester, hasScreenReader: true);

    final piece = tester.element(find.byType(EventTicket).first);
    expect(MediaQuery.accessibleNavigationOf(piece), isTrue);
    await leave(tester);
  });

  testWidgets('the license of the lettering is with the others', (
    tester,
  ) async {
    await start(tester);

    final told = await tester.runAsync(LicenseRegistry.licenses.toList) ?? [];
    final ours = told.firstWhere((it) => it.packages.contains('Archivo'));

    expect(ours.paragraphs.first.text, contains('Archivo Project Authors'));
    await leave(tester);
  });
}
