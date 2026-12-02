import 'package:flutter/material.dart';

abstract final class RmElevation {
  static const double none = 0;
  static const double soft = 2;

  static BorderSide cardBorder(Brightness brightness) => BorderSide(
    color: brightness == Brightness.dark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0),
  );

  static List<BoxShadow> get softShadow => const [
    BoxShadow(color: Color(0x140F172A), blurRadius: 8, offset: Offset(0, 2)),
  ];
}
