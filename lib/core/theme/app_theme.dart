import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/core/theme/app_spacing.dart';
import 'package:kom/core/theme/app_typography.dart';

export 'app_colors.dart';
export 'app_spacing.dart';
export 'app_typography.dart';

final class AppTheme {
  const AppTheme._();

  static ThemeData get darkTheme {
    final TextTheme textTheme = AppTypography.textTheme;
    const Size minTouchSize = Size(
      AppSpacing.minTouchTarget,
      AppSpacing.minTouchTarget,
    );
    const RoundedRectangleBorder buttonShape = RoundedRectangleBorder(
      borderRadius: AppRadii.buttonRadius,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgNightSky,
      canvasColor: AppColors.bgCityGround,
      colorScheme: ColorScheme.dark(
        primary: AppColors.goldPrimary,
        onPrimary: AppColors.bgNightSky,
        primaryContainer: AppColors.borderGoldDark,
        onPrimaryContainer: AppColors.goldBright,
        secondary: AppColors.neonTechAccent,
        onSecondary: AppColors.bgNightSky,
        tertiary: AppColors.goldBright,
        onTertiary: AppColors.bgNightSky,
        surface: AppColors.hudPanelDark,
        surfaceContainerHighest: AppColors.hudPanelElevated,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        outline: AppColors.borderGoldDark,
        outlineVariant: AppColors.borderGoldDark.withValues(alpha: 0.4),
        error: AppColors.statusDanger,
        onError: AppColors.textPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.hudPanelDark,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: AppColors.goldBright),
        shape: Border(
          bottom: BorderSide(
            color: AppColors.borderGoldDark.withValues(alpha: 0.6),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.hudPanelDark,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.hudPanelElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardLargeRadius,
          side: BorderSide(color: AppColors.borderGoldDark),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.hudPanelElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.cardLarge),
          ),
          side: BorderSide(color: AppColors.borderGoldDark),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.goldBright,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.goldPrimary,
        dividerColor: AppColors.borderGoldDark.withValues(alpha: 0.4),
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelMedium,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.bgCityGround,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        labelStyle: textTheme.bodyMedium,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary.withValues(alpha: 0.7),
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(
            color: AppColors.borderGoldDark.withValues(alpha: 0.7),
          ),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: AppColors.goldPrimary, width: 1.5),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: AppColors.statusDanger),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppRadii.buttonRadius,
          borderSide: BorderSide(color: AppColors.statusDanger, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.hudPanelElevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.buttonRadius,
          side: BorderSide(color: AppColors.borderGoldDark),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.hudPanelElevated,
        selectedColor: AppColors.goldPrimary.withValues(alpha: 0.2),
        labelStyle: textTheme.labelMedium?.copyWith(
          color: AppColors.textPrimary,
        ),
        side: BorderSide(
          color: AppColors.borderGoldDark.withValues(alpha: 0.6),
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.chipRadius),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.borderGoldDark.withValues(alpha: 0.4),
        thickness: 1,
        space: AppSpacing.md,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: minTouchSize,
          backgroundColor: AppColors.goldPrimary,
          foregroundColor: AppColors.bgNightSky,
          disabledBackgroundColor: AppColors.hudPanelElevated,
          disabledForegroundColor: AppColors.textSecondary.withValues(
            alpha: 0.5,
          ),
          elevation: 0,
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minTouchSize,
          backgroundColor: AppColors.goldPrimary,
          foregroundColor: AppColors.bgNightSky,
          disabledBackgroundColor: AppColors.hudPanelElevated,
          disabledForegroundColor: AppColors.textSecondary.withValues(
            alpha: 0.5,
          ),
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minTouchSize,
          backgroundColor: AppColors.hudPanelElevated,
          foregroundColor: AppColors.goldBright,
          side: const BorderSide(color: AppColors.borderGoldDark),
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: minTouchSize,
          foregroundColor: AppColors.goldBright,
          textStyle: textTheme.labelLarge,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          shape: buttonShape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: minTouchSize,
          foregroundColor: AppColors.goldBright,
          shape: buttonShape,
        ),
      ),
    );
  }
}
