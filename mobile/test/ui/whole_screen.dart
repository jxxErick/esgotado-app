import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

/// A picture of a whole screen. The test takes the size of it only after the
/// first frame, and a screen asks how large it is before that.
Future<void> screenGoldenTest(
  String description, {
  required String fileName,
  required TargetPlatform platform,
  required Size size,
  required Widget Function() screen,
  PumpAction pumpBeforeTest = onlyPumpAndSettle,
}) => goldenTest(
  description,
  fileName: fileName,
  constraints: BoxConstraints.tight(size),
  pumpBeforeTest: pumpBeforeTest,
  builder: () => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.of(platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: size),
      child: child ?? const SizedBox(),
    ),
    home: screen(),
  ),
);
