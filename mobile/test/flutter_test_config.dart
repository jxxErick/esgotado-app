import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

import 'ui/one_height.dart';
import 'ui/rounding_comparator.dart';

/// `flutter test` runs every test of this folder through here.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Each test opens a database of its own.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // A touch that misses proves nothing, and by itself would only be a warning.
  WidgetController.hitTestWarningShouldBeFatal = true;
  await _loadLetters();
  if (goldenFileComparator case LocalFileComparator(:final basedir)) {
    goldenFileComparator = RoundingComparator(basedir.resolve('a_test.dart'));
  }
  await AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      theme: AppTheme.of(.android),
      goldenTestTheme: GoldenTestTheme(
        backgroundColor: AppColors.paper,
        borderColor: AppColors.ruleSoft,
        nameTextStyle: const TextStyle(fontSize: 11),
        padding: const .all(AppSpacing.lg),
      ),
      // Pictures with real letters come out different on each computer. They
      // are only for looking at: `--update-goldens` draws them, git ignores
      // them, and no test compares them.
      platformGoldensConfig: PlatformGoldensConfig(
        enabled: autoUpdateGoldenFiles,
      ),
    ),
    run: () async => await testMain(),
  );
}

/// A test has no letters, and would draw squares, much wider than them. Roboto
/// stands for the ones that come with the phones.
Future<void> _loadLetters() async {
  const roboto = [
    'packages/alchemist/assets/fonts/Roboto/Roboto-Regular.ttf',
    'packages/alchemist/assets/fonts/Roboto/Roboto-Medium.ttf',
    'packages/alchemist/assets/fonts/Roboto/Roboto-Bold.ttf',
  ];
  const files = {
    'Archivo': ['assets/fonts/Archivo.ttf'],
    'sans-serif': roboto,
    'CupertinoSystemText': roboto,
  };
  for (final MapEntry(key: family, value: names) in files.entries) {
    final loader = FontLoader(family);
    for (final name in names) {
      loader.addFont(rootBundle.load(name).then(withOneHeight));
    }
    await loader.load();
  }
}
