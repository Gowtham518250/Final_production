# Prompt B — Khata Checkpoint Status

## Implemented

- Updated the canonical `KhataPage` app bar and terminology.
- Replaced the gradient outstanding summary with a flat white/slate card.
- Used approved amber for Udhaar/money-to-collect and red only for genuinely overdue values.
- Replaced `Khata & Pending Udhar` with plain `Khata`.
- Replaced tabs with `Money to collect` and `Bills`.
- Replaced customer card radii/shadows with 8px bordered cards.

## Behavior preserved

- Khata loading, customer balances, invoice analytics, payment/reminder actions and existing deduplication logic were not changed.
- The advanced Khata implementation remains deprecated and is not redirected.

## Validation

- Khata-specific invoice/payment/dedup suite: 33 passed.
- Full suite: 1,075 passed, 39 skipped, 0 failed.
- Analyzer: 0 errors.
- Warnings: 555.
- Infos: 2,042.
