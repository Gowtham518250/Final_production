import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/worker_verification_policy.dart';

void main() {
  group('worker PIN verification response contract', () {
    test('accepts only a verified response with a valid worker identity', () {
      final result = WorkerVerificationPolicy.parsePinVerificationResponse(
        statusCode: 200,
        responseBody:
            '{"verified":true,"worker":{"id":12,"name":"Meena"}}',
      );

      expect(result.isVerified, isTrue);
      expect(result.worker, <String, dynamic>{'id': 12, 'name': 'Meena'});
    });

    test('rejects a success response that contains no worker identity', () {
      final result = WorkerVerificationPolicy.parsePinVerificationResponse(
        statusCode: 200,
        responseBody: '{"verified":true,"worker":{"name":"Meena"}}',
      );

      expect(result.isVerified, isFalse);
      expect(result.message, contains('invalid Staff Login response'));
    });

    test('does not treat a forbidden response as an expired owner session', () {
      final result = WorkerVerificationPolicy.parsePinVerificationResponse(
        statusCode: 403,
        responseBody: '{"detail":"Invalid Staff PIN"}',
      );

      expect(result.isVerified, isFalse);
      expect(result.message, '❌ Invalid Staff PIN');
    });

    test('explains duplicate PIN assignments and throttling', () {
      final duplicate = WorkerVerificationPolicy.parsePinVerificationResponse(
        statusCode: 409,
        responseBody: '{}',
      );
      final throttled = WorkerVerificationPolicy.parsePinVerificationResponse(
        statusCode: 429,
        responseBody: '{}',
      );

      expect(duplicate.message, contains('multiple staff accounts'));
      expect(throttled.message, contains('Too many PIN attempts'));
    });

    test('rejects malformed PINs before making an API request', () async {
      final result = await WorkerVerificationPolicy.verifyPin(pin: '12x4');

      expect(result.isVerified, isFalse);
      expect(result.message, contains('4-digit numeric'));
    });
  });
}
