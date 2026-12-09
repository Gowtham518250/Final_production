import 'package:flutter_test/flutter_test.dart';
import 'package:retail_mind/payment_alert_deduplicator.dart';
import 'package:retail_mind/payment_event.dart';

/// One payment commonly reaches the app as a payment-app notification, a bank
/// SMS and the Messages-app copy of that SMS, with the UTR on only some of
/// them. These tests pin when those signals collapse into ONE alert and when
/// they must stay visible.
void main() {
  group('PaymentAlertDeduplicator multi-source', () {
    final t0 = DateTime(2026, 12, 9, 12, 0);

    PaymentEvent signal({
      required String source,
      required PaymentApp app,
      String? reference,
      String? payer,
      String? account,
      double amount = 500,
      String? sourceEventKey,
    }) {
      return PaymentEvent(
        amount: amount,
        timestamp: t0,
        app: app,
        detectionSource: source,
        referenceId: reference,
        payerName: payer,
        accountSuffix: account,
        sourceEventKey: sourceEventKey,
        direction: PaymentTransactionDirection.incomingCredit,
        rawText: 'Rs $amount received',
      );
    }

    DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

    test('notification with UTR, then SMS without UTR, is one alert', () {
      final d = PaymentAlertDeduplicator();
      final notification = signal(
        source: 'notification',
        app: PaymentApp.phonePe,
        reference: '412345678901',
        payer: 'Ravi',
      );
      final sms = signal(source: 'sms', app: PaymentApp.bankSms, payer: 'Ravi');
      expect(d.shouldSuppress(notification, now: t0), isFalse);
      expect(d.shouldSuppress(sms, now: at(4)), isTrue);
    });

    test(
      'notification without UTR, then SMS carrying the UTR, is one alert',
      () {
        final d = PaymentAlertDeduplicator();
        final notification = signal(
          source: 'notification',
          app: PaymentApp.phonePe,
          payer: 'Ravi',
        );
        final sms = signal(
          source: 'sms',
          app: PaymentApp.bankSms,
          reference: '412345678901',
          payer: 'Ravi',
        );
        expect(d.shouldSuppress(notification, now: t0), isFalse);
        expect(d.shouldSuppress(sms, now: at(4)), isTrue);
      },
    );

    test('a shared masked account joins a bank-app alert and its SMS', () {
      final d = PaymentAlertDeduplicator();
      final bankApp = signal(
        source: 'notification',
        app: PaymentApp.bankApp,
        account: '4222',
      );
      final sms = signal(
        source: 'sms',
        app: PaymentApp.bankSms,
        account: '4222',
      );
      expect(d.shouldSuppress(bankApp, now: t0), isFalse);
      expect(d.shouldSuppress(sms, now: at(90)), isTrue);
    });

    test('three sources collapse once the UTR is learned from the SMS', () {
      final d = PaymentAlertDeduplicator();
      final notification = signal(
        source: 'notification',
        app: PaymentApp.phonePe,
        payer: 'Ravi',
      );
      final sms = signal(
        source: 'sms',
        app: PaymentApp.bankSms,
        reference: '412345678901',
        payer: 'Ravi',
      );
      final messagesCopy = signal(
        source: 'notification+sms',
        app: PaymentApp.bankSms,
        reference: '412345678901',
      );
      expect(d.shouldSuppress(notification, now: t0), isFalse);
      expect(d.shouldSuppress(sms, now: at(3)), isTrue);
      expect(d.shouldSuppress(messagesCopy, now: at(10)), isTrue);
    });

    test('one payment absorbs at most one echo per channel', () {
      final d = PaymentAlertDeduplicator();
      final notification = signal(
        source: 'notification',
        app: PaymentApp.phonePe,
        reference: '412345678901',
        payer: 'Ravi',
      );
      PaymentEvent sms() =>
          signal(source: 'sms', app: PaymentApp.bankSms, payer: 'Ravi');
      expect(d.shouldSuppress(notification, now: t0), isFalse);
      expect(d.shouldSuppress(sms(), now: at(4)), isTrue);
      // A second SMS on the same channel is a different payment.
      expect(d.shouldSuppress(sms(), now: at(8)), isFalse);
    });

    test('payer and amount alone stay visible (two real payments)', () {
      final d = PaymentAlertDeduplicator();
      final first = signal(
        source: 'notification',
        app: PaymentApp.phonePe,
        payer: 'Ravi',
      );
      final second = signal(
        source: 'notification',
        app: PaymentApp.googlePay,
        payer: 'Ravi',
      );
      expect(d.shouldSuppress(first, now: t0), isFalse);
      expect(d.shouldSuppress(second, now: at(3)), isFalse);
    });

    test(
      'notification and UTR-bearing SMS with no shared evidence stay visible',
      () {
        final d = PaymentAlertDeduplicator();
        final notification = signal(
          source: 'notification',
          app: PaymentApp.phonePe,
          payer: 'Ravi',
        );
        final sms = signal(
          source: 'sms',
          app: PaymentApp.bankSms,
          reference: '412345678901',
          account: '4222',
        );
        expect(d.shouldSuppress(notification, now: t0), isFalse);
        // Weak pair only: the detection layer flags it as a possible repeat.
        expect(d.shouldSuppress(sms, now: at(4)), isFalse);
      },
    );

    test('different UTRs across sources are never merged', () {
      final d = PaymentAlertDeduplicator();
      final first = signal(
        source: 'notification',
        app: PaymentApp.phonePe,
        reference: '412345678901',
        payer: 'Ravi',
      );
      final second = signal(
        source: 'sms',
        app: PaymentApp.bankSms,
        reference: '412345678999',
        payer: 'Ravi',
      );
      expect(d.shouldSuppress(first, now: t0), isFalse);
      expect(d.shouldSuppress(second, now: at(4)), isFalse);
    });

    test(
      'an SMS that arrives long after the notification is not weak-merged',
      () {
        final d = PaymentAlertDeduplicator();
        final notification = signal(
          source: 'notification',
          app: PaymentApp.phonePe,
          reference: '412345678901',
          payer: 'Ravi',
        );
        final sms = signal(
          source: 'sms',
          app: PaymentApp.bankSms,
          payer: 'Ravi',
        );
        expect(d.shouldSuppress(notification, now: t0), isFalse);
        expect(d.shouldSuppress(sms, now: at(300)), isFalse);
      },
    );
  });
}
