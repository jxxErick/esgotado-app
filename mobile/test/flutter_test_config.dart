import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

import 'ui/rounding_comparator.dart';

/// `flutter test` runs every test of this folder through here.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadLettersOfThePhones();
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

/// A test has none of the letters that come with a phone, and would draw
/// squares. Roboto stands for both.
Future<void> _loadLettersOfThePhones() async {
  const fonts = 'packages/alchemist/assets/fonts/Roboto';
  for (final family in ['sans-serif', 'CupertinoSystemText']) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      loader.addFont(rootBundle.load('$fonts/Roboto-$weight.ttf'));
    }
    await loader.load();
  }
}
