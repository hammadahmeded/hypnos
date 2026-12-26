import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum AppThemeMode { obsidianLime, lumyTwilight, amoledBlack, bevelDaylight }

enum AppAccentTheme {
  electricLime('uCal Volt', Color(0xFFD4F440), 0.0),
  cyberCyan('Lumy Sapphire', Color(0xFF4CA7F8), 118.0),
  emeraldMint('Bevel Emerald', Color(0xFF2EE59D), 68.0),
  violetPulse('Twilight Indigo', Color(0xFFA78BFA), 195.0),
  crimsonNight('Lumy Sunset', Color(0xFFFF7A59), 298.0);

  final String label;
  final Color swatch;
  final double hueDegrees;

  const AppAccentTheme(this.label, this.swatch, this.hueDegrees);
}

class AppColors {
  // Deep velvet-obsidian canvas (inspired by uCal / Linear dark craft)
  static const background = Color(0xFF0B0C10);
  // Layered dark glass card surfaces
  static const surface = Color(0xFF13151C);
  static const surfaceElevated = Color(0xFF1A1D26);
  static const border = Color(0xFF262A36);

  // Electric Volt primary accent
  static const accent = Color(0xFFD4F440);
  static const accentDim = Color(0xFF232813);
  static const onAccent = Color(0xFF090A0D);

  // Lumy Celestial Sapphire secondary accent
  static const accentBlue = Color(0xFF4CA7F8);
  static const accentBlueDim = Color(0xFF142336);

  static const textPrimary = Color(0xFFF5F6FA);
  static const textSecondary = Color(0xFF9EA3B2);
  static const textMuted = Color(0xFF636878);

  static const danger = Color(0xFFFF6B6B);
  static const success = Color(0xFFD4F440);

  // Liquid frosted glass & circular pill tokens
  static const glassFill = Color(0xBF12141C);
  static const glassFillLight = Color(0xD61B1F2B);
  static const glassBorder = Color(0x3DFFFFFF);
  static const glassBorderSoft = Color(0x1EFFFFFF);
  static const double radiusPill = 999.0;
  static const double radiusCard = 26.0;
  static const double radiusSheet = 30.0;
}

class AppTheme {
  static final ValueNotifier<AppThemeMode> modeNotifier =
      ValueNotifier<AppThemeMode>(AppThemeMode.obsidianLime);
  static final ValueNotifier<AppAccentTheme> accentNotifier =
      ValueNotifier<AppAccentTheme>(AppAccentTheme.electricLime);

  static AppThemeMode parseMode(String? name) {
    return AppThemeMode.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AppThemeMode.obsidianLime,
    );
  }

  static AppAccentTheme parseAccent(String? name) {
    return AppAccentTheme.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AppAccentTheme.electricLime,
    );
  }

  static void setMode(AppThemeMode mode) {
    if (modeNotifier.value != mode) {
      modeNotifier.value = mode;
    }
    SystemChrome.setSystemUIOverlayStyle(overlayStyleFor(mode));
  }

  static void setAccent(AppAccentTheme accent) {
    if (accentNotifier.value != accent) {
      accentNotifier.value = accent;
    }
  }

  /// Generates a smooth hue-rotation matrix that shifts accent colors across
  /// the entire app while preserving neutral dark greys and crisp white text.
  static ColorFilter? accentColorFilterFor(AppAccentTheme accent) {
    if (accent == AppAccentTheme.electricLime || accent.hueDegrees == 0.0) {
      return null;
    }
    final rad = accent.hueDegrees * math.pi / 180.0;
    final cosVal = math.cos(rad);
    final sinVal = math.sin(rad);
    const lumR = 0.213;
    const lumG = 0.715;
    const lumB = 0.072;

    return ColorFilter.matrix(<double>[
      lumR + cosVal * (1 - lumR) + sinVal * (-lumR),
      lumG + cosVal * (-lumG) + sinVal * (-lumG),
      lumB + cosVal * (-lumB) + sinVal * (1 - lumB),
      0, 0,
      lumR + cosVal * (-lumR) + sinVal * (0.143),
      lumG + cosVal * (1 - lumG) + sinVal * (0.140),
      lumB + cosVal * (-lumB) + sinVal * (-0.283),
      0, 0,
      lumR + cosVal * (-lumR) + sinVal * (-(1 - lumR)),
      lumG + cosVal * (-lumG) + sinVal * (lumG),
      lumB + cosVal * (1 - lumB) + sinVal * (lumB),
      0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  static SystemUiOverlayStyle overlayStyleFor(AppThemeMode mode) {
    final isLight = mode == AppThemeMode.bevelDaylight;
    final navColor = switch (mode) {
      AppThemeMode.obsidianLime => AppColors.surface,
      AppThemeMode.lumyTwilight => const Color(0xFF0C1628),
      AppThemeMode.amoledBlack => Colors.black,
      AppThemeMode.bevelDaylight => const Color(0xFFF2F3F7),
    };
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: navColor,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
    );
  }

  static ColorFilter? colorFilterFor(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.obsidianLime:
        return null;
      case AppThemeMode.lumyTwilight:
        // Subtle nocturnal sapphire-indigo atmospheric tint (Lumy twilight)
        return const ColorFilter.matrix(<double>[
          0.93, 0, 0, 0, -4,
          0, 0.98, 0, 0, 2,
          0, 0, 1.12, 0, 14,
          0, 0, 0, 1, 0,
        ]);
      case AppThemeMode.amoledBlack:
        return const ColorFilter.matrix(<double>[
          1.08, 0, 0, 0, -20,
          0, 1.08, 0, 0, -20,
          0, 0, 1.08, 0, -20,
          0, 0, 0, 1, 0,
        ]);
      case AppThemeMode.bevelDaylight:
        // Hue-preserving luminance inversion (InvertRGB * HueRotate(180°)):
        // Turns velvet-obsidian dark canvas into clean Bevel Daylight (#F2F3F7)
        // while keeping Sapphire, Emerald, Volt, and Coral hues faithful.
        return const ColorFilter.matrix(<double>[
          0.574, -1.430, -0.144, 0, 255,
          -0.426, -0.430, -0.144, 0, 255,
          -0.426, -1.430, 0.856, 0, 255,
          0, 0, 0, 1, 0,
        ]);
    }
  }

  static ThemeData get dark => forMode(AppThemeMode.obsidianLime);

  static ThemeData forMode(AppThemeMode mode) {
    final bg = switch (mode) {
      AppThemeMode.obsidianLime => AppColors.background,
      AppThemeMode.lumyTwilight => const Color(0xFF08101E),
      AppThemeMode.amoledBlack => Colors.black,
      AppThemeMode.bevelDaylight => AppColors.background,
    };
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
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.glassFillLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.radiusSheet),
          side: const BorderSide(color: AppColors.glassBorderSoft),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.glassFillLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppColors.radiusSheet),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
        ),
      ),
      chipTheme: const ChipThemeData(
        shape: StadiumBorder(),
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
