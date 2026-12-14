/// Non-web implementation for Cashfree's browser subscription checkout.
Future<void> launchCashfreeWebSubscriptionCheckout({
  required String subscriptionSessionId,
  required String environment,
}) async {
  throw UnsupportedError('Cashfree web checkout is only available in a browser.');
}
