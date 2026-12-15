import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first release removes SMS payment-detection permissions', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest.contains('android:name="android.permission.READ_SMS" tools:node="remove"'),
      isTrue,
    );
    expect(
      manifest.contains('android:name="android.permission.RECEIVE_SMS" tools:node="remove"'),
      isTrue,
    );
    expect(manifest.contains('android:name="android.permission.READ_SMS" />'), isFalse);
    expect(manifest.contains('android:name="android.permission.RECEIVE_SMS" />'), isFalse);
    expect(manifest.contains('BIND_ACCESSIBILITY_SERVICE'), isFalse);
    expect(manifest.contains('BIND_NOTIFICATION_LISTENER_SERVICE'), isFalse);
  });

  test('public privacy policy reflects deferred payment detection', () {
    final strings = File('android/app/src/main/res/values/strings.xml').readAsStringSync();
    final privacy = File('web/privacy.html').readAsStringSync();
    expect(strings.contains('app_sensitive_access_purpose'), isFalse);
    expect(privacy.contains('Payment detection is not included in the current release.'), isTrue);
    expect(privacy.contains('This release does not request access to SMS messages for payment detection.'), isTrue);
    expect(privacy.contains('Manual billing remains available.'), isTrue);
    expect(privacy.contains('Why we read SMS'), isFalse);
  });

  test('in-app SMS disclosure source retains its description and manual billing fallback', () {
    final disclosure = File('lib/notification_access_disclosure.dart').readAsStringSync();
    expect(disclosure.contains('incoming SMS'), isTrue);
    expect(disclosure.contains('amount and reference details'), isTrue);
    expect(disclosure.contains('recording sales manually'), isTrue);
  });
}
