import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android manifest declares SMS-only payment detection safely', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest.contains('RECEIVE_SMS'), isTrue);
    expect(manifest.contains('READ_SMS'), isTrue);
    expect(manifest.contains('@string/app_sensitive_access_purpose'), isTrue);
    expect(manifest.contains('BIND_ACCESSIBILITY_SERVICE'), isFalse);
    expect(manifest.contains('BIND_NOTIFICATION_LISTENER_SERVICE'), isFalse);
  });

  test(
    'Play disclosure copy exists in Android strings and public privacy page',
    () {
      final strings = File(
        'android/app/src/main/res/values/strings.xml',
      ).readAsStringSync();
      expect(strings.contains('app_sensitive_access_purpose'), isTrue);
      expect(strings.contains('Incoming SMS access'), isTrue);
      expect(strings.contains('Manual billing remains available'), isTrue);

      final privacy = File('web/privacy.html').readAsStringSync();
      expect(privacy.contains('Why we read SMS'), isTrue);
      expect(privacy.contains('Manual billing remains available'), isTrue);
    },
  );

  test(
    'in-app SMS disclosure names retained fields and manual billing fallback',
    () {
      final disclosure = File(
        'lib/notification_access_disclosure.dart',
      ).readAsStringSync();
      expect(disclosure.contains('incoming SMS'), isTrue);
      expect(disclosure.contains('amount and reference details'), isTrue);
      expect(disclosure.contains('recording sales manually'), isTrue);
    },
  );
}
