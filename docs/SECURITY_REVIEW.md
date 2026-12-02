# Security Review

## Source and configuration

- No private SMTP App Password value was found in `email_secrets_defaults.dart`; that file is a placeholder/default slot.
- `email_sender_service.dart` retains direct SMTP code, but release SMTP is disabled unless explicitly allowed and the route is developer-only.
- Firebase client configuration exists in `android/app/google-services.json` and is required client identity data.
- UTR deduplication API configuration is environment-defined.
- Android signing uses ignored/protected `key.properties` or CI environment variables.

## Git history

Repository history searches found `AIza` and `app_password` in baseline checkpoint commits. Actual values must be reviewed and rotated where provider records confirm exposure. Commit references are retained in `docs/SECRETS_TO_ROTATE.md`.

## Required manual security actions

- Review provider-side Firebase API key restrictions.
- Review and, if present, rotate Gmail SMTP App Password credentials.
- Move email delivery fully server-side when a backend endpoint is available.
- Review Firestore security rules; no repository-local rules file was found.
- Verify server-side Cashfree/payment verification and subscription verification.
- Verify account deletion against actual backend behavior.

## Logging

Central redaction was added in `lib/core/logging/log_redactor.dart` and connected to comprehensive/error logging and Crashlytics reporting. Widespread legacy `print`/`debugPrint` usage remains a cleanup backlog and must not be assumed redacted everywhere.
