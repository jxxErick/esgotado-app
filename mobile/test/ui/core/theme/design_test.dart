import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';
import 'package:yaml/yaml.dart';

/// The table on top of DESIGN.md is where the values are decided. This is what
/// keeps the app on them.
void main() {
  final design = _readDesign();

  test('the colors', () {
    expect(design['colors'], {
      'paper': _hex(AppColors.paper),
      'card': _hex(AppColors.card),
      'sand': _hex(AppColors.sand),
      'rule-soft': _hex(AppColors.ruleSoft),
      'ink': _hex(AppColors.ink),
      'ink-soft': _hex(AppColors.inkSoft),
      'field-line': _hex(AppColors.fieldLine),
      'vermilion': _hex(AppColors.vermilion),
      'vermilion-deep': _hex(AppColors.vermilionDeep),
      'vermilion-tint': _hex(AppColors.vermilionTint),
      'vermilion-dashes': _hex(AppColors.vermilionDashes),
      'green': _hex(AppColors.green),
      'green-tint': _hex(AppColors.greenTint),
      'amber': _hex(AppColors.amber),
      'amber-tint': _hex(AppColors.amberTint),
      'red': _hex(AppColors.red),
      'red-tint': _hex(AppColors.redTint),
      'blue': _hex(AppColors.blue),
      'blue-tint': _hex(AppColors.blueTint),
      'seat-held': _hex(AppColors.seatHeld),
      'seat-sold': _hex(AppColors.seatSold),
    });
  });

  test('the lettering', () {
    expect(design['typography'], {
      'poster': _lettering(AppText.poster),
      'poster-date': _lettering(AppText.posterDate),
      'screen-title': _lettering(AppText.screenTitle),
      'section': _lettering(AppText.section),
      'clock': _lettering(AppText.clock),
      'badge': _lettering(AppText.badge),
      'stub-day': _lettering(AppText.stubDay),
      'stub-month': _lettering(AppText.stubMonth),
      'stub-time': _lettering(AppText.stubTime),
      'stub-title': _lettering(AppText.stubTitle),
      'body-ios': _reading(AppText.body(.iOS)),
      'body-android': _reading(AppText.body(.android)),
      'support-ios': _reading(AppText.support(.iOS)),
      'support-android': _reading(AppText.support(.android)),
      'answer-ios': _reading(AppText.answer(.iOS)),
      'answer-android': _reading(AppText.answer(.android)),
      'tab-ios': _reading(AppText.tab(.iOS)),
      'tab-android': _reading(AppText.tab(.android)),
    });
  });

  test('no line of a text is half a pixel tall: each system rounds it', () {
    for (final MapEntry(key: name, value: letter as Map)
        in (design['typography'] as Map).entries) {
      final size = double.parse('${letter['fontSize']}'.replaceAll('px', ''));
      final height = size * (letter['lineHeight'] as num);

      expect(height % 1, isNot(closeTo(0.5, 0.01)), reason: '$name: $height');
    }
  });

  test('the spaces and the corners', () {
    expect(design['spacing'], {
      'xs': _px(AppSpacing.xs),
      'sm': _px(AppSpacing.sm),
      'md': _px(AppSpacing.md),
      'lg': _px(AppSpacing.lg),
      'xl': _px(AppSpacing.xl),
      'xxl': _px(AppSpacing.xxl),
    });
    expect(design['rounded'], {
      'sm': _px(AppRadii.sm.x),
      'md': _px(AppRadii.md.x),
      'seat': _px(AppRadii.seat.x),
    });
  });

  test('no shadow and no veil, not even in what Material draws', () {
    for (final platform in TargetPlatform.values) {
      final ColorScheme(:shadow, :surfaceTint) = AppTheme.of(platform)
          .colorScheme;
      expect((shadow.a, surfaceTint.a), (0, 0));
    }
  });

  test('the sizes of the pieces', () {
    expect(design['components'], {
      ...design['components'] as Map,
      'button-primary': containsPair('height', _px(AppSizes.button)),
      'button-secondary': containsPair('height', _px(AppSizes.button)),
      // Material's own height for a field.
      'field': containsPair('height', _px(kMinInteractiveDimension)),
      'event-ticket-stub': containsPair('width', _px(AppSizes.stub)),
    });
  });
}

YamlMap _readDesign() {
  final [_, table, ...] = File('../docs/mobile/DESIGN.md')
      .readAsStringSync()
      .split(RegExp(r'^---$', multiLine: true));
  return loadYaml(table) as YamlMap;
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

String _px(double size) => '${_plain(size)}px';

/// 1 instead of 1.0, the way DESIGN.md writes it.
num _plain(double value) => value == value.truncate() ? value.toInt() : value;

Map<String, Object> _lettering(TextStyle style) {
  final TextStyle(
    :fontSize,
    :fontWeight,
    :height,
    :letterSpacing,
    :fontVariations,
    :fontFeatures,
  ) = style;
  return {
    'fontFamily': ?style.fontFamily,
    if (fontSize != null) 'fontSize': _px(fontSize),
    'fontWeight': ?fontWeight?.value,
    if (height != null) 'lineHeight': _plain(height),
    if (fontSize != null && letterSpacing != null && letterSpacing != 0)
      'letterSpacing': '${letterSpacing / fontSize}em',
    for (final FontVariation(:axis, :value) in fontVariations ?? const [])
      'fontVariation': "'$axis' ${_plain(value)}",
    for (final FontFeature(:feature) in fontFeatures ?? const [])
      'fontFeature': "'$feature'",
  };
}

/// The letter of the phone goes by one name in DESIGN.md, and its spacing is in
/// pixels, as Apple publishes it.
Map<String, Object> _reading(TextStyle style) => {
  ..._lettering(style),
  'fontFamily': 'system-ui',
  if (style.letterSpacing case final spacing? when spacing != 0)
    'letterSpacing': _px(spacing),
};
