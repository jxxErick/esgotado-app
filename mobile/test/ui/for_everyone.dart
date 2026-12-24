import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

import 'readable_text.dart';

/// What every state of every screen has to do: fit, from a small phone to a
/// tablet, with letters up to twice the size, and let anyone read, hear and
/// touch it. What does not fit is an exception, and fails the test by itself.
void testForEveryone(String state, Widget screen) => group(state, () {
  for (final platform in const <TargetPlatform>[.android, .iOS]) {
    for (final width in const [360.0, 600.0, 840.0]) {
      for (final scale in const [1.0, 2.0]) {
        final phone = '${platform.name}, ${width.toInt()} dp, letters × $scale';
        testWidgets('is for everyone on $phone', (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpScreen(
            tester,
            screen,
            platform: platform,
            size: Size(width, 640),
            scale: scale,
          );

          await expectLater(tester, meetsGuideline(const ReadableText()));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(
            tester,
            meetsGuideline(switch (platform) {
              .iOS => iOSTapTargetGuideline,
              _ => androidTapTargetGuideline,
            }),
          );
          semantics.dispose();
        });
      }
    }
  }
});

/// The screen alone, with no routes around it.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  TargetPlatform platform = .android,
  Size size = const Size(360, 640),
  double scale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(platform),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}
