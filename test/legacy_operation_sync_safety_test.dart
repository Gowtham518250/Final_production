import 'package:flutter_test/flutter_test.dart';
import 'package:final_production/background_sync_worker.dart';
import 'package:final_production/operation_queue_service.dart';

void main() {
  group('legacy operation sync safety', () {
    test('parses actual server status instead of assuming JSON means success', () {
      expect(parseOperationResponseBody('{"status":"error"}')['status'], 'error');
      expect(
        parseOperationResponseBody('{"status":"duplicate"}')['status'],
        'duplicate',
      );
      expect(parseOperationResponseBody('not-json')['status'], 'error');
      expect(parseOperationResponseBody('{"message":"missing status"}')['status'], isNull);
    });

    test('disabled generic operations are not automatically retried', () {
      expect(
        isRetryableQueuedOperationError(
          'UNSUPPORTED_ENDPOINT_501: generic operation writes are disabled',
        ),
        isFalse,
      );
      expect(isRetryableQueuedOperationError('SocketException: offline'), isTrue);
      expect(isRetryableQueuedOperationError(null), isTrue);
    });
  });
}
