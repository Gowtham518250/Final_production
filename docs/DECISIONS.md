# P0 Duplicate and Canonical Implementation Decisions

No duplicate source files are deleted or redirected during P0. Redirecting production routes requires preserving existing deep links and, for billing, separate approval.

| Duplicate group | Canonical candidate | Reason | Routes/deep links | Tests needed | Risk |
|---|---|---|---|---|---|
| Khata | `khata_page.dart` | Reached by `/khata`; existing route also incorrectly reuses it for `/invoices` | `/khata`, `/invoices` | Khata create/edit/pay/balance tests | Advanced duplicate may contain features absent from canonical page |
| Gift cards | `gift_cards_page.dart` | Reached by `/gift-cards` | `/gift-cards`, `/gift-card` | Issue/redeem/balance tests | Old route `/gift-card` remains separate |
| Purchase orders | `purchase_orders_page.dart` | Reached first and backend-synced; route duplicate was removed in favour of this implementation | `/purchase-orders` | Supplier, create, receive, sync tests | Legacy local-only implementation must remain reachable for compatibility until migration |
| WhatsApp orders | `whatsapp_order_page.dart` | Reached by `/whatsapp-orders` in route map | `/whatsapp-orders` | Order load/action/share tests | Alternate implementation has overlapping UI |
| Online order tabs | `screens/owner/online_orders_tab.dart` | Explicit canonical route comment in `main.dart` | `/online-orders`, `/owner-orders` | Owner order lifecycle tests | Root duplicate still imports a second implementation |
| Bank reconciliation | `bank_recon_page.dart` | Reached by `/bank-recon` | `/bank-recon`, `/bank-statement-parser` | Statement upload, match, reconcile tests | Statement parser and reconciliation service overlap |
| Billing | Billing comparison deferred | `sales_entry_page.dart` is currently routed, but feature implementations require evidence-based comparison | `/sales-entry`, legacy feature routes | Sales pricing, GST, voice, payment, deduplication tests | No route redirect in P0/P1 |
| Login | `decent_login_page.dart` | Reached by `/login` | `/login`, legacy login links | OTP/password/Google login tests | Legacy login page may remain used by deep links |
| Registration | `decent_register_page.dart` | Reached by `/register` | `/register`, `/geometric-registration` | Registration validation and auth tests | Two alternate visual implementations |
| Customer cart | `cart_checkout_page.dart` | Checkout is the direct commerce flow | Customer cart/checkout routes | Cart totals, stock, order ownership tests | Alternate shopping cart implementation |
| Profit/loss | `profit_loss_page.dart` | Reached by `/profit-loss` | `/profit-loss`, `/enterprise-pnl` | P&L calculation and export tests | Enterprise P&L duplicates reporting features |

## Billing implementation comparison

No billing route is redirected in P0. `sales_entry_page.dart` is the implementation reached by `/sales-entry`. Feature-first implementations exist under `lib/features/sales_entry/`, including `SalesEntryScreen` and `EnhancedBillingScreen`, but the audit has not yet completed behavior and test-based canonical selection.

Required before any billing redirect:

- Compare cart/item/pricing/GST behavior.
- Compare payment and voice flows.
- Compare offline and deduplication behavior.
- Compare existing test coverage.
- Perform a billing-specific regression pass.
- Obtain explicit approval.
