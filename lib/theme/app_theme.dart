import 'package:flutter/material.dart';

import 'rm_theme.dart';

@Deprecated('Use RmTheme.build instead')
abstract final class AppTheme {
  static ThemeData get lightTheme => RmTheme.build(Brightness.light);
  static ThemeData get darkTheme => RmTheme.build(Brightness.dark);

  static ThemeData buildTheme(Brightness brightness) =>
      RmTheme.build(brightness);

  static const darkTextPrimary = Color(0xFFF8FAFC);
  static const darkTextSecondary = Color(0xFFCBD5E1);
  static const darkBorder = Color(0xFF334155);
}
