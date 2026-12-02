import 'package:flutter/material.dart';

abstract final class RmTypography {
  static const String fontFamily = 'Inter';
  static const List<String> fontFamilyFallback = ['NotoSans'];

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static TextStyle money(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: color,
  );

  static TextTheme textTheme(Brightness brightness) {
    final foreground = brightness == Brightness.dark
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final secondary = brightness == Brightness.dark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);

    return TextTheme(
      bodySmall: body.copyWith(fontSize: 12, color: secondary),
      bodyMedium: body.copyWith(color: foreground),
      bodyLarge: body.copyWith(fontSize: 16, color: foreground),
      titleSmall: body.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      titleMedium: body.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
      titleLarge: body.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: foreground,
      ),
      headlineSmall: body.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: foreground,
      ),
    );
  }
}
