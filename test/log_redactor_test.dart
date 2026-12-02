import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/core/logging/log_redactor.dart';

void main() {
  test('LogRedactor removes personal and credential values', () {
    expect(
      LogRedactor.redact('OTP=123456 phone=9876543210 email=a@b.com'),
      isNot(contains('123456')),
    );
    expect(
      LogRedactor.redact('UPI_ID:merchant@bank token=secretvalue'),
      isNot(contains('merchant@bank')),
    );
  });
}
