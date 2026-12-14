import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

@JS('Cashfree')
external JSFunction? get _cashfreeConstructor;

@JS()
@anonymous
extension type _CashfreeConfig._(JSObject _) implements JSObject {
  external factory _CashfreeConfig({required String mode});
}

@JS()
extension type _CashfreeSdk(JSObject _) implements JSObject {
  external _CashfreeSubscriptions get subscriptions;
}

@JS()
extension type _CashfreeSubscriptions(JSObject _) implements JSObject {
  external JSPromise<JSAny?> checkout(_CashfreeCheckoutOptions options);
}

@JS()
@anonymous
extension type _CashfreeCheckoutOptions._(JSObject _) implements JSObject {
  external factory _CashfreeCheckoutOptions({
    required String subsSessionId,
    required String redirectTarget,
  });
}

Future<void>? _sdkLoading;

Future<void> _ensureCashfreeSdk() {
  if (_cashfreeConstructor != null) return Future<void>.value();
  return _sdkLoading ??= _loadCashfreeSdk();
}

Future<void> _loadCashfreeSdk() async {
  final completer = Completer<void>();
  final script = web.HTMLScriptElement()
    ..src = 'https://sdk.cashfree.com/js/v3/cashfree.js'
    ..async = true
    ..setAttribute('data-retail-mind-cashfree-sdk', 'true');

  script.addEventListener(
    'load',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS,
  );
  script.addEventListener(
    'error',
    ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('Unable to load Cashfree checkout. Check your connection and retry.'),
        );
      }
    }).toJS,
  );

  final head = web.document.head;
  if (head == null) {
    throw StateError('The browser document head is unavailable.');
  }
  head.append(script);

  await completer.future.timeout(
    const Duration(seconds: 20),
    onTimeout: () => throw TimeoutException('Cashfree checkout script timed out.'),
  );
  if (_cashfreeConstructor == null) {
    throw StateError('Cashfree checkout did not initialise.');
  }
}

/// Opens the hosted Cashfree subscription flow using a backend-created session.
/// No API ID, API secret or webhook secret is exposed to the browser.
Future<void> launchCashfreeWebSubscriptionCheckout({
  required String subscriptionSessionId,
  required String environment,
}) async {
  final sessionId = subscriptionSessionId.trim();
  final mode = environment.trim().toLowerCase();
  if (sessionId.isEmpty) {
    throw ArgumentError.value(subscriptionSessionId, 'subscriptionSessionId');
  }
  if (mode != 'sandbox' && mode != 'production') {
    throw ArgumentError.value(environment, 'environment');
  }

  await _ensureCashfreeSdk();
  final constructor = _cashfreeConstructor;
  if (constructor == null) {
    throw StateError('Cashfree checkout is not available in this browser.');
  }

  final instance = constructor.callAsFunction(
    null,
    _CashfreeConfig(mode: mode),
  );
  if (instance == null) {
    throw StateError('Cashfree checkout failed to initialise.');
  }

  final cashfree = _CashfreeSdk(instance as JSObject);
  await cashfree.subscriptions
      .checkout(
        _CashfreeCheckoutOptions(
          subsSessionId: sessionId,
          redirectTarget: '_self',
        ),
      )
      .toDart;
}
