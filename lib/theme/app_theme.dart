import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_motion.dart';
import '../visual_widgets.dart';
import 'retail_tokens.dart';

/// Unified Theme for RETAIL MIND mounting [RetailTokens] across Light, Dark,
/// and High-Contrast themes with no-ink splash chrome.
class AppTheme {
  static ThemeData get lightTheme =>
      _buildTheme(brightness: Brightness.light, tokens: RetailTokens.light);

  static ThemeData get darkTheme =>
      _buildTheme(brightness: Brightness.dark, tokens: RetailTokens.dark);

  static ThemeData get highContrastLightTheme => _buildTheme(
        brightness: Brightness.light,
        tokens: RetailTokens.highContrastLight,
        highContrast: true,
      );

  static ThemeData get highContrastDarkTheme => _buildTheme(
        brightness: Brightness.dark,
        tokens: RetailTokens.highContrastDark,
        highContrast: true,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required RetailTokens tokens,
    bool highContrast = false,
  }) {
    final isDark = brightness == Brightness.dark;
    final baseTextTheme =
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: tokens.brandPrimary,
      primary: tokens.brandPrimary,
      onPrimary: tokens.textInverse,
      secondary: tokens.statusSuccess,
      onSecondary: tokens.textInverse,
      tertiary: tokens.statusInfo,
      error: tokens.statusDanger,
      surface: tokens.surfaceCard,
      onSurface: tokens.textPrimary,
      brightness: brightness,
      contrastLevel: highContrast ? 1.0 : 0.0,
    );

    final borderWidth = highContrast ? 1.6 : 1.0;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      pageTransitionsTheme: kSmoothPageTransitionsTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: GoogleFonts.interTextTheme(baseTextTheme).apply(
        bodyColor: tokens.textPrimary,
        displayColor: tokens.textPrimary,
      ),
      scaffoldBackgroundColor: tokens.surfaceCanvas,
      cardColor: tokens.surfaceCard,
      dividerColor: tokens.borderSubtle,
      dividerTheme: DividerThemeData(
        color: tokens.borderSubtle,
        thickness: borderWidth,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusCard),
          side: BorderSide(color: tokens.borderSubtle, width: borderWidth),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        backgroundColor: isDark ? tokens.surfaceCanvas : tokens.brandPrimary,
        foregroundColor: isDark ? tokens.textPrimary : tokens.textInverse,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceField,
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: RetailTokens.spaceMd,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          borderSide: BorderSide(color: tokens.borderSubtle, width: borderWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          borderSide: BorderSide(color: tokens.borderSubtle, width: borderWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          borderSide: BorderSide(color: tokens.brandPrimary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          borderSide: BorderSide(color: tokens.statusDanger, width: borderWidth),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          borderSide: BorderSide(color: tokens.statusDanger, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceSubtle,
        selectedColor: tokens.brandTint,
        side: BorderSide(color: tokens.borderSubtle, width: borderWidth),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        labelStyle: TextStyle(
          color: tokens.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.textSecondary,
        textColor: tokens.textPrimary,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.statusSuccess,
        foregroundColor: tokens.textInverse,
        elevation: 2,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: isDark ? tokens.brandPrimary : tokens.statusSuccess,
          foregroundColor: tokens.textInverse,
          elevation: 0,
          splashFactory: NoSplash.splashFactory,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RetailTokens.radiusField),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            letterSpacing: 0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.statusSuccess,
          splashFactory: NoSplash.splashFactory,
          side: BorderSide(color: tokens.statusSuccess, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RetailTokens.radiusField),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.brandPrimary,
          splashFactory: NoSplash.splashFactory,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.brandPrimary,
          foregroundColor: tokens.textInverse,
          elevation: 0,
          splashFactory: NoSplash.splashFactory,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RetailTokens.radiusField),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusSheet),
          side: BorderSide(color: tokens.borderSubtle, width: borderWidth),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surfaceSubtle : tokens.heroNavyStart,
        contentTextStyle: TextStyle(
          color: isDark ? tokens.textPrimary : Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RetailTokens.radiusControl),
          side: isDark
              ? BorderSide(color: tokens.borderSubtle, width: borderWidth)
              : BorderSide.none,
        ),
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }

  // Unified semantic constants (legacy aliases preserved cleanly)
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

/// Adaptive theme switcher widget.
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
    final tokens = context.tokens;
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.light_mode, color: tokens.textSecondary),
          ),
          const SizedBox(width: RetailTokens.spaceXs),
          Switch.adaptive(
            key: const ValueKey<String>('theme-mode-switch'),
            value: isDarkMode,
            onChanged: onThemeChanged,
          ),
          const SizedBox(width: RetailTokens.spaceXs),
          ExcludeSemantics(
            child: Icon(Icons.dark_mode, color: tokens.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Theme extension helpers for backwards-compatible callers.
extension RetailThemeContext on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get primaryColor => tokens.brandPrimary;
  Color get secondaryColor => tokens.statusSuccess;
  Color get accentColor => tokens.statusWarning;
  Color get errorColor => tokens.statusDanger;
  Color get warningColor => tokens.statusWarning;
  Color get successColor => tokens.statusSuccess;
}
