import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first release removes Payment Detection Android permissions', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    const deferredPermissions = <String>[
      'READ_SMS',
      'RECEIVE_SMS',
      'SEND_SMS',
      'WRITE_SMS',
      'RECEIVE_MMS',
      'RECEIVE_WAP_PUSH',
      'FOREGROUND_SERVICE_SPECIAL_USE',
      'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
    ];

    final permissionElements = RegExp(
      r'<uses-permission\b[^>]*/>',
      multiLine: true,
    ).allMatches(manifest).map((match) => match.group(0)!).toList();

    for (final permission in deferredPermissions) {
      final matchingElements = permissionElements
          .where((element) => element.contains('android.permission.$permission'))
          .toList();
      expect(matchingElements, hasLength(1), reason: permission);
      expect(
        matchingElements.single,
        contains('tools:node="remove"'),
        reason: '$permission must be removed from the merged manifest',
      );
    }

    expect(
      manifest,
      contains(
        'android:name="notification.listener.service.NotificationListener"\n            tools:node="remove"',
      ),
    );
    expect(
      manifest,
      contains(
        'android:name="id.flutter.flutter_background_service.BackgroundService"\n            tools:node="remove"',
      ),
    );
    expect(
      manifest,
      contains('android.permission.FOREGROUND_SERVICE'),
      reason: 'Keep generic foreground-service support for unrelated app services.',
    );
    expect(
      manifest,
      contains('android.permission.RECEIVE_BOOT_COMPLETED'),
      reason: 'Keep boot rescheduling support for unrelated notifications/jobs.',
    );
    expect(
      manifest,
      contains('android.permission.POST_NOTIFICATIONS'),
      reason: 'Normal app and Firebase notifications must remain available.',
    );
  });
}
