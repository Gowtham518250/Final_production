# Retail Mind

Retail Mind is an offline-first retail/POS application for Indian shop owners, workers and customers. It includes billing, Khata/Udhaar, inventory, GST exports, expenses, day closing, online store and orders, staff/attendance, growth tools and an AI assistant.

## Platforms

- Android: Play and Direct flavors.
- Web: Flutter Web deployed through Cloudflare Workers.

## Requirements

- Flutter 3.47.x or compatible stable SDK.
- Dart 3.13.x.
- Android SDK/Java 17 for Android builds.
- Node 22 and Wrangler for Cloudflare deployment.

## Setup

```powershell
flutter pub get
flutter run
```

Keep real secrets in protected environment files or CI secrets. Safe example configuration is in `env/example.json`.

## Android

```powershell
flutter build apk --debug --flavor play --dart-define=APP_DISTRIBUTION=play
flutter build apk --debug --flavor direct --dart-define=APP_DISTRIBUTION=direct
flutter build appbundle --release --flavor play --dart-define=APP_DISTRIBUTION=play
```

Release signing requires protected `android/key.properties` or CI signing environment variables.

## Web

```powershell
flutter build web --release
npx --yes wrangler@4 deploy --config wrangler.jsonc
```

Do not deploy live without explicit approval.

## Testing

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub test/sales_entry_multi_item_pricing_test.dart
```

## Project structure

- `lib/core/`: configuration, navigation and shared infrastructure.
- `lib/theme/`: centralized Retail Mind design tokens.
- `lib/widgets/rm/`: reusable Retail Mind components.
- `lib/features/`: migrated feature and checkpoint implementations.
- `docs/`: audit, release, security and design documentation.
- `test/`: unit, widget, route and regression tests.
