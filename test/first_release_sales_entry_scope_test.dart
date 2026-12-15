import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Sales Entry keeps UPI QR but does not request payment-detection access',
    () {
      final source = File('lib/sales_entry_page.dart').readAsStringSync();

      expect(source, contains('QrImageView('));
      expect(source, contains(r'upi://pay?pa=$_upiId'));
      expect(source, isNot(contains('Enable Payment Detection')));
      expect(
        source,
        isNot(
          contains('Enable SMS & Notification Access to Auto-Detect Payments'),
        ),
      );
      expect(
        source,
        isNot(contains('Allow notification access and SMS permission')),
      );
      expect(source, isNot(contains('TRIPLE-CHANNEL DETECTION ACTIVE')));
      expect(
        source,
        isNot(contains('Secure Automatic Payment Detection Active')),
      );
      expect(source, isNot(contains('Auto-detecting payments...')));
      expect(
        source,
        isNot(contains('Use the Android app to auto-detect UPI.')),
      );
      expect(source, isNot(contains('Detected ₹')));
      expect(source, isNot(contains('_pendingDetectedPaymentAmount')));
      expect(source, contains('Mark as paid manually'));
      expect(source, contains('Confirm payment manually'));
    },
  );
}
