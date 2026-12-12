import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global Retail Mind appearance controller.
///
/// Modes:
/// - auto: keeps the standard light palette
/// - light: always light
/// - dark: always dark
///
/// The default appearance remains light and consistent throughout the day.
enum RetailThemeMode { auto, light, dark }

class AppThemeController extends ChangeNotifier {
  static const _preferenceKey = 'retail_mind_theme_mode';
  static const _dayStartHour = 7;
  static const _nightStartHour = 19;

  RetailThemeMode _mode = RetailThemeMode.light;
  Timer? _clockTimer;
  late bool _lastEffectiveDark;

  AppThemeController() {
    _lastEffectiveDark = isDark;
    unawaited(_load());
    _startClock();
  }

  RetailThemeMode get mode => _mode;

  /// Whether the current effective palette is dark.
  bool get isDark {
    switch (_mode) {
      case RetailThemeMode.dark:
        return true;
      case RetailThemeMode.light:
        return false;
      case RetailThemeMode.auto:
        // Keep a single consistent light/white background for the entire day.
        return false;
    }
  }

  ThemeMode get themeMode => isDark ? ThemeMode.dark : ThemeMode.light;

  String get modeLabel {
    switch (_mode) {
      case RetailThemeMode.auto:
        return 'Auto • Light';
      case RetailThemeMode.light:
        return 'Light';
      case RetailThemeMode.dark:
        return 'Dark';
    }
  }

  IconData get modeIcon {
    switch (_mode) {
      case RetailThemeMode.auto:
        return Icons.wb_twilight_rounded;
      case RetailThemeMode.light:
        return Icons.light_mode_rounded;
      case RetailThemeMode.dark:
        return Icons.dark_mode_rounded;
    }
  }

  bool get isAuto => _mode == RetailThemeMode.auto;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_preferenceKey);

      switch (raw) {
        case 'light':
          _mode = RetailThemeMode.light;
          break;
        case 'dark':
          _mode = RetailThemeMode.dark;
          break;
        default:
          _mode = RetailThemeMode.light;
      }

      _lastEffectiveDark = isDark;
      notifyListeners();
    } catch (_) {
      // Keep the safe default: automatic day/night mode.
    }
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_mode == RetailThemeMode.auto) {
        final currentDark = isDark;
        if (currentDark != _lastEffectiveDark) {
          _lastEffectiveDark = currentDark;
          notifyListeners();
        }
      }
    });
  }

  Future<void> setMode(RetailThemeMode mode) async {
    if (_mode == mode) return;

    _mode = mode;
    _lastEffectiveDark = isDark;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_preferenceKey, mode.name);
    } catch (_) {
      // Theme still changes for the current session even if persistence fails.
    }
  }

  Future<void> setAuto() => setMode(RetailThemeMode.auto);

  Future<void> setDark(bool enabled) =>
      setMode(enabled ? RetailThemeMode.dark : RetailThemeMode.light);

  Future<void> toggleManual() => setDark(!isDark);

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }
}
