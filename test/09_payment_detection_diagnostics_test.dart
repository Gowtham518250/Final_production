import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'PAYMENT DETECTION: requires real Android SMS test',
    () {
      expect(true, isTrue);
    },
    skip:
        'Run on a real Android device. Verify SMS permission, incoming message reception, background service, parser, deduplication, and invoice/Khata commit.',
  );
}
