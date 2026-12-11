import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../visual_widgets.dart';

/// Unified Theme for RETAIL MIND (synced with AppColors design system)
class AppTheme {
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.brandEmerald,
      tertiary: AppColors.upiBlue,
      error: AppColors.danger,
      surface: AppColors.surface,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      scaffoldBackgroundColor: AppColors.surfaceOffWhite,
      cardColor: AppColors.surface,
      dividerColor: AppColors.cardBorder,
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandEmerald,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryIndigoLight,
      primary: AppColors.primaryIndigoLight,
      secondary: AppColors.brandEmeraldLight,
      tertiary: AppColors.upiBlue,
      error: AppColors.danger,
      surface: AppColors.darkSurface,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
      scaffoldBackgroundColor: AppColors.darkBackground,
      cardColor: AppColors.darkCard,
      dividerColor: AppColors.darkBorder,
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        backgroundColor: AppColors.darkBackground,
        foregroundColor: AppColors.darkTextPrimary,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: AppColors.primaryIndigoLight,
            width: 2,
          ),
        ),
      ),
    );
  }

  // Unified semantic constants
  static const brandNavy = AppColors.primaryNavy;
  static const primaryColor = AppColors.primary;
  static const secondaryColor = AppColors.brandEmerald;
  static const accentColor = AppColors.kiranaAmber;
  static const errorColor = AppColors.danger;
  static const warningColor = AppColors.kiranaAmber;
  static const successColor = AppColors.brandEmerald;

  static const lightBackground = AppColors.surfaceOffWhite;
  static const lightCard = AppColors.surface;
  static const lightTextPrimary = AppColors.textPrimary;
  static const lightTextSecondary = AppColors.textSecondary;
  static const lightBorder = AppColors.cardBorder;

  static const darkBackground = AppColors.darkBackground;
  static const darkCard = AppColors.darkCard;
  static const darkTextPrimary = AppColors.darkTextPrimary;
  static const darkTextSecondary = AppColors.darkTextSecondary;
  static const darkBorder = AppColors.darkBorder;
}

/// Theme switcher widget
class ThemeSwitcher extends StatelessWidget {
  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;

  const ThemeSwitcher({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.light_mode, color: AppTheme.lightTextSecondary),
        const SizedBox(width: 8),
        Switch(
          value: isDarkMode,
          onChanged: onThemeChanged,
          activeThumbColor: AppTheme.primaryColor,
        ),
        const SizedBox(width: 8),
        Icon(Icons.dark_mode, color: AppTheme.darkTextSecondary),
      ],
    );
  }
}

/// Theme extension for custom colors
extension ThemeExtension on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get primaryColor => AppTheme.primaryColor;
  Color get secondaryColor => AppTheme.secondaryColor;
  Color get accentColor => AppTheme.accentColor;
  Color get errorColor => AppTheme.errorColor;
  Color get warningColor => AppTheme.warningColor;
  Color get successColor => AppTheme.successColor;
}
