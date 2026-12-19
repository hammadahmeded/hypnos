import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum AppThemeMode { obsidianLime, amoledBlack }

class AppColors {
  // Light-dark greyish canvas
  static const background = Color(0xFF1A1B1F);
  // Deep matte black main card surfaces
  static const surface = Color(0xFF0D0E11);
  static const surfaceElevated = Color(0xFF131418);
  static const border = Color(0xFF282A31);

  // Lime yellow primary component accent
  static const accent = Color(0xFFD4F440);
  static const accentDim = Color(0xFF252915);
  static const onAccent = Color(0xFF0B0C0E);

  // Cool electric blue secondary accent
  static const accentBlue = Color(0xFF5B9EFF);
  static const accentBlueDim = Color(0xFF172233);

  static const textPrimary = Color(0xFFF4F4F6);
  static const textSecondary = Color(0xFF9A9CA6);
  static const textMuted = Color(0xFF666873);

  static const danger = Color(0xFFE06C6C);
  static const success = Color(0xFFD4F440);
}

class AppTheme {
  static final ValueNotifier<AppThemeMode> modeNotifier =
      ValueNotifier<AppThemeMode>(AppThemeMode.obsidianLime);

  static AppThemeMode parseMode(String? name) {
    return AppThemeMode.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AppThemeMode.obsidianLime,
    );
  }

  static void setMode(AppThemeMode mode) {
    if (modeNotifier.value != mode) {
      modeNotifier.value = mode;
    }
    SystemChrome.setSystemUIOverlayStyle(overlayStyleFor(mode));
  }

  static SystemUiOverlayStyle overlayStyleFor(AppThemeMode mode) {
    final navColor = mode == AppThemeMode.obsidianLime
        ? AppColors.surface
        : Colors.black;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: navColor,
      systemNavigationBarIconBrightness: Brightness.light,
    );
  }

  static ColorFilter? colorFilterFor(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.obsidianLime:
        return null;
      case AppThemeMode.amoledBlack:
        return const ColorFilter.matrix(<double>[
          1.08, 0, 0, 0, -20,
          0, 1.08, 0, 0, -20,
          0, 0, 1.08, 0, -20,
          0, 0, 0, 1, 0,
        ]);
    }
  }

  static ThemeData get dark => forMode(AppThemeMode.obsidianLime);

  static ThemeData forMode(AppThemeMode mode) {
    final bg = mode == AppThemeMode.obsidianLime
        ? AppColors.background
        : Colors.black;
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        surface: AppColors.surface,
        primary: AppColors.accent,
        secondary: AppColors.accentBlue,
        onPrimary: AppColors.onAccent,
        onSurface: AppColors.textPrimary,
        error: AppColors.danger,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      dividerColor: AppColors.border,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.onAccent;
          }
          return AppColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.accent;
          }
          return AppColors.background;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.accent;
          }
          return AppColors.border;
        }),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: AppColors.textPrimary),
        bodyMedium: TextStyle(color: AppColors.textSecondary),
      ),
    );
  }
}
