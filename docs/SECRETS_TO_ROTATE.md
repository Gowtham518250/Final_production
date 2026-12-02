# Secrets to Rotate

This document contains no secret values.

| Credential type | Exposed file/config | Commit/status | Recommended action |
|---|---|---|---|
| Gmail SMTP sender/App Password | `email_secrets_defaults.dart`, secure local email setup | Source credential slots/defaults; actual values may exist in local state or history | Rotate immediately, remove direct SMTP sending, move email delivery server-side |
| Firebase Android client API key | `android/app/google-services.json` | Public Firebase client configuration in source | Restrict by Android package/SHA and review Firebase project access; Firebase keys are identifiers, not substitutes for server security rules |
| Firebase web client configuration | Environment/dart-define configuration | CI secrets and local build configuration | Restrict web API key by HTTP origin and verify project policy |
| UTR deduplication API key | `--dart-define` `REDIS_API_KEY` integration | Server/config secret must not live in Flutter config | Rotate if exposed in build logs; move to backend/authenticated server integration |
| Android release keystore credentials | `key.properties`, CI secrets | Not included in audit findings by value | Rotate/reissue signing credentials if repository history or CI logs are exposed |

Git-history exposure review and secret rotation require repository-level and provider-side action before release. The app must not print secret values.
