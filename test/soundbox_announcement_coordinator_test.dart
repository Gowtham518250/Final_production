import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/payment_detection_service.dart' show PdsConfig;
import 'package:retail_mind/payment_event.dart';
import 'package:retail_mind/soundbox_announcement_coordinator.dart';

PaymentEvent _credit({
  required String id,
  required String source,
  PaymentApp? app,
  String? reference,
  String? payer,
  DateTime? at,
}) => PaymentEvent(
  id: id,
  amount: 500,
  timestamp: at ?? DateTime(2026, 11, 7, 9, 0),
  app: app ?? (source == 'sms' ? PaymentApp.bankSms : PaymentApp.phonePe),
  payerName: payer,
  referenceId: reference,
  rawText: 'credited 500',
  detectionSource: source,
  direction: PaymentTransactionDirection.incomingCredit,
);

void main() {
  test('no-UTR app credit waits, then SMS UTR speaks once', () {
    final spoken = <String>[];
    void Function()? pending;
    final box = SoundboxAnnouncementCoordinator<String>(
      speak: (event, _) =>
          spoken.add('${event.id}:${event.normalizedReferenceId ?? 'none'}'),
      holdWindow: () => const Duration(milliseconds: 1500),
      schedule: (duration, callback) {
        pending = callback;
        return () => pending = null;
      },
    );

    final notification = _credit(id: 'n1', source: 'notification');
    final sms = _credit(
      id: 's1',
      source: 'sms',
      reference: '412345678901',
      payer: 'Ravi',
    );

    expect(box.notePrimary(notification, 'ui'), isTrue);
    expect(spoken, isEmpty);

    box.noteEcho(notification, sms);
    expect(spoken, ['n1:412345678901']);
    expect(pending, isNull);
  });

  test('hold expires as a single sound-box announcement', () {
    final spoken = <String>[];
    void Function()? pending;
    final box = SoundboxAnnouncementCoordinator<String>(
      speak: (event, _) => spoken.add(event.id),
      holdWindow: () => const Duration(milliseconds: 1500),
      schedule: (duration, callback) {
        pending = callback;
        return () => pending = null;
      },
    );

    expect(
      box.notePrimary(_credit(id: 'n1', source: 'notification'), 'ui'),
      isTrue,
    );
    pending!.call();
    expect(spoken, ['n1']);
  });

  test('a second distinct payment flushes the first hold', () {
    final spoken = <String>[];
    void Function()? pending;
    final box = SoundboxAnnouncementCoordinator<String>(
      speak: (event, _) => spoken.add(event.id),
      holdWindow: () => const Duration(milliseconds: 1500),
      schedule: (duration, callback) {
        pending = callback;
        return () => pending = null;
      },
    );

    expect(
      box.notePrimary(_credit(id: 'n1', source: 'notification'), 'ui'),
      isTrue,
    );
    expect(
      box.notePrimary(_credit(id: 'n2', source: 'notification'), 'ui'),
      isTrue,
    );
    expect(spoken, ['n1']);
    pending!.call();
    expect(spoken, ['n1', 'n2']);
  });

  test(
    'UTR on the first alert speaks immediately like a confirmed sound box',
    () {
      final spoken = <String>[];
      final box = SoundboxAnnouncementCoordinator<String>(
        speak: (event, _) => spoken.add(event.id),
        holdWindow: () => const Duration(milliseconds: 1500),
        schedule: (duration, callback) {
          return () {};
        },
      );

      expect(
        box.notePrimary(
          _credit(id: 'n1', source: 'notification', reference: '412345678901'),
          'ui',
        ),
        isFalse,
      );
      expect(spoken, isEmpty);
    },
  );
  test('reset clears recent cross-channel announcement memory', () {
    final box = SoundboxAnnouncementCoordinator<String>(
      speak: (_, _) {},
      holdWindow: () => Duration.zero,
    );
    final earlierNotification = _credit(
      id: 'earlier-no-utr',
      source: 'notification',
      payer: 'Ravi Kumar',
    );
    final laterSms = _credit(
      id: 'later-with-utr',
      source: 'sms',
      reference: '412345678901',
      payer: 'Ravi Kumar',
    );

    expect(box.notePrimary(earlierNotification, 'ui'), isFalse);
    // A one-sided UTR may enrich a recent notification from the other channel.
    expect(box.notePrimary(laterSms, 'ui'), isTrue);

    box.reset();

    // After reset, the later event is no longer shadowed by stale history.
    expect(box.notePrimary(laterSms, 'ui'), isFalse);
  });

  test(
    'merges PhonePe and Bank App notifications into a single announcement',
    () {
      final spoken = <String>[];
      void Function()? pending;
      final box = SoundboxAnnouncementCoordinator<String>(
        speak: (event, _) => spoken.add(
          '${event.id}:${event.payerName ?? ''}:${event.normalizedReferenceId ?? ''}',
        ),
        holdWindow: () => const Duration(seconds: 4),
        schedule: (duration, callback) {
          pending = callback;
          return () => pending = null;
        },
      );

      final phonePe = _credit(
        id: 'pp-1',
        source: 'notification',
        app: PaymentApp.phonePe,
        payer: 'Ramesh',
      );
      final hdfc = _credit(
        id: 'hdfc-1',
        source: 'notification',
        app: PaymentApp.hdfc,
        reference: '512345678901',
      );

      expect(box.matchesHeldReceipt(hdfc), isFalse);
      expect(box.notePrimary(phonePe, 'ui'), isTrue);
      expect(box.matchesHeldReceipt(hdfc), isTrue);
      expect(box.notePrimary(hdfc, 'ui'), isTrue);

      expect(spoken, ['pp-1:Ramesh:512345678901']);
      expect(pending, isNull);
    },
  );

  test(
    'distinct references on different notification apps announce separately',
    () {
      final spoken = <String>[];
      final box = SoundboxAnnouncementCoordinator<String>(
        speak: (event, _) => spoken.add(event.id),
        holdWindow: () => Duration.zero,
      );

      final phonePe = _credit(
        id: 'pp-1',
        source: 'notification',
        app: PaymentApp.phonePe,
        reference: '412345678901',
      );
      final hdfc = _credit(
        id: 'hdfc-2',
        source: 'notification',
        app: PaymentApp.hdfc,
        reference: '412345678902',
      );

      expect(box.notePrimary(phonePe, 'ui'), isFalse);
      expect(box.notePrimary(hdfc, 'ui'), isFalse);
    },
  );

  test('all sources (SMS + Notification) are enabled for multi-source reading', () {
    expect(PdsConfig.isSmsEnabled, isTrue);
    expect(PdsConfig.isNotificationEnabled, isTrue);
  });
}
