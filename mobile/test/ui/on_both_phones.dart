import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

/// Every state of a piece, on Android at the left and on the iPhone at the
/// right. A piece that only knows its height after its width has to be told how
/// much room there is.
GoldenTestGroup onBothPhones(
  Map<String, Widget> states, {
  double width = 328,
  double? height,
}) => GoldenTestGroup(
  columns: 2,
  children: [
    for (final MapEntry(key: name, value: piece) in states.entries)
      for (final (phone, platform) in _phones)
        GoldenTestScenario(
          name: '$name, $phone',
          constraints: BoxConstraints.tightFor(width: width, height: height),
          child: Theme(
            data: AppTheme.of(platform),
            child: Material(
              type: MaterialType.transparency,
              child: height == null
                  ? piece
                  : Align(alignment: Alignment.topLeft, child: piece),
            ),
          ),
        ),
  ],
);

const _phones = <(String, TargetPlatform)>[
  ('Android', .android),
  ('iPhone', .iOS),
];
