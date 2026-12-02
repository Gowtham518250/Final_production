/// Compile-time distribution type for payment-detection features.
///
/// Builds must pass --dart-define=APP_DISTRIBUTION=play or direct.
abstract final class AppDistribution {
  static const String value = String.fromEnvironment(
    'APP_DISTRIBUTION',
    defaultValue: 'play',
  );

  static bool get isPlay => value != 'direct';
  static bool get isDirect => value == 'direct';
}
