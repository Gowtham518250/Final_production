# Google Play Permission Declarations

This is a release declaration draft, not a Play-policy approval.

| Permission/service | Purpose | User benefit | Disclosure timing | Play review |
|---|---|---|---|---|
| Notification listener | Detect UPI payment confirmations | Automatic payment matching | Before enabling notification access | Sensitive access declaration and prominent disclosure |
| SMS READ/RECEIVE | Direct-distribution SMS payment detection | Automatic bank/UPI alert detection | Before runtime request in Direct flavor | Excluded from Play flavor |
| Accessibility service | Optional payment-screen text detection | Supplemental payment confirmation | Before enabling accessibility | Excluded from Play flavor pending separate approval |
| RECORD_AUDIO | Voice billing | Voice item entry | At voice-billing action | Runtime permission and feature disclosure |
| CAMERA | Barcode scan/product image | Faster billing/catalog entry | At scan/photo action | Runtime permission |
| Location | Nearby shops/customer location | Find shops nearby | At nearby-shops/location action | Runtime permission; Play declaration if precise location |
| Battery optimization | Resilient background payment detection | Payment alerts may continue when app is backgrounded | Before exemption request | Play-policy declaration required |
| FOREGROUND_SERVICE_SPECIAL_USE | Continuous user-enabled payment monitoring | Timely payment alerts | Before enabling detection | Subtype and declaration required |
| WRITE_EXTERNAL_STORAGE | Legacy SDK <=28 export compatibility | Backward-compatible exports | Only where legacy export requires it | Prefer scoped storage/share sheet |

Official Play policy must be checked before submission.
