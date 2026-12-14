import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/first_release_features.dart';

void main() {
  group('First-release feature scope', () {
    test('the three deferred modules are disabled', () {
      expect(FirstReleaseFeatureFlags.onlineShopping, isFalse);
      expect(FirstReleaseFeatureFlags.paymentDetection, isFalse);
      expect(FirstReleaseFeatureFlags.growMyShop, isFalse);
    });

    testWidgets('legacy feature links show the unavailable screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FirstReleaseUnavailablePage(
            featureName: 'Online Shopping',
          ),
        ),
      );

      expect(
        find.text('Online Shopping is not included in the first release.'),
        findsOneWidget,
      );
      expect(find.textContaining('Your shop data'), findsOneWidget);
    });
  });
}
