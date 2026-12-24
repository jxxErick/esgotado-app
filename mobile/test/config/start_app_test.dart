import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/config/app_config.dart';
import 'package:soldout/config/start_app.dart';
import 'package:soldout/ui/features/events/views/events_screen.dart';

void main() {
  /// Starts the app on a phone that says yes to all, and tells what it asked.
  Future<List<MethodCall>> start(WidgetTester tester) async {
    final asked = <MethodCall>[];
    final answer =
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler;
    answer(SystemChannels.platform, (call) async {
      asked.add(call);
      return null;
    });
    addTearDown(() => answer(SystemChannels.platform, null));
    await startApp(AppConfig.demo());
    await tester.pumpAndSettle();
    return asked;
  }

  testWidgets('opens the app from edge to edge', (tester) async {
    final asked = await start(tester);

    expect(find.byType(EventsScreen), findsOneWidget);
    expect(
      asked,
      contains(
        isMethodCall(
          'SystemChrome.setEnabledSystemUIMode',
          arguments: 'SystemUiMode.edgeToEdge',
        ),
      ),
    );
  });

  testWidgets('the license of the lettering is with the others', (
    tester,
  ) async {
    await start(tester);

    final told = await tester.runAsync(LicenseRegistry.licenses.toList) ?? [];
    final ours = told.firstWhere((it) => it.packages.contains('Archivo'));

    expect(ours.paragraphs.first.text, contains('Archivo Project Authors'));
  });
}
