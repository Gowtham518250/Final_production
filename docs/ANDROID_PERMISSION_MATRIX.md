# Android Permission Matrix

The matrix documents the current state. Native permission overlays are being split so the Play and Direct flavors differ.

| Permission/component | Play flavor | Direct flavor | Reason | Runtime disclosure |
|---|---|---|---|---|
| INTERNET | Yes | Yes | API/Firebase/backend | No runtime permission |
| Notification listener | Yes | Yes | UPI payment alerts | Prominent disclosure before enabling |
| READ_SMS | No | Yes | Direct-distribution SMS payment detection | Plain-language SMS disclosure before runtime request |
| RECEIVE_SMS | No | Yes | Direct-distribution incoming SMS detection | Plain-language SMS disclosure before runtime request |
| Accessibility service | No | Optional only after approval | Existing alternative payment text source | Prominent disclosure; manual billing remains available |
| CAMERA | Yes | Yes | Barcode/scanner/photo flows | Request at scan/photo action |
| RECORD_AUDIO | Yes | Yes | Voice billing | Request at microphone action |
| Fine/coarse location | Yes | Yes | Nearby shops/location features | Request only in customer/location flow |
| POST_NOTIFICATIONS | Yes | Yes | Alerts and payment notifications | Request at notification setup |
| FGS special use | Yes | Yes | User-enabled continuous payment monitoring | Disclosure and Play declaration |
| Battery optimization exemption | Review required | Optional | Background detection resilience | Explain loss if denied; manual fallback |
| WRITE_EXTERNAL_STORAGE | No for API 29+; legacy only | Legacy only | Backwards-compatible export | Prefer share sheet/scoped storage |
| Bluetooth | Conditional | Conditional | Printer discovery | Request at printer setup |

Official Play policy must be checked before release. A packaged flavor with SMS or accessibility declarations must not be published to Play.
