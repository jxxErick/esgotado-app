import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

/// Every state of a piece, on Android at the left and on the iPhone at the
/// right.
GoldenTestGroup onBothPhones(
  Map<String, Widget> states, {
  double width = 328,
}) => GoldenTestGroup(
  columns: 2,
  children: [
    for (final MapEntry(key: name, value: piece) in states.entries)
      for (final (phone, platform) in _phones)
        GoldenTestScenario(
          name: '$name, $phone',
          constraints: BoxConstraints.tightFor(width: width),
          child: Theme(
            data: AppTheme.of(platform),
            child: Material(type: MaterialType.transparency, child: piece),
          ),
        ),
  ],
);

const _phones = <(String, TargetPlatform)>[
  ('Android', .android),
  ('iPhone', .iOS),
];
