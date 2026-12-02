# Phase 2 — Navigation and Home Status

## Implemented

- Owner bottom navigation exposes Home, Billing, Khata, Stock and More.
- Worker bottom navigation exposes Billing, Attendance and Stock.
- Navigation labels pass through existing `AppLocalizations`.
- Dashboard uses `HomeOverview` for the first core business block.
- Home highlights:
  - Total sales
  - Total bills
  - Total revenue
  - Online orders
  - Cash
  - UPI
  - Udhaar given
  - New bill
  - Voice billing
  - Ask AI Agent
  - Needs attention
  - Recent bills
- The dashboard action dock/old bottom navigation was replaced by `AppBottomNav`.
- Rm status/offline components are used for sync and attention presentation.

## Preserved behavior

- Existing dashboard provider and sales calculations remain in `dashboard_page.dart`.
- Existing `/dashboard`, `/sales-entry`, `/khata`, `/inventory`, `/more`, `/attendance` and online routes remain unchanged.
- Existing Home callbacks still open the same existing billing, Khata, Stock, online and AI routes.
- No business logic, providers, API calls or localization keys were changed.

## Validation

- Focused navigation/Home/Rm tests: 10 passed.
- Full suite: 1,079 passed, 39 skipped, 0 failed.
- Analyzer: 0 errors, 556 warnings, 2,048 infos.
- The warning count is back to the Phase 0 baseline.

## Remaining

- Dark-mode and 360px golden screenshots need a running app/device.
- 1.3x text-scale golden verification is not complete.
- Dashboard still contains legacy presentation helpers and hardcoded colors because broad cleanup is deferred to later migration and Phase 3.
