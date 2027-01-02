import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

import 'each_on_its_own.dart';
import 'readable_text.dart';

/// A small phone standing and lying down, and two windows of a tablet: one that
/// is as narrow as they get, and one with room for more than one column.
const _windows = [
  Size(360, 640),
  Size(640, 360),
  Size(600, 640),
  Size(840, 640),
];

/// What every state of every screen has to do: fit, from a small phone to a
/// tablet, with letters up to twice the size, and let anyone read, hear and
/// touch it. What does not fit is an exception, and fails the test by itself.
///
/// With something that never stops, like a spinner, the screen [isMoving].
void testForEveryone(
  String state,
  Widget Function() screen, {
  bool isMoving = false,
}) => group(state, () {
  for (final platform in const <TargetPlatform>[.android, .iOS]) {
    for (final window in _windows) {
      for (final scale in const [1.0, 2.0]) {
        final dp = '${window.width.toInt()} × ${window.height.toInt()} dp';
        final phone = '${platform.name}, $dp, letters × $scale';
        testWidgets('is for everyone on $phone', (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpScreen(
            tester,
            screen(),
            platform: platform,
            size: window,
            scale: scale,
            isMoving: isMoving,
          );

          await expectLater(tester, meetsGuideline(const ReadableText()));
          await expectLater(tester, meetsGuideline(const EachOnItsOwn()));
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
  bool isMoving = false,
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
  if (isMoving) {
    // Long enough for any wait to have been noticed.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  } else {
    await tester.pumpAndSettle();
  }
}
