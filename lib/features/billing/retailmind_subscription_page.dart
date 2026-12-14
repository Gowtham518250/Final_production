import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfsubscriptioncheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsubssession.dart';
import 'package:flutter_cashfree_pg_sdk/api/cftheme/cftheme.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../live_translated_text.dart';
import 'retailmind_billing_service.dart';

/// Owner-facing subscription management. All prices, tiers and entitlement
/// limits are loaded from the backend so plans can be added without an app release.
class RetailMindSubscriptionPage extends StatefulWidget {
  const RetailMindSubscriptionPage({super.key});

  @override
  State<RetailMindSubscriptionPage> createState() =>
      _RetailMindSubscriptionPageState();
}

class _RetailMindSubscriptionPageState
    extends State<RetailMindSubscriptionPage> {
  late Future<List<RetailMindSubscriptionPlan>> _plansFuture;
  late Future<Map<String, dynamic>> _subscriptionFuture;
  late Future<AiUsageSnapshot> _usageFuture;
  String? _busyPlan;
  String _billingInterval = 'MONTHLY';
  final CFPaymentGatewayService _cashfree = CFPaymentGatewayService();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  bool _isVerifyingSubscription = false;

  void _reload({
    String? subscriptionId,
    bool retryPendingAuthorization = false,
  }) {
    _plansFuture = RetailMindBillingService.fetchPlans();
    _subscriptionFuture = _loadReconciledSubscription(
      subscriptionId: subscriptionId,
      retryPendingAuthorization: retryPendingAuthorization,
    );
    _usageFuture = RetailMindBillingService.fetchUsage();
  }

  Future<Map<String, dynamic>> _loadReconciledSubscription({
    String? subscriptionId,
    bool retryPendingAuthorization = false,
  }) async {
    // The Cashfree SDK can return before its subscription-status API has
    // propagated the authorization. Reconcile again with bounded backoff so
    // successful mandates do not remain visually pending until a manual retry.
    const retryDelays = [
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 6),
    ];
    final attempts = retryPendingAuthorization ? retryDelays.length + 1 : 1;
    Map<String, dynamic>? latestSnapshot;
    Object? lastSnapshotError;

    for (var attempt = 0; attempt < attempts; attempt++) {
      Map<String, dynamic> reconciliation = const {};
      var reconciliationSucceeded = false;
      try {
        reconciliation =
            await RetailMindBillingService.reconcilePendingSubscription(
              subscriptionId: subscriptionId,
            );
        reconciliationSucceeded = true;
      } catch (error) {
        // A provider/API error is not evidence of authorization. Keep the
        // last server snapshot visible and let the owner retry later.
        if (kDebugMode) {
          debugPrint('Cashfree subscription reconciliation deferred: $error');
        }
      }

      try {
        latestSnapshot =
            await RetailMindBillingService.fetchCurrentSubscription();
        lastSnapshotError = null;
      } catch (error) {
        lastSnapshotError = error;
      }

      final stillPending =
          RetailMindBillingService.shouldRetrySubscriptionReconciliation(
            reconciliation,
          ) ||
          RetailMindBillingService.shouldRetrySubscriptionReconciliation(
            latestSnapshot ?? const <String, dynamic>{},
          );
      if (!retryPendingAuthorization ||
          !reconciliationSucceeded ||
          !stillPending ||
          attempt == attempts - 1) {
        if (latestSnapshot != null) return latestSnapshot!;
        if (lastSnapshotError != null) throw lastSnapshotError!;
        return const {};
      }

      await Future<void>.delayed(retryDelays[attempt]);
    }

    if (latestSnapshot != null) return latestSnapshot!;
    if (lastSnapshotError != null) throw lastSnapshotError!;
    return const {};
  }

  Future<void> _refresh({
    String? subscriptionId,
    bool retryPendingAuthorization = false,
  }) async {
    if (!mounted) return;
    await RetailMindBillingService.invalidateFeatureAccessCache();
    if (!mounted) return;
    setState(() {
      _isVerifyingSubscription = retryPendingAuthorization;
      _reload(
        subscriptionId: subscriptionId,
        retryPendingAuthorization: retryPendingAuthorization,
      );
    });
    try {
      await Future.wait([_plansFuture, _subscriptionFuture, _usageFuture]);
    } catch (_) {
      // Each FutureBuilder renders its own error state; keep pull-to-refresh usable.
    } finally {
      if (mounted && retryPendingAuthorization) {
        setState(() => _isVerifyingSubscription = false);
      }
    }
  }

  Future<void> _showCheckoutError(Object error) async {
    if (!mounted) return;

    var title = 'Unable to start checkout';
    var message = error.toString().replaceFirst('Exception: ', '');

    if (error is RetailMindBillingException) {
      switch (error.code) {
        case 'ACTIVE_SUBSCRIPTION_EXISTS':
          title = 'A paid plan is already active';
          message = error.message;
          break;
        case 'SUBSCRIPTION_CHECKOUT_BLOCKED':
        case 'PENDING_CASHFREE_CHECKOUT':
          title = 'Previous checkout needs attention';
          message = error.message;
          break;
        case 'CHECKOUT_CREATION_IN_PROGRESS':
          title = 'Checkout is being prepared';
          message = error.message;
          break;
        case 'CASHFREE_SESSION_MISSING':
        case 'CASHFREE_CHECKOUT_OUTCOME_UNKNOWN':
          title = 'Payment status needs verification';
          message = error.message;
          break;
        default:
          message = error.message;
      }
    }

    final refresh = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message.isEmpty ? 'Please try again.' : message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Refresh status'),
          ),
        ],
      ),
    );
    if (refresh == true && mounted) {
      await _refresh(retryPendingAuthorization: true);
    }
  }

  void _onSubscriptionVerify(String subscriptionId) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Mandate authorization completed. Retail Mind is verifying the Cashfree status.',
        ),
      ),
    );
    _refresh(
      subscriptionId: subscriptionId,
      retryPendingAuthorization: true,
    );
  }

  void _onSubscriptionFailure(CFErrorResponse errorResponse, String data) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          errorResponse.getMessage() ??
              'Subscription failed. Please try again.',
        ),
      ),
    );
    // A failed/closed SDK callback can race with a successful provider update.
    // Reconcile with bounded retries; the provider remains authoritative.
    _refresh(retryPendingAuthorization: true);
  }

  Future<bool> _confirmSubscriptionTerms(
    RetailMindSubscriptionPlan plan,
  ) async {
    final formattedPrice = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    ).format(plan.amountFor(_billingInterval));
    final period = _billingInterval == 'YEARLY' ? 'year' : 'month';
    var accepted = false;

    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Confirm subscription terms'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${plan.name}: $formattedPrice per $period',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'This is a recurring subscription. After you approve '
                      'Cashfree checkout, renewals may be collected at '
                      '$formattedPrice per $period until you cancel.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your 7-day trial will not charge you automatically '
                      'when it ends. Payment starts only after you explicitly '
                      'continue to checkout and authorize the payment with '
                      'Cashfree.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'You can cancel future renewals. If you cancel, your '
                      'paid access remains available until the current paid '
                      'period ends.',
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: accepted,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (value) =>
                          setDialogState(() => accepted = value == true),
                      title: const Text(
                        'I have read and agree to the recurring price, '
                        'renewal and cancellation terms.',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: accepted
                      ? () => Navigator.of(dialogContext).pop(true)
                      : null,
                  child: const Text('Continue to secure checkout'),
                ),
              ],
            ),
          ),
        ) ??
        false;
  }

  Future<void> _selectPlan(RetailMindSubscriptionPlan plan) async {
    if (plan.code == 'FREE') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Free Starter is available automatically for every shop.',
          ),
        ),
      );
      return;
    }
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cashfree subscription checkout is currently available in the Android/iOS app.',
          ),
        ),
      );
      return;
    }

    // Fail closed: verify the server-side account state before opening recurring
    // checkout. The backend repeats this check and remains authoritative.
    try {
      final current = await _subscriptionFuture;
      final accountState = (current['account_state'] ??
              current['status'] ??
              current['subscription_status'] ??
              '')
          .toString()
          .toUpperCase();
      if (accountState == 'FREE_TRIAL') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Your 7-day free trial is active. Subscription checkout '
                'becomes available after the trial ends.',
              ),
            ),
          );
        }
        return;
      }
      if (accountState == 'PAYMENT_PENDING' ||
          accountState == 'GRACE_PERIOD') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Your payment authorization is being verified. Refresh '
                'subscription status before trying again.',
              ),
            ),
          );
        }
        return;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to verify subscription status. Refresh and try again.',
            ),
          ),
        );
      }
      return;
    }

    final accepted = await _confirmSubscriptionTerms(plan);
    if (!accepted || !mounted) return;

    setState(() => _busyPlan = plan.code);
    try {
      final result = await RetailMindBillingService.createSubscription(
        plan.code,
        billingInterval: _billingInterval,
        termsAccepted: true,
      );
      if (!mounted) return;

      final planChanged =
          result['plan_changed'] == true || result['planChanged'] == true;
      final requiresCheckout =
          result['requires_checkout'] != false &&
          result['requiresCheckout'] != false;
      final successValue =
          result['success'] == true ||
          (result['status'] ?? '').toString().toUpperCase() == 'ACTIVE';
      final planStatus =
          (result['status'] ?? result['subscription_status'] ?? '')
              .toString()
              .toUpperCase();

      if ((successValue && planChanged && !requiresCheckout) ||
          (planStatus == 'ACTIVE' && !requiresCheckout && !planChanged)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Plan updated successfully. Your subscription status is being refreshed.',
            ),
          ),
        );
        await _refresh();
        return;
      }

      final subscriptionId = (result['subscription_id'] ?? '').toString();
      final sessionId = (result['subscription_session_id'] ?? '').toString();
      if (subscriptionId.isEmpty || sessionId.isEmpty) {
        final message =
            (result['message'] ??
                    result['detail'] ??
                    'Cashfree did not return a valid subscription checkout session.')
                .toString();
        throw Exception(message);
      }
      final rawEnvironment = (result['environment'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      if (rawEnvironment != 'production' && rawEnvironment != 'sandbox') {
        throw Exception(
          'Cashfree checkout was not started because billing did not specify production or sandbox.',
        );
      }
      final environment = rawEnvironment == 'production'
          ? CFEnvironment.PRODUCTION
          : CFEnvironment.SANDBOX;
      final session = CFSubscriptionSessionBuilder()
          .setEnvironment(environment)
          .setSubscriptionId(subscriptionId)
          .setSubscriptionSessionId(sessionId)
          .build();
      final theme = CFThemeBuilder()
          .setNavigationBarBackgroundColorColor('#FFFFFF')
          .setNavigationBarTextColor('#172554')
          .build();
      final payment = CFSubscriptionPaymentBuilder()
          .setSession(session)
          .setTheme(theme)
          .build();
      _cashfree.setCallback(_onSubscriptionVerify, _onSubscriptionFailure);
      _cashfree.doPayment(payment);
    } catch (error) {
      if (mounted) await _showCheckoutError(error);
    } finally {
      if (mounted) setState(() => _busyPlan = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        title: const LiveTranslatedText('Retail Mind Plans'),
        actions: [
          IconButton(
            onPressed: () => _refresh(retryPendingAuthorization: true),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh billing',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _usageCard(),
            const SizedBox(height: 14),
            _currentSubscriptionCard(),
            const SizedBox(height: 22),
            LiveTranslatedText(
              'Choose a plan',
              style: GoogleFonts.inter(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF172554),
              ),
            ),
            const SizedBox(height: 5),
            LiveTranslatedText(
              'Plans and included features are managed by Retail Mind.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: ToggleButtons(
                isSelected: [
                  _billingInterval == 'MONTHLY',
                  _billingInterval == 'YEARLY',
                ],
                onPressed: (index) => setState(
                  () => _billingInterval = index == 0 ? 'MONTHLY' : 'YEARLY',
                ),
                borderRadius: BorderRadius.circular(12),
                constraints: const BoxConstraints(minHeight: 40, minWidth: 112),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: LiveTranslatedText('Monthly'),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: LiveTranslatedText('Yearly'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<Map<String, dynamic>>(
              future: _subscriptionFuture,
              builder: (context, statusSnapshot) {
                if (statusSnapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (statusSnapshot.hasError) {
                  return _errorCard(
                    'Unable to verify subscription status. Refresh before checkout.',
                  );
                }
                final statusData =
                    statusSnapshot.data ?? const <String, dynamic>{};
                final accountState = (statusData['account_state'] ??
                        statusData['status'] ??
                        statusData['subscription_status'] ??
                        '')
                    .toString()
                    .toUpperCase();
                final trialActive = accountState == 'FREE_TRIAL';
                final paymentPending = {
                  'PAYMENT_PENDING',
                  'GRACE_PERIOD',
                }.contains(accountState);

                return FutureBuilder<List<RetailMindSubscriptionPlan>>(
                  future: _plansFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snapshot.hasError) {
                      return _errorCard(
                        'Unable to load plans. Check your connection and refresh.',
                      );
                    }
                    final plans = snapshot.data ??
                        const <RetailMindSubscriptionPlan>[];
                    if (plans.isEmpty) {
                      return _errorCard(
                        'No plans are currently available. Please try again later.',
                      );
                    }
                    return Column(
                      children: plans
                          .map(
                            (plan) => _planCard(
                              plan,
                              trialActive: trialActive,
                              paymentPending: paymentPending,
                            ),
                          )
                          .toList(),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 14),
            const LiveTranslatedText(
              'All subscriptions are attached to the signed-in shop. Daily AI credits are shared by text and voice questions and reset according to the billing service clock.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _usageCard() => FutureBuilder<AiUsageSnapshot>(
    future: _usageFuture,
    builder: (context, snapshot) {
      final usage = snapshot.data;
      final limit = usage?.limit ?? 0;
      final used = usage?.used ?? 0;
      final remaining = usage?.remaining ?? limit;
      final progress = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF273B92), Color(0xFF6246C7)],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(
                  child: LiveTranslatedText(
                    'Daily AI allowance',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  '$remaining ',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const LiveTranslatedText(
                  'left',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF9BE7C4),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              '$used of $limit successful queries used today',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (snapshot.hasError)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Usage could not be refreshed.',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            if (usage?.resetsAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  'Resets ${DateFormat('dd MMM, hh:mm a').format(usage!.resetsAt!.toLocal())}',
                  style: GoogleFonts.inter(color: Colors.white70, fontSize: 11),
                ),
              ),
          ],
        ),
      );
    },
  );

  Future<void> _cancelCurrentSubscription(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel subscription?'),
        content: const Text(
          'Cashfree will be asked to stop future renewals. Your paid access should remain until the current paid period ends.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep plan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await RetailMindBillingService.cancelSubscription(id);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cancellation request sent to Cashfree.'),
          ),
        );
      await _refresh();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  Widget _currentSubscriptionCard() => FutureBuilder<Map<String, dynamic>>(
    future: _subscriptionFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3E8F2)),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Text(
                _isVerifyingSubscription
                    ? 'Verifying mandate with Cashfree...'
                    : 'Loading subscription status...',
              ),
            ],
          ),
        );
      }

      if (snapshot.hasError) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3E8F2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Current subscription status is unavailable.',
                style: TextStyle(color: Colors.redAccent),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry status'),
                ),
              ),
            ],
          ),
        );
      }

      final data = snapshot.data ?? const <String, dynamic>{};
      final statusCode =
          (data['account_state'] ??
                  data['status'] ??
                  data['subscription_status'] ??
                  'EXPIRED')
              .toString()
              .toUpperCase();
      final status = statusCode.replaceAll('_', ' ');
      final plan = (data['plan_name'] ?? data['name'] ?? 'Free Starter')
          .toString();
      final renewal =
          data['next_charge_at'] ??
          data['current_period_end'] ??
          data['renewal_at'];
      final rawId = data['id'];
      final subscriptionId = rawId is num
          ? rawId.toInt()
          : int.tryParse(rawId?.toString() ?? '');
      final cancelAtPeriodEnd = data['cancel_at_period_end'] == true;

      String statusMessage;
      switch (statusCode) {
        case 'FREE_TRIAL':
          final day = int.tryParse(data['trial_day']?.toString() ?? '') ?? 1;
          final remaining = int.tryParse(
                data['trial_days_remaining']?.toString() ?? '',
              ) ??
              7;
          statusMessage =
              'You have full access to Retail Mind for 7 days at ₹0. '
              'You are on Day $day of 7, with $remaining '
              '${remaining == 1 ? 'day' : 'days'} remaining. '
              'No payment is collected automatically when the trial ends.';
          break;
        case 'EXPIRED':
          statusMessage =
              'Your free trial has ended. Your invoices, sales, Khata and '
              'business history are preserved and remain available to view '
              'or export. Editing and AI features are paused until you '
              'choose a subscription.';
          break;
        case 'PAYMENT_PENDING':
          statusMessage =
              'Payment authorization is being verified. Paid functionality '
              'will activate only after Cashfree confirms a successful '
              'subscription charge. Your records remain read-only.';
          break;
        case 'GRACE_PERIOD':
          statusMessage =
              'The latest renewal payment needs attention. Your existing '
              'paid-through access remains governed by the current billing '
              'period. Resolve the payment with Cashfree before changing plans.';
          break;
        case 'PENDING_AUTH':
          statusMessage =
              'Cashfree has not confirmed this mandate yet. Approve it in the payment app, then tap Refresh. Retail Mind will verify the authorization before activating your plan.';
          break;
        case 'CREATING':
          statusMessage =
              'A checkout is still being created. Please wait briefly before trying again.';
          break;
        case 'ACTIVE':
          statusMessage = cancelAtPeriodEnd
              ? 'Renewal cancellation has been requested. Your current paid access remains until the paid period ends.'
              : 'Your paid plan is active. A second recurring mandate is blocked to prevent duplicate charges.';
          break;
        case 'GRACE_PERIOD':
          statusMessage =
              'Your subscription is in its payment grace period. Resolve the existing subscription before starting another plan.';
          break;
        case 'CREATE_FAILED':
          statusMessage =
              'The previous checkout could not be created. You can try starting a new checkout.';
          break;
        case 'CANCELLED':
          statusMessage =
              'This subscription is cancelled. Check the paid-through date before starting another plan.';
          break;
        default:
          statusMessage = 'Your shop currently uses the Free Starter plan.';
      }

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE3E8F2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFF4454C7),
                ),
                const SizedBox(width: 9),
                Text(
                  'Current subscription',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF172554),
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    status,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF596579),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              plan,
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              statusMessage,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            if (statusCode == 'FREE_TRIAL' &&
                data['trial_reminder_due'] == true)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF2D28B)),
                ),
                child: const Text(
                  'Your trial ends today. Choose a plan to keep editing and '
                  'using AI. Nothing will be charged unless you explicitly '
                  'approve a subscription checkout.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8A5A00),
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (statusCode == 'EXPIRED' || statusCode == 'PAYMENT_PENDING')
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: const Text(
                  'Your business data is not deleted. You can continue to '
                  'view historical records and use available export options.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ),
            if (renewal != null) ...[
              const SizedBox(height: 6),
              Text(
                'Paid-through / renewal date: $renewal',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
            ],
            if ((statusCode == 'ACTIVE' || statusCode == 'GRACE_PERIOD') &&
                subscriptionId != null &&
                !cancelAtPeriodEnd)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _cancelCurrentSubscription(subscriptionId),
                  child: const Text('Cancel renewal'),
                ),
              ),
            if (cancelAtPeriodEnd)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Renewal cancellation requested',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _planCard(
    RetailMindSubscriptionPlan plan, {
    required bool trialActive,
    required bool paymentPending,
  }) {
    final intervalLabel = _billingInterval == 'YEARLY' ? '/ year' : '/ month';
    final price = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    ).format(plan.amountFor(_billingInterval));
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: plan.recommended
              ? const Color(0xFF7161D8)
              : const Color(0xFFE2E8F0),
          width: plan.recommended ? 1.7 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: GoogleFonts.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF172554),
                  ),
                ),
              ),
              if (plan.recommended)
                const Chip(
                  label: LiveTranslatedText(
                    'Popular',
                    style: TextStyle(fontSize: 10),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                price,
                style: GoogleFonts.inter(
                  fontSize: 29,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1E2D68),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: LiveTranslatedText(
                  intervalLabel,
                  style: const TextStyle(color: Color(0xFF64748B)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          _featureLine(
            Icons.auto_awesome,
            '${plan.dailyAiQueryLimit} ',
            suffix: 'AI queries per day',
          ),
          for (final feature in plan.features)
            _featureLine(Icons.check_circle_outline, feature),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busyPlan == null &&
                      !trialActive &&
                      !paymentPending &&
                      plan.code != 'FREE'
                  ? () => _selectPlan(plan)
                  : null,
              child: _busyPlan == plan.code
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : LiveTranslatedText(
                      plan.code == 'FREE'
                          ? 'Included'
                          : trialActive
                              ? 'Available after trial'
                              : paymentPending
                                  ? 'Verification pending'
                                  : 'Continue to checkout',
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureLine(IconData icon, String text, {String? suffix}) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF23845D)),
        const SizedBox(width: 8),
        Expanded(
          child: suffix == null
              ? LiveTranslatedText(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF53627C),
                  ),
                )
              : Row(
                  children: [
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF53627C),
                      ),
                    ),
                    LiveTranslatedText(
                      suffix,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF53627C),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    ),
  );

  Widget _errorCard(String message) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(message, style: const TextStyle(color: Color(0xFF64748B))),
  );
}
