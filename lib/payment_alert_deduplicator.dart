import 'package:retail_mind/payment_event.dart';
import 'package:retail_mind/payment_identity_matcher.dart';
import 'package:retail_mind/payment_signal_adapter.dart';

/// Coalesces repeat *alerts* without collapsing distinct payments merely
/// because the payer and amount happen to be the same.
///
/// Identity rules live in [PaymentIdentityMatcher]; this class only owns the
/// short-lived per-isolate memory and the alert policy on top of it. A single
/// payment can arrive as a payment-app notification, a bank SMS and a Messages
/// copy of that SMS, often with the UTR on only one of them, so a shared UTR is
/// not required for those signals to collapse into ONE alert.
class PaymentAlertDeduplicator {
  static const Duration _referenceTtl = Duration(hours: 6);
  static const Duration _fallbackTtl = Duration(minutes: 15);
  static const int _maxEntries = 500;

  /// Matcher reasons that justify silencing an alert. `same_payer` is
  /// deliberately absent: payer + amount alone is not proof that two alerts
  /// describe one transfer (two real payments from the same customer must
  /// both be heard). Weak modality pairs are also absent; they stay visible.
  static const Set<String> _suppressingEchoReasons = {
    'same_account',
    'utr_enrichment',
    'same_notification_update',
    'same_notification_enrichment',
  };

  final List<_AlertObservation> _seen = <_AlertObservation>[];

  bool shouldSuppress(PaymentEvent event, {DateTime? now}) {
    if (event.isDuplicate && !event.hasReferenceConflict) return true;
    if (event.isMerchantConfirmed ||
        event.hasReferenceConflict ||
        event.isFailed) {
      return false;
    }
    if (!event.amount.isFinite || event.amount <= 0) return false;

    final moment = now ?? DateTime.now();
    _seen.removeWhere((entry) => !entry.expiresAt.isAfter(moment));

    final direction = _directionKey(event);
    if (direction == 'unknown') {
      _remember(event, direction, moment);
      return false;
    }

    final current = PaymentSignalAdapter.identity(
      event,
      direction: direction,
      at: moment,
    );
    final channel = current.channel;

    _AlertObservation? candidate;
    var ambiguous = false;
    for (final previous in _seen.reversed) {
      final decision = PaymentIdentityMatcher.compare(
        current,
        previous.toIdentity(),
        sameChannelReplayWindow: Duration.zero,
      );
      switch (decision.verdict) {
        case IdentityVerdict.sameTransfer:
          previous.absorb(current, moment, _referenceTtl);
          return true;
        case IdentityVerdict.distinct:
          continue;
        case IdentityVerdict.candidateEcho:
          if (!_suppressingEchoReasons.contains(decision.reason)) continue;
          // One payment absorbs at most one echo per channel.
          if (previous.claimedChannels.contains(channel)) continue;
          if (candidate != null && !identical(candidate, previous)) {
            ambiguous = true;
          } else {
            candidate = previous;
          }
      }
    }

    // Two plausible originals means we cannot tell which payment this is an
    // echo of; keep it visible rather than silently swallow a real payment.
    if (candidate != null && !ambiguous) {
      candidate.claimedChannels.add(channel);
      candidate.absorb(current, moment, _referenceTtl);
      return true;
    }

    _remember(event, direction, moment);
    return false;
  }

  void _remember(PaymentEvent event, String direction, DateTime moment) {
    final identity = PaymentSignalAdapter.identity(
      event,
      direction: direction,
      at: moment,
    );
    _seen.add(
      _AlertObservation(
        identity: identity,
        expiresAt: moment.add(
          identity.reference != null ? _referenceTtl : _fallbackTtl,
        ),
      ),
    );
    while (_seen.length > _maxEntries) {
      _seen.removeAt(0);
    }
  }

  void clear() => _seen.clear();

  /// Keep a sounding system alert only when speech is disabled or an alert
  /// needs independent escalation. Routine speech-enabled detections use a
  /// silent OS notification so one event does not create two audible outputs.
  static bool shouldUseAudibleNotificationFallback(
    PaymentEvent event, {
    required bool voiceEnabled,
  }) {
    if (!voiceEnabled) return true;
    if (event.isDuplicate || event.hasReferenceConflict) return true;
    return event.detectionSource.contains(':pending_review_reminder');
  }

  static String _directionKey(PaymentEvent event) {
    switch (event.direction) {
      case PaymentTransactionDirection.incomingCredit:
        return 'credit';
      case PaymentTransactionDirection.outgoingDebit:
        return 'debit';
      case PaymentTransactionDirection.unknown:
        final text = event.rawText.toLowerCase();
        final debit = RegExp(r'\b(?:debited|debit|withdrawn|deducted|spent)\b')
            .hasMatch(text);
        final credit = RegExp(r'\b(?:credited|credit|received|deposited)\b')
            .hasMatch(text);
        if (credit != debit) return credit ? 'credit' : 'debit';
        return 'unknown';
    }
  }
}

class _AlertObservation {
  _AlertObservation({required SignalIdentity identity, required this.expiresAt})
    : _id = identity.id,
      _amount = identity.amount,
      _direction = identity.direction,
      _channel = identity.channel,
      _origin = identity.origin,
      _at = identity.at,
      _reference = identity.reference,
      _payer = identity.payer,
      _account = identity.account,
      _sourceIdentity = identity.sourceIdentity,
      _notificationStream = identity.notificationStream,
      _notificationAt = identity.notificationAt,
      _notificationPayer = identity.notificationPayer,
      _text = identity.text;

  final String _id;
  final double _amount;
  final String _direction;
  final String _channel;
  final String _origin;
  final DateTime _at;
  String? _reference;
  String? _payer;
  String? _account;
  String? _sourceIdentity;
  String? _notificationStream;
  DateTime? _notificationAt;
  String? _notificationPayer;
  final String _text;

  DateTime expiresAt;

  /// Channels whose echo this observation has already absorbed.
  final Set<String> claimedChannels = <String>{};

  SignalIdentity toIdentity() => SignalIdentity(
    id: _id,
    amount: _amount,
    direction: _direction,
    channel: _channel,
    origin: _origin,
    at: _at,
    reference: _reference,
    payer: _payer,
    account: _account,
    sourceIdentity: _sourceIdentity,
    notificationStream: _notificationStream,
    notificationAt: _notificationAt,
    notificationPayer: _notificationPayer,
    text: _text,
  );

  /// Merge evidence carried by an echo (e.g. the UTR that only the bank SMS
  /// had) so later signals are compared against the richest known identity.
  void absorb(SignalIdentity echo, DateTime moment, Duration referenceTtl) {
    if (_reference == null && echo.reference != null) {
      _reference = echo.reference;
      expiresAt = moment.add(referenceTtl);
    }
    _account ??= echo.account;
    _payer ??= echo.payer;
    _sourceIdentity ??= echo.sourceIdentity;
  }
}
