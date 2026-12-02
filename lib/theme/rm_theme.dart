import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

import 'rm_colors.dart';
import 'rm_radius.dart';
import 'rm_typography.dart';

abstract final class RmTheme {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = isDark
        ? const ColorScheme.dark(
            primary: RmColors.primary,
            onPrimary: Colors.white,
            secondary: RmColors.navy,
            onSecondary: Colors.white,
            surface: Color(0xFF0F172A),
            onSurface: Color(0xFFF8FAFC),
            error: RmColors.error,
            onError: Colors.white,
            outline: Color(0xFF334155),
          )
        : const ColorScheme.light(
            primary: RmColors.primary,
            onPrimary: Colors.white,
            secondary: RmColors.navy,
            onSecondary: Colors.white,
            surface: Colors.white,
            onSurface: RmColors.navy,
            error: RmColors.error,
            onError: Colors.white,
            outline: RmColors.slate200,
          );
    final textTheme = RmTypography.textTheme(brightness);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? const Color(0xFF0B1220)
          : RmColors.slate50,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        shape: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: RmRadius.card,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF172033) : RmColors.slate50,
        border: OutlineInputBorder(
          borderRadius: RmRadius.input,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: RmRadius.input,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: RmRadius.input,
          borderSide: const BorderSide(color: RmColors.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: RmRadius.mediumRadius),
          textStyle: textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontSize: 16,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: RmRadius.mediumRadius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: RmRadius.input),
        side: BorderSide(color: scheme.outline),
        labelStyle: textTheme.bodySmall,
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 12,
        minTileHeight: 56,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: RmColors.primary,
        unselectedLabelColor: isDark
            ? const Color(0xFFCBD5E1)
            : RmColors.slate600,
        indicatorColor: RmColors.primary,
        dividerColor: scheme.outline,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surface,
        indicatorColor: RmColors.infoTint,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: RmTypography.fontFamily,
            fontFamilyFallback: RmTypography.fontFamilyFallback,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? RmColors.primary
                : scheme.onSurface,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outline,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? RmColors.slate700 : RmColors.slate900,
        contentTextStyle: RmTypography.body.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: RmRadius.mediumRadius),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: RmRadius.sheet),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(RmRadius.large),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 2,
        highlightElevation: 2,
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      visualDensity: VisualDensity.standard,
      splashFactory: NoSplash.splashFactory,
    );
  }
}
