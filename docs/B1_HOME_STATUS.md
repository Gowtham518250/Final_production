# Prompt B — Home Migration Stop Point

## Implemented

- Added `lib/features/home/widgets/home_overview.dart`.
- Replaced the dashboard greeting block with:
  - Shop name and sync/offline status.
  - Today's sales, bill count, cash, UPI and Udhaar summaries.
  - Prominent New Bill action and voice-billing action.
  - Ask Retail Mind entry.
  - Needs Attention rows for Udhaar, low stock and unpaid online orders.
  - Latest five bills with a See all action.
  - Added explicit highlighted totals for Total Sales, Total Bills, Total Revenue and Online Orders.
  - Added bottom Home actions for Ask AI Agent and Voice Billing.
- Removed the old printer promotion and compact quick-action section from the dashboard flow.
- Preserved existing dashboard providers, sale loading, navigation and sync behavior.
- Reused existing `RecentBillData` grouping for recent bills.
- Added a 360px Home widget test.

## Validation

- Focused Home/Rm/navigation tests: 12 passed.
- Full suite: 1,075 passed, 39 skipped, 0 failed.
- Analyzer: 0 errors.
- Warnings: 554 (baseline was 550); 4 warnings are tied to presentation methods that became unreachable after replacing dashboard sections. They will be resolved during the next extraction pass.
- Infos: 2,041.

## Remaining before approval

- Actual light/dark, 360px and larger-device screenshots require a running app/device capture.
- Cash/UPI/Udhaar values are calculated from today's existing sale/payment fields; payment fields with unknown formats remain visible as unclassified rather than estimated.
- No chart or financial record behavior was changed.
