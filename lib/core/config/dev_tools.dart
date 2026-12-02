import 'package:flutter/foundation.dart';

/// Central configuration for developer-only routes and navigation.
///
/// Developer tools are available in debug builds or when the explicit
/// --dart-define=SHOW_DEV_TOOLS=true override is supplied.
abstract final class DevTools {
  static const bool _explicitOverride = bool.fromEnvironment(
    'SHOW_DEV_TOOLS',
    defaultValue: false,
  );

  static bool get isAvailable => kDebugMode || _explicitOverride;
}
