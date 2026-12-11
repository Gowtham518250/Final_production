import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/payment_detection_service.dart';
import 'package:retail_mind/payment_event.dart';
import 'package:retail_mind/payment_identity_matcher.dart';
import 'package:retail_mind/soundbox_announcement_coordinator.dart';

PaymentEvent _event({
  required String id,
  required String source,
  required String rawText,
  double amount = 500,
  String? referenceId,
  String? payerName,
  String? sourceEventKey,
  PaymentApp app = PaymentApp.phonePe,
  PaymentTransactionDirection direction =
      PaymentTransactionDirection.incomingCredit,
}) {
  return PaymentEvent(
    id: id,
    amount: amount,
    timestamp: DateTime(2026, 12, 11, 10, 0),
    app: app,
    payerName: payerName,
    referenceId: referenceId,
    sourceEventKey: sourceEventKey,
    rawText: rawText,
    detectionSource: source,
    direction: direction,
    decision: PaymentDecision.likely,
  );
}

void main() {
  group('SoundboxAnnouncementCoordinator duplicate suppression', () {
    test(
      'same event id enriched with UTR while held speaks only once',
      () {
        final spoken = <String>[];
        void Function()? pending;
        final coordinator = SoundboxAnnouncementCoordinator<String>(
          speak: (event, _) =>
              spoken.add('${event.id}:${event.normalizedReferenceId ?? 'none'}'),
          holdWindow: () => const Duration(milliseconds: 1500),
          schedule: (_, callback) {
            pending = callback;
            return () => pending = null;
          },
        );

        final held = _event(
          id: 'evt-1',
          source: 'notification',
          rawText: 'Received Rs 500 from Ravi',
          payerName: 'Ravi',
        );
        final enrichedSameId = held.copyWith(
          referenceId: '412345678901',
          detectionSource: 'notification+sms',
        );

        expect(coordinator.notePrimary(held, 'ui'), isTrue);
        expect(spoken, isEmpty);

        // Previously this flushed the held item AND returned false so caller
        // spoke the enriched item a second time. Now it must speak once.
        expect(coordinator.notePrimary(enrichedSameId, 'ui'), isTrue);
        expect(spoken, ['evt-1:412345678901']);
        expect(pending, isNull);
      },
    );

    test('recordExternalAnnouncement suppresses subsequent SMS echo', () {
      final spoken = <String>[];
      final coordinator = SoundboxAnnouncementCoordinator<String>(
        speak: (event, _) => spoken.add(event.id),
        holdWindow: () => Duration.zero,
      );

      final settledNotif = _event(
        id: 'notif-settled',
        source: 'notification',
        rawText: 'Received Rs 500 from Ravi',
        payerName: 'Ravi',
      );
      coordinator.recordExternalAnnouncement(settledNotif);

      final lateSms = _event(
        id: 'sms-late',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 500 credited to your A/c XX1234 from Ravi Ref 412345678901',
        payerName: 'Ravi',
        referenceId: '412345678901',
      );

      expect(coordinator.notePrimary(lateSms, 'ui'), isTrue);
      expect(spoken, isEmpty);
    });
  });

  group('PaymentIdentityMatcher Truecaller mirror suppression', () {
    test('truecaller mirror of trusted app notification resolves as echo', () {
      final t0 = DateTime(2026, 12, 11, 10, 0);
      final appNotif = SignalIdentity(
        id: 'n1',
        amount: 500,
        direction: 'credit',
        channel: 'notification|phonepe',
        origin: 'notification',
        at: t0,
      );
      final truecaller = SignalIdentity(
        id: 'tc1',
        amount: 500,
        direction: 'credit',
        channel: 'truecaller_notification|truecaller',
        origin: 'truecaller_notification',
        at: t0.add(const Duration(seconds: 3)),
      );

      final resolution = PaymentIdentityMatcher.resolve(truecaller, [appNotif]);
      expect(resolution.isEcho, isTrue);
      expect(resolution.reason, 'truecaller_mirror');
    });
  });

  group('Detection classification accuracy', () {
    test('credit card statements and spends are never classified as incoming credit', () {
      expect(
        VoiceBuilder.detectDirection(
          'Your HDFC Credit Card XX1234 statement of Rs 12,500 is generated.',
        ),
        isNot(PaymentDirection.credited),
      );
      expect(
        VoiceBuilder.detectDirection(
          'Rs 1,299 spent on Credit Card XX1234 at Amazon.',
        ),
        PaymentDirection.debited,
      );
    });

    test('self-transfer and autopay mandate are blocked from incoming sale credits', () {
      final selfTransfer = _event(
        id: 'self-1',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 2000 transferred to your own A/c XX5678. Self transfer.',
      );
      final mandate = _event(
        id: 'mandate-1',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'UPI AutoPay mandate of Rs 499 approved for Netflix. Rs 499 credited to your account.',
      );
      final validCredit = _event(
        id: 'credit-1',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 500 credited to your A/c XX1234 from Ravi. UTR 412345678901.',
        referenceId: '412345678901',
        payerName: 'Ravi',
      );

      expect(PaymentDetectionService.isSafeIncomingCredit(selfTransfer), isFalse);
      expect(PaymentDetectionService.isSafeIncomingCredit(mandate), isFalse);
      expect(PaymentDetectionService.isSafeIncomingCredit(validCredit), isTrue);
    });
  });

  group('ConfirmationManager duplicate verification prevention', () {
    test('confirmed or rejected reference is never re-queued for verification', () {
      final mgr = ConfirmationManager();
      final ui = PaymentUiState(
        id: 'evt-1',
        decision: PaymentDecision.likely,
        amount: 500,
        detectedAt: DateTime(2026, 12, 11, 10, 0),
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        direction: PaymentTransactionDirection.incomingCredit,
      );
      final first = _event(
        id: 'evt-1',
        source: 'notification',
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        referenceId: '412345678901',
      );
      final duplicateFromSms = _event(
        id: 'evt-2',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        referenceId: '412345678901',
      );

      mgr.add(first, ui);
      final confirmed = mgr.confirm('evt-1');
      expect(confirmed, isNotNull);

      mgr.add(duplicateFromSms, ui.copyWith(id: 'evt-2'));
      expect(mgr.confirm('evt-2'), isNull);
    });
    test('duplicate reference with a new event ID keeps the original confirmation key', () {
      final mgr = ConfirmationManager();
      final ui = PaymentUiState(
        id: 'evt-1',
        decision: PaymentDecision.likely,
        amount: 500,
        detectedAt: DateTime(2026, 12, 11, 10, 0),
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        direction: PaymentTransactionDirection.incomingCredit,
      );
      final first = _event(
        id: 'evt-1',
        source: 'notification',
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        referenceId: '412345678901',
        payerName: 'Ravi',
      );
      final duplicate = _event(
        id: 'evt-2',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 500 credited to your A/c XX1234. UTR 412345678901',
        referenceId: '412345678901',
        payerName: 'Ravi',
      );

      mgr.add(first, ui);
      mgr.add(duplicate, ui.copyWith(id: 'evt-2'));

      expect(mgr.confirm('evt-1')?.id, 'evt-1');
      expect(mgr.confirm('evt-2'), isNull);
    });

    test('same amount across channels without shared identity is not suppressed', () {
      final coordinator = SoundboxAnnouncementCoordinator<String>(
        speak: (_, __) {},
        holdWindow: () => Duration.zero,
      );
      coordinator.recordExternalAnnouncement(_event(
        id: 'first',
        source: 'notification',
        rawText: 'Received Rs 500',
      ));
      final unrelated = _event(
        id: 'second',
        source: 'sms',
        app: PaymentApp.bankSms,
        rawText: 'Rs 500 credited to your account',
      );
      expect(coordinator.notePrimary(unrelated, 'ui'), isFalse);
    });

  });
}

