import 'package:flutter/material.dart';

/// Compile-time scope switches for the first public Retail Mind release.
///
/// Keep the feature implementations in the codebase; turning one of these
/// switches on in a later release restores its UI and startup integration.
class FirstReleaseFeatureFlags {
  FirstReleaseFeatureFlags._();

  static const bool onlineShopping = false;
  static const bool paymentDetection = false;
  static const bool growMyShop = false;
}

/// Safe landing page for old deep links and notifications that point to a
/// feature intentionally omitted from the first release.
class FirstReleaseUnavailablePage extends StatelessWidget {
  final String featureName;

  const FirstReleaseUnavailablePage({
    super.key,
    required this.featureName,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Retail Mind')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_clock_rounded,
                  size: 52,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  '$featureName is not included in the first release.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your shop data and the rest of your Retail Mind workspace '
                  'remain available. This feature may be introduced in a '
                  'future update.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.45,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
