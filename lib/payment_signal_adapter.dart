// =============================================================================
// payment_signal_adapter.dart
//
// Builds a [SignalIdentity] (see payment_identity_matcher.dart) from a
// [PaymentEvent]. This is the adapter layer the matcher asks callers to own:
// the matcher stays pure, and every layer that needs "is this the same
// transfer?" normalises an event the same way instead of re-implementing it.
//
// Pure Dart, no plugins, unit-testable with `dart test`.
// =============================================================================

import 'package:retail_mind/payment_event.dart';
import 'package:retail_mind/payment_identity_matcher.dart';

class PaymentSignalAdapter {
  PaymentSignalAdapter._();

  /// `sms`, `notification`, `notification+sms`, `accessibility`,
  /// `truecaller_notification`, or the raw prefix for anything else.
  static String origin(String source) {
    final value = source.toLowerCase().trim();
    if (value.startsWith('notification+sms')) return 'notification+sms';
    if (value.startsWith('notification')) return 'notification';
    if (value.startsWith('sms')) return 'sms';
    if (value.startsWith('accessibility')) return 'accessibility';
    if (value.startsWith('truecaller_notification')) {
      return 'truecaller_notification';
    }
    return value.split(':').first;
  }

  /// `<origin>|<app>`, e.g. `notification|phonePe`.
  static String channelKey(PaymentEvent event) =>
      '${origin(event.detectionSource)}|${event.app.name}';

  static String normalizeText(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Returns null for empty or generic labels ("bank", "customer", an app
  /// name) so they are never treated as payer evidence.
  static String? normalizePayer(String? value) {
    final normalized = (value ?? '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty || _genericPayers.contains(normalized)) return null;
    return normalized;
  }

  /// Digits only; null when empty.
  static String? normalizeAccount(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '').trim();
    return digits.isEmpty ? null : digits;
  }

  /// [direction] is `credit`, `debit` or `unknown`; callers own that rule
  /// because it differs slightly per layer. [at] is the processing time.
  static SignalIdentity identity(
    PaymentEvent event, {
    required String direction,
    required DateTime at,
    String? id,
  }) {
    return SignalIdentity(
      id: id ?? event.id,
      amount: event.amount,
      direction: direction,
      channel: channelKey(event),
      origin: origin(event.detectionSource),
      at: at,
      reference: event.normalizedReferenceId,
      payer: normalizePayer(event.payerName),
      account: normalizeAccount(event.accountSuffix),
      sourceIdentity: event.sourceEventFingerprint,
      notificationStream: event.sourceNotificationStream,
      notificationAt: event.sourceTimestamp,
      notificationPayer: event.notificationPayerIdentity,
      text: normalizeText(event.rawText),
    );
  }

  static const Set<String> _genericPayers = {
    'bank',
    'customer',
    'unknown',
    'unknown payer',
    'upi app',
    'payment app',
    'phonepe',
    'google pay',
    'gpay',
    'paytm',
    'bank sms',
  };
}
