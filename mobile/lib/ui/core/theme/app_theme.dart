import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';
import 'package:soldout/ui/core/theme/app_metrics.dart';
import 'package:soldout/ui/core/theme/app_text.dart';

/// One theme, light on purpose. Between the systems only the letter changes.
abstract final class AppTheme {
  static ThemeData of(TargetPlatform platform) {
    final body = AppText.body(platform);
    return ThemeData(
      platform: platform,
      fontFamily: body.fontFamily,
      colorScheme: _colors,
      scaffoldBackgroundColor: AppColors.paper,
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.sand,
      textTheme: TextTheme(
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: AppText.support(platform),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: body.strong.copyWith(color: AppColors.ink),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const .all(AppSpacing.md),
        hintStyle: body.copyWith(color: AppColors.inkSoft),
        enabledBorder: _outline(AppLines.field),
        focusedBorder: _outline(AppLines.ink.copyWith(width: 2)),
        errorBorder: _outline(AppLines.field.copyWith(color: AppColors.red)),
        focusedErrorBorder: _outline(
          AppLines.field.copyWith(color: AppColors.red, width: 2),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.vermilion,
        selectionHandleColor: AppColors.vermilion,
        selectionColor: AppColors.vermilionDashes,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: body.copyWith(color: AppColors.card),
        elevation: 0,
        behavior: .fixed,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.card,
        elevation: 0,
        modalBarrierColor: _veil,
        shape: Border(top: AppLines.ink),
        constraints: BoxConstraints(maxWidth: AppSizes.column),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        elevation: 0,
        barrierColor: _veil,
        shape: const RoundedRectangleBorder(
          borderRadius: .all(AppRadii.md),
          side: AppLines.ink,
        ),
        titleTextStyle: AppText.section.copyWith(color: AppColors.ink),
        contentTextStyle: body.copyWith(color: AppColors.ink),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: body.strong),
      ),
      navigationBarTheme: _bar(AppText.tab(platform)),
      navigationRailTheme: _rail(platform),
      cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
        primaryColor: AppColors.vermilionDeep,
        barBackgroundColor: AppColors.card,
        textTheme: CupertinoTextThemeData(
          tabLabelTextStyle: AppText.tab(platform),
        ),
      ),
    );
  }

  static NavigationBarThemeData _bar(TextStyle label) => NavigationBarThemeData(
    backgroundColor: AppColors.card,
    elevation: 0,
    indicatorColor: AppColors.vermilionTint,
    iconTheme: const WidgetStateProperty.fromMap({
      WidgetState.selected: IconThemeData(color: AppColors.vermilionDeep),
      WidgetState.any: IconThemeData(color: AppColors.inkSoft),
    }),
    labelTextStyle: WidgetStateProperty.fromMap({
      WidgetState.selected: label.copyWith(
        color: AppColors.ink,
        fontWeight: .w700,
      ),
      WidgetState.any: label.copyWith(color: AppColors.inkSoft),
    }),
  );

  /// The tabs of a wide screen, in the manner of the bar of each system.
  static NavigationRailThemeData _rail(TargetPlatform platform) {
    final isApple = platform == .iOS || platform == .macOS;
    final label = AppText.tab(platform);
    return NavigationRailThemeData(
      backgroundColor: AppColors.card,
      elevation: 0,
      labelType: .all,
      useIndicator: !isApple,
      indicatorColor: isApple ? null : AppColors.vermilionTint,
      selectedIconTheme: const IconThemeData(color: AppColors.vermilionDeep),
      unselectedIconTheme: const IconThemeData(color: AppColors.inkSoft),
      selectedLabelTextStyle: isApple
          ? label.copyWith(color: AppColors.vermilionDeep)
          : label.copyWith(color: AppColors.ink, fontWeight: .w700),
      unselectedLabelTextStyle: label.copyWith(color: AppColors.inkSoft),
    );
  }

  /// Over the screen that a sheet or a question waits on.
  static const _veil = Color(0x66000000);

  static const _colors = ColorScheme.light(
    primary: AppColors.vermilion,
    primaryContainer: AppColors.vermilionTint,
    onPrimaryContainer: AppColors.vermilionDeep,
    secondary: AppColors.ink,
    onSecondary: AppColors.card,
    error: AppColors.red,
    errorContainer: AppColors.redTint,
    onErrorContainer: AppColors.red,
    surface: AppColors.paper,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkSoft,
    outline: AppColors.fieldLine,
    outlineVariant: AppColors.ruleSoft,
    inverseSurface: AppColors.ink,
    onInverseSurface: AppColors.card,
    // Paper is flat, even in the pieces that Material draws by itself.
    shadow: Color(0x00000000),
    surfaceTint: Color(0x00000000),
  );

  static OutlineInputBorder _outline(BorderSide side) => OutlineInputBorder(
    borderRadius: const .all(AppRadii.md),
    borderSide: side,
  );
}
