import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// The lettering of DESIGN.md. Archivo is for posters, titles and numbers; what
/// is meant to be read is in the letter of the phone.
abstract final class AppText {
  /// Fills the width of its paper: who draws it picks the size.
  static final TextStyle poster = _archivo(58, .w900, width: 62, height: 0.86);

  static final TextStyle screenTitle = _archivo(
    38,
    const FontWeight(850),
    width: 68,
    height: 1,
  );

  static final TextStyle section = _archivo(21, .w800, width: 72, height: 1.05);

  /// The time that runs. Digits of the same width, or it would shake.
  static final TextStyle clock = _archivo(
    26,
    const FontWeight(850),
    width: 78,
    height: 1,
  ).copyWith(fontFeatures: const [.tabularFigures()]);

  /// The day and the hour at the bottom of a poster.
  static final TextStyle posterDate = _archivo(25, .w800, width: 74, height: 1);

  static final TextStyle badge = _archivo(
    12.5,
    .w800,
    width: 80,
    height: 1.35,
    spacing: 0.04,
  );

  static final TextStyle stubDay = _archivo(44, .w900, width: 62, height: 1);

  static final TextStyle stubMonth = _archivo(
    17,
    .w800,
    width: 75,
    height: 1,
    spacing: 0.06,
  );

  static final TextStyle stubTime = _archivo(14, .w700, width: 85, height: 1);

  /// How many tickets, on the stub that came off.
  static final TextStyle stubTitle = _archivo(
    30,
    .w800,
    width: 72,
    height: 1.06,
  );

  /// Everything that is read. A `Text` with no style is already this.
  static TextStyle body(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone(17, spacing: -0.43),
    _ => _android(16),
  };

  /// The detail under what matters.
  static TextStyle support(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone(15, spacing: -0.23),
    _ => _android(14),
  }.copyWith(color: AppColors.inkSoft);

  /// What the gate has to do with who is there. It is read at arm's length.
  static TextStyle answer(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone(22, spacing: -0.26),
    _ => _android(22),
  }.copyWith(fontWeight: .w600, height: 1.3);

  /// A code to be copied, and not read: letters of the same width.
  static TextStyle code(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone(14, spacing: 0).copyWith(fontFamily: 'Menlo'),
    _ => _android(14).copyWith(fontFamily: 'monospace'),
  };

  /// The names of the tabs, the smallest letter of the app.
  static TextStyle tab(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone(11, spacing: 0.06),
    _ => _android(12),
  }.copyWith(fontWeight: .w500);

  /// How many times larger the reader asked the letters to be.
  static double scaleOf(BuildContext context) {
    const size = 16.0;
    return MediaQuery.textScalerOf(context).scale(size) / size;
  }

  /// So large that two things side by side would not fit the phone.
  static bool isLargeOf(BuildContext context) => scaleOf(context) >= 1.5;

  static TextStyle bodyOf(BuildContext context) =>
      body(Theme.of(context).platform);

  static TextStyle supportOf(BuildContext context) =>
      support(Theme.of(context).platform);

  static TextStyle answerOf(BuildContext context) =>
      answer(Theme.of(context).platform);

  static TextStyle codeOf(BuildContext context) =>
      code(Theme.of(context).platform);

  static TextStyle _archivo(
    double size,
    FontWeight weight, {
    required double width,
    required double height,
    double spacing = 0,
  }) => TextStyle(
    fontFamily: 'Archivo',
    fontSize: size,
    fontWeight: weight,
    fontVariations: [.width(width)],
    height: height,
    leadingDistribution: .even,
    letterSpacing: spacing * size,
  );

  /// San Francisco, with the space that Apple gives to each size.
  static TextStyle _iPhone(double size, {required double spacing}) => TextStyle(
    fontFamily: 'CupertinoSystemText',
    fontSize: size,
    fontWeight: .w400,
    height: 1.35,
    leadingDistribution: .even,
    letterSpacing: spacing,
  );

  /// Roboto, or the letter that the maker of the phone put in its place.
  static TextStyle _android(double size) => TextStyle(
    fontFamily: 'sans-serif',
    fontSize: size,
    fontWeight: .w400,
    height: 1.4,
    leadingDistribution: .even,
    letterSpacing: 0,
  );
}

extension StrongText on TextStyle {
  /// What rules the line.
  TextStyle get strong => copyWith(fontWeight: .w600);
}
