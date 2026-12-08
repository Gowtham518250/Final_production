import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:retail_mind/background_sync_worker.dart';
import 'package:retail_mind/operation_queue_service.dart';
import 'package:retail_mind/uuid_service.dart';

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
    test('retry exhaustion cancels without deadlocking the queue lock', () async {
      final directory = await Directory.systemTemp.createTemp(
        'retail-mind-operation-queue-test-',
      );
      try {
        Hive.init(directory.path);
        final operations = await Hive.openBox('sync_operations_v2');
        await Hive.openBox('sync_queue_metadata');

        final operation = Operation(
          operationId: 'create_sale_retry_limit_test',
          type: OperationType.createSale,
          payload: const <String, dynamic>{'invoice_number': 'TEST-1'},
          status: OperationStatus.pending,
          retryCount: 10,
          createdTime: DateTime.now(),
          priority: OperationPriority.high,
          deviceId: 'test-device',
          userId: 123,
        );
        await operations.put(operation.operationId, operation.toJson());

        await OperationQueueService.instance
            .markFailed(operation.operationId, error: 'test failure')
            .timeout(const Duration(seconds: 2));

        final stored = Operation.fromJson(
          Map<String, dynamic>.from(operations.get(operation.operationId)),
        );
        expect(stored.status, OperationStatus.cancelled);
        expect(stored.lastError, 'Max retries exceeded');
      } finally {
        await Hive.close();
        await directory.delete(recursive: true);
      }
    });
  });
}
