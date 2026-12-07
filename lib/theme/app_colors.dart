import 'package:flutter/material.dart';

/// Meu Ponto palette — orange identity + semantic status colours.
abstract final class AppColors {
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primary = Color(0xFFF97316);
  static const Color primaryDark = Color(0xFFEA580C);
  static const Color primaryLight = Color(0xFFFDBA74);
  static const Color primarySoft = Color(0xFFFFEDD5);
  static const Color primaryWash = Color(0xFFFFF7ED);
  static const Color secondary = Color(0xFFEA580C);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color tertiary = Color(0xFF3B82F6);
  static const Color primaryContainer = Color(0xFFFFEDD5);
  static const Color secondaryContainer = Color(0xFFFFF7ED);
  static const Color tertiaryContainer = Color(0xFFDBEAFE);
  static const Color ink = Color(0xFF1F2937);
  static const Color muted = Color(0xFF6B7280);
  static const Color line = Color(0xFFE5E7EB);
  static const Color outline = Color(0xFFD1D5DB);
  static const Color surfaceContainerLow = Color(0xFFF8FAFC);
  static const Color surfaceContainer = Color(0xFFF1F5F9);
  static const Color surfaceContainerHigh = Color(0xFFE2E8F0);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFEAB308);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF3B82F6);
  static const Color dayOff = Color(0xFF3B82F6);
  static const Color future = Color(0xFF9CA3AF);

  // Dark theme
  static const Color backgroundDark = Color(0xFF111827);
  static const Color surfaceDark = Color(0xFF1F2937);
  static const Color inkDark = Color(0xFFF9FAFB);
  static const Color mutedDark = Color(0xFF9CA3AF);
  static const Color lineDark = Color(0xFF374151);

  static AppColorRoles of(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return brightness == Brightness.dark
        ? AppColorRoles.dark
        : AppColorRoles.light;
  }
}

class AppColorRoles {
  const AppColorRoles({
    required this.background,
    required this.surface,
    required this.primary,
    required this.onPrimary,
    required this.primaryText,
    required this.secondary,
    required this.onSecondary,
    required this.tertiary,
    required this.primaryContainer,
    required this.secondaryContainer,
    required this.tertiaryContainer,
    required this.ink,
    required this.muted,
    required this.line,
    required this.outline,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Color background;
  final Color surface;
  final Color primary;
  final Color onPrimary;
  final Color primaryText;
  final Color secondary;
  final Color onSecondary;
  final Color tertiary;
  final Color primaryContainer;
  final Color secondaryContainer;
  final Color tertiaryContainer;
  final Color ink;
  final Color muted;
  final Color line;
  final Color outline;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color success;
  final Color warning;
  final Color danger;

  static const light = AppColorRoles(
    background: AppColors.background,
    surface: AppColors.surface,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryText: AppColors.ink,
    secondary: AppColors.secondary,
    onSecondary: AppColors.onSecondary,
    tertiary: AppColors.tertiary,
    primaryContainer: AppColors.primaryContainer,
    secondaryContainer: AppColors.secondaryContainer,
    tertiaryContainer: AppColors.tertiaryContainer,
    ink: AppColors.ink,
    muted: AppColors.muted,
    line: AppColors.line,
    outline: AppColors.outline,
    surfaceContainerLow: AppColors.surfaceContainerLow,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHigh: AppColors.surfaceContainerHigh,
    success: AppColors.success,
    warning: AppColors.warning,
    danger: AppColors.danger,
  );

  static const dark = AppColorRoles(
    background: AppColors.backgroundDark,
    surface: AppColors.surfaceDark,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryText: AppColors.inkDark,
    secondary: AppColors.primaryLight,
    onSecondary: AppColors.ink,
    tertiary: AppColors.tertiary,
    primaryContainer: Color(0xFF7C2D12),
    secondaryContainer: Color(0xFF292524),
    tertiaryContainer: Color(0xFF1E3A5F),
    ink: AppColors.inkDark,
    muted: AppColors.mutedDark,
    line: AppColors.lineDark,
    outline: AppColors.lineDark,
    surfaceContainerLow: Color(0xFF0B1220),
    surfaceContainer: Color(0xFF1F2937),
    surfaceContainerHigh: Color(0xFF374151),
    success: AppColors.success,
    warning: AppColors.warning,
    danger: AppColors.danger,
  );
}
