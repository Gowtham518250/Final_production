# Prompt B — Bills and Transactions Checkpoint Status

## Implemented

- Added a canonical `BillsPage` with All/Paid/Unpaid/Udhaar filters.
- Changed `/invoices` and `/bills` to open the Bills page instead of Khata.
- Updated More → Bills to use `/bills`.
- Added a `/transactions` route while preserving `/recent-transactions` and `/all-transactions`.
- Changed the legacy Transactions screen title to plain `Transactions`.

## Behavior preserved

- Existing invoice and sale local reads remain unchanged.
- Bill status is derived from existing totals and paid amounts.
- No financial values or transaction ordering were modified.

## Validation

- Bills/widget and invoice/dedup focused tests pass.
- Full suite: 1,076 passed, 39 skipped, 0 failed.
- Analyzer: 0 errors.
- Warnings: 556.
- Infos: 2,043.
