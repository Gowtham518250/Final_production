import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  test('Developer-only routes are not registered unconditionally', () {
    final source = File('lib/main.dart').readAsStringSync();
    for (final route in ['/system-mgmt', '/enterprise', '/email-setup']) {
      expect(
        RegExp(
          "if \\(DevTools\\.isAvailable\\)[\\s\\S]*?'${RegExp.escape(route)}'",
        ).hasMatch(source),
        isTrue,
        reason: '$route must be registered behind DevTools',
      );
    }
  });
}
