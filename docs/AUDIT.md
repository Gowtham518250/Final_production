# RETAIL MIND — Phase 0 Production Audit

Audit date: 2026-12-01  
Branch: `ui-prod-ready`  
Scope: owner app, customer app, authentication, navigation, release configuration, tests, and source quality.

## Executive summary

Retail Mind is feature-rich but not yet production-simple. The repository has an active 5-destination `AppBottomNav`, but the actual implementation has 4 items plus a center add-sale action and mixes owner, customer, worker, AI, store, and advanced modules in overlapping entry points. The dashboard and billing files are very large; the current theme is split between `main.dart`/`AppColors`, `theme/app_theme.dart`, and ad-hoc widgets.

Baseline evidence:

- Analyzer: **0 errors, 550 warnings, 2,040 infos, 2,590 total findings**.
- Tests: **1,065 passed, 39 skipped/pending**, 0 failures.
- Test files: 158.
- Logger/output scan: 1,224 `print`/`debugPrint` matches across 100 Dart files.
- Route/navigation matches: 164 across 39 files.
- Sensitive or debug-oriented files are present in `lib/`, including `investor_analytics_dashboard.dart`, `retail_mind_promo_player_page.dart`, `hybrid_accuracy_test_page.dart`, `ui_components_guide.dart`, `transaction_integration_guide.dart`, `new_features_summary.dart`, and `API_FIXES_CHANGELOG.dart`.
- Worktree: dirty at audit start, with a very large set of modified files. The audit is read-only and the branch was switched to `ui-prod-ready` with those existing changes preserved.

## 1. Screen inventory

### 1.1 Registered owner and shared routes

The route map is in [main.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/main.dart:1854).

| Route | Screen/file | Reachability | Verdict |
|---|---|---|---|
| `/dashboard` | [dashboard_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/dashboard_page.dart:165) | Owner | Core |
| `/sales-entry` | [sales_entry_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/sales_entry_page.dart:76) | Owner/worker subject to restrictions | Core |
| `/khata` | [khata_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/khata_page.dart:27) | Owner/worker | Core |
| `/inventory` | [inventory_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/inventory_page.dart:46) | Owner/worker depending on permissions | Core |
| `/more` | [more_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/more_page.dart:8) | Owner | Core |
| `/recent-transactions` | [recent_transactions_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/recent_transactions_page.dart:144) | Owner | Core |
| `/all-transactions` | [all_transactions_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/all_transactions_page.dart:21) | Owner | Core |
| `/transaction-recorder` | [transaction_recorder_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/transaction_recorder_page.dart:7) | Owner | Secondary |
| `/invoices` | Redirect target is `KhataPage` in the route map | Owner | Duplicate/broken route |
| `/profit-loss` | [profit_loss_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/profit_loss_page.dart:11) | Owner via dashboard/More deep links | Core |
| `/closing` | [day_closing_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/day_closing_page.dart:13) | Owner | Core |
| `/analytics` | [analytics_dashboard.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/analytics_dashboard.dart:15) | Owner | Secondary |
| `/expense` | [expense_tracker_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/expense_tracker_page.dart:88) | Owner | Core |
| `/customers` | [customers_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/customers_page.dart:13) | Owner | Secondary |
| `/purchase-orders` | [purchase_orders_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/purchase_orders_page.dart:17) | Owner | Core/secondary inventory module |
| `/supplier`/supplier route links | [supplier_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/supplier_page.dart:10) | Owner | Secondary |
| `/inventory-upload` | [inventory_upload_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/inventory_upload_page.dart:14) | Owner | Advanced |
| `/attendance` | [attendance_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/attendance_page.dart:24) | Owner/worker | Core for worker |
| `/worker-management` | [worker_management_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/worker_management_page.dart:12) | Owner | Secondary |
| `/worker-detail`/attendance detail/pin reset | Worker detail pages | Owner/worker deep links | Secondary |
| `/gift-cards` | [gift_cards_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/gift_cards_page.dart:8) | Owner | Advanced |
| `/gift-card` | [gift_card_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/gift_card_page.dart:55) | Owner | Duplicate |
| `/whatsapp-orders` | [whatsapp_order_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/whatsapp_order_page.dart:273) | Owner | Duplicate |
| `whatsapp-orders` alternate file | [whatsapp_orders_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/whatsapp_orders_page.dart:10) | Owner/deep links | Duplicate |
| `/online-orders` and `/owner-orders` | [screens/owner/online_orders_tab.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/owner/online_orders_tab.dart:15) | Owner | Core online module |
| [online_orders_tab.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/online_orders_tab.dart) | Alternate root implementation | Owner/deep links | Duplicate |
| `/online-store` | [screens/owner/online_store_hub_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/owner/online_store_hub_page.dart:54) | Owner | Secondary |
| `/online-store-manager` | [online_store_manager_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/online_store_manager_page.dart:10) | Owner | Secondary |
| `/online-shopping-config` | [screens/owner/online_shopping_config_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/owner/online_shopping_config_page.dart:13) | Owner | Advanced |
| `/online-payment-history` | [online_payment_history_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/online_payment_history_page.dart:8) | Owner | Secondary |
| `/shop-profile` and `/shop-details` | [shop_profile_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/shop_profile_page.dart:32) | Owner | Core settings |
| `/printer-settings` links | [printer_settings_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/printer_settings_page.dart:10) | Owner | Secondary |
| `/bank-recon` | [bank_recon_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/bank_recon_page.dart:7) | Owner | Advanced |
| Bank statement parser | [bank_statement_parser_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/bank_statement_parser_page.dart:10) | Owner | Duplicate/advanced |
| GST filing/compliance | [gst_filing_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/gst_filing_page.dart:11) | Owner | Advanced |
| Tally export | [tally_export_service.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/tally_export_service.dart) | Owner/export action | Advanced |
| `/loyalty` links | [loyalty_program_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/loyalty_program_page.dart:6) | Owner | Advanced |
| Loyalty network | [loyalty_network_dashboard.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/loyalty_network_dashboard.dart:9) | Owner | Advanced |
| `/schemes` links | [schemes_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/schemes_page.dart:7) | Owner | Advanced |
| `/festival-alerts` links | [festival_alerts_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/festival_alerts_page.dart:7) | Owner | Advanced |
| `/marketing` links | [marketing_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/marketing_page.dart:8) | Owner | Advanced |
| `/growth-agent`, `/retail-growth` | Growth suite/agent pages | Owner | Advanced/experimental |
| `/retail-intelligence` | [retail_intelligence_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/retail_intelligence_page.dart:18) | Owner | Advanced |
| `/smart-payment-matcher` | [smart_payment_matcher_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/smart_payment_matcher_page.dart:13) | Owner | Advanced |
| `/bank-statement-parser` | [bank_statement_parser_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/bank_statement_parser_page.dart:10) | Owner | Advanced |
| `/query`, `/ai-query`, `/ask-retail-mind` | [features/ai_query/screens/ai_query_screen.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/ai_query/screens/ai_query_screen.dart:29) | Owner | Secondary/core only if usage data confirms |
| `/chatbot-help` | [chatbot_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/chatbot_page.dart:18) | Owner | Secondary |
| `/agent-control-center` | [agent_control_center_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/agent_control_center_page.dart:5) | Owner | Advanced |
| `/subscriptions`, `/billing` | [retailmind_subscription_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/billing/retailmind_subscription_page.dart:17) | Owner | Secondary |
| `/enterprise-pnl` | [enterprise_pnl_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/enterprise_pnl_page.dart:8) | Owner | Duplicate/advanced P&L |
| `/enterprise` | [enterprise_control_panel.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/enterprise_control_panel.dart) | Owner | Advanced/dev-like |
| `/system-mgmt` | [system_management_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/system_management_page.dart:8) | Owner | Advanced/dev-like |
| `/commission` links | [commission_dashboard_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/commission_dashboard_page.dart:6) | Owner | Advanced |
| `/pays/payroll` links | Payroll calculation helpers | Owner | Advanced |

### 1.2 Authentication and onboarding

| Route/screen | Reachability | Verdict |
|---|---|---|
| `_AppBootSplash` / `/ _boot` | All roles/startup | Core |
| [language_selection_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/language_selection_page.dart:10) | All roles | Core |
| [role_selection_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/role_selection_page.dart:21) | All roles | Core |
| [onboarding_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/onboarding_page.dart:85) | New owner/customer | Core |
| [decent_login_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/decent_login_page.dart:50) | Owner/worker | Core |
| [decent_register_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/decent_register_page.dart:30) | Owner | Core |
| [otp_verification_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/otp_verification_page.dart:11) | Owner/customer | Core |
| [forgot_password_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/forgot_password_page.dart:13) | Owner/customer | Core |
| [reset_password_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/reset_password_page.dart:10) | Owner/customer | Core |
| [register_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/register_page.dart:21) | Legacy registration | Duplicate |
| [geometric_registration_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/geometric_registration_page.dart:5) | Registered route and deep links | Duplicate |
| [owner_biometric_register_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/owner_biometric_register_page.dart:10) | Owner optional enrollment | Advanced |

### 1.3 Customer app

| Route/screen | Reachability | Verdict |
|---|---|---|
| `/customer-login` | [customer_login_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/customer_login_page.dart:15) | Customer auth | Core |
| `/customer-home` | [customer_home_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/customer_home_page.dart:7) | Customer | Core |
| `/customer-marketplace` | [customer_marketplace_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/customer_marketplace_page.dart:13) | Customer | Core |
| `/nearby-shops` | [nearby_shops_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/nearby_shops_page.dart:10) | Customer | Core |
| `/shop-browser` | [shop_browser_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/shop_browser_page.dart:10) | Customer | Core |
| `/customer-orders` | [order_history_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/order_history_page.dart:14) | Customer | Core |
| Customer cart/checkout | [cart_checkout_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/cart_checkout_page.dart:11) | Customer | Core |
| Shopping cart | [shopping_cart_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/shopping_cart_page.dart:9) | Customer | Duplicate/alternate cart |
| Customer AI shopping | [customer_ai_shopping_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/screens/customer/customer_ai_shopping_page.dart:9) | Customer/deep links | Advanced |

### 1.4 Settings, legal, and duplicate inventory

| Screen | Reachability | Verdict |
|---|---|---|
| [privacy_policy_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/privacy_policy_page.dart:5) | More/help or settings | Core |
| [terms_of_service_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/terms_of_service_page.dart:7) | Auth/settings | Core |
| [delete_account_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/delete_account_page.dart:10) | Settings/account | Core |
| [data_protection_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/data_protection_page.dart:7) | Settings | Core |
| [email_setup_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/email_setup_page.dart:9) | Settings/dev/admin | Dev-like/secondary |
| [share_shop_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/share_shop_page.dart:9) | Store/online settings | Secondary |
| [online_store_qr_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/online_store_qr_page.dart:11) | Store settings | Core online |

Explicit duplicates:

- `khata_page.dart` versus `khata_page_advanced.dart`.
- `gift_card_page.dart` versus `gift_cards_page.dart`.
- `purchase_order_page.dart` versus `purchase_orders_page.dart`.
- `whatsapp_order_page.dart` versus `whatsapp_orders_page.dart`.
- `online_orders_tab.dart` at root versus `screens/owner/online_orders_tab.dart`.
- `bank_recon_page.dart` versus `bank_reconciliation.dart` and `bank_statement_parser_page.dart`.
- `sales_entry_page.dart` versus `features/sales_entry/sales_entry_screen.dart` and `enhanced_billing_screen.dart`.
- `decent_login_page.dart` versus legacy `login` implementation; `register_page.dart`, `decent_register_page.dart`, and `geometric_registration_page.dart`.
- `invoices_page.dart`, `paid_invoices_page.dart`, and `/invoices` routing to `KhataPage` are inconsistent.
- Customer cart has `cart_checkout_page.dart` and `shopping_cart_page.dart`.
- Dashboard widgets overlap welcome, first-sale, quick actions, reports, and monetization surfaces.

Dev/demo screens that are reachable or easily deep-linked:

- [investor_analytics_dashboard.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/investor_analytics_dashboard.dart:11), linked from dashboard.
- [retail_mind_promo_player_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/retail_mind_promo_player_page.dart:5), linked from chatbot.
- [hybrid_accuracy_test_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/hybrid_accuracy_test_page.dart:15).
- [hybrid_payment_integration_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/hybrid_payment_integration_page.dart:16).
- [ui_components_guide.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/ui_components_guide.dart).
- [transaction_integration_guide.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/transaction_integration_guide.dart).
- [new_features_summary.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/new_features_summary.dart).
- [API_FIXES_CHANGELOG.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/API_FIXES_CHANGELOG.dart).

## 2. Navigation map

### 2.1 Owner current bottom navigation

From [app_bottom_nav.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/app_bottom_nav.dart:1):

```text
AppBottomNav
├── Home -> /dashboard
├── Add -> /sales-entry
├── Store -> store/modules route
├── AI -> AI chatbot/query route
└── Worker restrictions
    └── Add, Store, and AI may be blocked for staff
```

This is 3 simple destinations plus an add-sale center action and AI. It does not match the requested owner IA of Home, Billing, Khata, Stock, and More.

### 2.2 Dashboard deep entry points

```text
Dashboard
├── New bill -> /sales-entry
├── Voice bill -> /sales-entry?openVoice
├── Khata / customers
├── Inventory / low stock
├── Transactions
├── Expenses
├── Day closing
├── P&L / reports
├── Online orders
├── WhatsApp orders
├── Gift cards
├── Loyalty
├── Schemes
├── Workers and attendance
├── Store/online settings
├── AI assistant/chatbot
├── Investor analytics (current release risk)
└── More page
```

### 2.3 More page

[more_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/more_page.dart:8) is a flat two-column action grid with a promotional gradient header and 14 actions. It currently mixes online orders, growth, profile, purchasing, staff, inventory, reports, transactions, help, and replay guidance.

## 3. Visual audit

### Dashboard

1. Giant 18,000-line composition and many ad-hoc colors at [dashboard_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/dashboard_page.dart:165); should be thin composition.
2. Hardcoded indigo/violet/cyan/amber constants and mixed backgrounds from [dashboard_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/dashboard_page.dart:101).
3. 743 hardcoded-color/gradient/backdrop or Google Fonts-style matches and 441 state/UX matches.
4. Welcome/first-sale/promo/printer/marketplace surfaces push the actual daily data down.
5. 92 `print`/`debugPrint` matches and investor analytics plus promotional entry points increase cognitive noise and release risk.

### Billing

1. [sales_entry_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/sales_entry_page.dart:76) is about 11,400 lines and needs feature/widget extraction.
2. 363 visual-signature matches and 395 UX-state matches indicate substantial ad-hoc UI and repeated states.
3. Billing has multiple implementations: root page, `SalesEntryScreen`, and `EnhancedBillingScreen`.
4. Payment, cart, voice confirmation, preview, and catalog logic are likely interleaved rather than composed from small components.
5. Existing premium/smart/gradient-style widgets and Poppins usage conflict with the plain POS requirements.

### Khata

1. [khata_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/khata_page.dart:27) has 132 visual-signature matches.
2. `khata_page_advanced.dart` creates a duplicate implementation/terminology risk.
3. Customer, balance, transaction, reminder, and collection flows need a simpler primary action and consistent “Udhaar” helper copy.
4. Money and customer names need tabular grouping and locale-safe formatting.
5. Loading, empty, offline, and error states are not consistent across views.

### Inventory

1. [inventory_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/inventory_page.dart:46) has 50 visual-signature matches and 153 UX-state matches.
2. Stock, upload, camera, suppliers, purchase orders, and low-stock modules are distributed across several screens.
3. Jargon and module colors make the stock destination hard to predict.
4. Core low-stock and purchase needs should be above advanced analytics.
5. Offline stock updates need a persistent, unobtrusive sync state.

### More

1. Promotional gradient and heavy shadow header violates the production visual direction.
2. Flat grid cards use 14+ colors and rounded 24px surfaces.
3. [more_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/more_page.dart:34) contains only one flat set of actions rather than requested section grouping.
4. Replay first-sale coach is first-run guidance incorrectly mixed with permanent module actions.
5. Several items lack a clear owner-only, advanced-only, or worker-safe model.

## 4. UX audit

Confusing areas for a first-time shop owner:

- **Unclear navigation:** “Store” may mean inventory, online store, or shop modules; “AI” competes with core actions.
- **Jargon:** “GST reconciliation”, “UTR”, “enterprise P&L”, “LTV”, “cohort”, “module”, “smart”, and API/service names expose implementation concepts.
- **Too many choices:** dashboard, More, growth, intelligence, enterprise, retail growth, investor, and advanced modules compete with daily work.
- **Duplicate terms:** bill/invoice/receipt/paid invoice/transaction; gift card implementations; stock/inventory; orders/online orders/WhatsApp orders.
- **Ambiguous primary action:** dashboard has many CTAs and decorative cards rather than one obvious New bill action.
- **Worker permissions:** bottom nav restriction is localized, but implementation is not role-first across deep routes.
- **Payment feedback:** UPI waiting/received, split, Udhaar, and unmatched payment states need consistent language and confirmation.
- **Offline:** offline indicators exist in components/services, but they are not consistent enough for a clear “saved locally, syncing” contract.
- **Error quality:** raw exceptions, technical status, API responses, and `debugPrint` output may leak to developers or appear in crash contexts.
- **Destructive actions:** delete account/data, reset, delete bill/customer, and payment corrections need consistent consequences and confirmation.
- **First run:** multiple auth/register/onboarding implementations and long surfaces can create a dead-end or repeated setup.

## 5. Production audit

### 5.1 Analyzer and tests

- `flutter analyze --no-pub`: 0 errors, 550 warnings, 2,040 infos.
- `flutter test --no-pub`: 1,065 passed, 39 skipped/pending, 0 failures.
- Existing CI suppresses warning/info fatality in [dart.yml](/D:/retail_mind/FinalProduction_clean_20261023/.github/workflows/dart.yml:1). It will not enforce the target state of zero warnings.

### 5.2 Logging and PII

- Baseline scan found 1,224 `print`/`debugPrint` matches across 100 files.
- Existing logger packages/services exist, but `print` and emoji/debug text remain widespread.
- Raw exceptions and user-linked values may be passed to logs; a centralized, release-silent, PII-redacting policy is required.

### 5.3 Secrets and source configuration

- [email_secrets_defaults.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/email_secrets_defaults.dart) exists in source.
- SMTP app-password support is still present in app code/config.
- [android/app/google-services.json](/D:/retail_mind/FinalProduction_clean_20261023/android/app/google-services.json) contains a Firebase API key/client configuration, as expected for Firebase client setup, but public API identity must be separated from secrets and reviewed for repository history exposure.
- [utr_deduplication_service.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/utr_deduplication_service.dart:18) uses an environment-defined API key.
- `key.properties` is expected, while `key.properties.example` exists.
- Git history was not scanned in this read-only phase. Secret rotation and history exposure are open release tasks.

### 5.4 Debug/dev surfaces

- Investor analytics is linked directly from dashboard.
- Promo player is linked directly from chatbot.
- Hybrid accuracy/payment test screens are present and routes are disabled in the central route map, but they remain importable and not universally gated.
- UI/component, transaction integration, and feature summary screens remain source-visible.
- Dev tools must be behind `kDebugMode` or `--dart-define=SHOW_DEV_TOOLS=true`; not merely comment out routes.

### 5.5 Android permissions

Manifest evidence: [AndroidManifest.xml](/D:/retail_mind/FinalProduction_clean_20261023/android/app/src/main/AndroidManifest.xml:1).

High-risk or policy-sensitive permissions/services:

- `READ_SMS`, `RECEIVE_SMS`: Play-policy risk; requires exception or alternate flavor.
- `BIND_NOTIFICATION_LISTENER_SERVICE`: requires prominent disclosure and Play declaration.
- `BIND_ACCESSIBILITY_SERVICE`: genuine accessibility justification and declaration; remove if not essential.
- `FOREGROUND_SERVICE_SPECIAL_USE`: continuous payment monitoring justification.
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`: Play-policy risk; needs disclosure and scope.
- `ACCESS_FINE_LOCATION`/`ACCESS_COARSE_LOCATION`: used for nearby shops/customer location and must be runtime-gated.
- `RECORD_AUDIO`: runtime-gated for voice billing.
- `WRITE_EXTERNAL_STORAGE`: legacy, max SDK 28 only, but remove from general release policy if not needed.
- `CAMERA`: runtime-gated for scan and product/catalog flows.

### 5.6 Android release

- Target SDK is 36 in [build.gradle.kts](/D:/retail_mind/FinalProduction_clean_20261023/android/app/build.gradle.kts:31).
- Namespace/application ID: `com.retailmind.app`.
- R8/shrink resources enabled for release.
- Release signing is validated and is not silently debug-signed.
- AAB path and signing secrets are implemented in release workflow.
- Local actual signed AAB status could not be established during read-only audit.
- ProGuard rules, adaptive icon, splash, and exact Play declarations require verification.

### 5.7 Web release

- Web release workflow exists and builds in [flutter-web-build-smoke.yml](/D:/retail_mind/FinalProduction_clean_20261023/.github/workflows/flutter-web-build-smoke.yml:1).
- Firebase web configuration is injected in release workflow.
- Cloudflare deployment workflow exists.
- `web-deploy/` appears in the repository snapshot and must be audited for build-output tracking.
- Web privacy, mobile-only feature fallbacks, loading screen, base href, title, manifest, and metadata require review.

### 5.8 CI

- General analyze/test CI exists.
- Android debug smoke, web release smoke, Cloudflare deploy, and manual release workflows exist.
- Android/web smoke workflows do not cover every branch consistently.
- `dart.yml` on push/pull only uses selected base/feature branches.
- CI allows warning/info backlog, no goldens, and no release secrets injection in smoke builds.

### 5.9 Crash reporting

- Firebase Crashlytics dependency and initialization are present.
- `FlutterError.onError` setup exists in [main.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/main.dart:252).
- Platform dispatcher and release-only reporting need a single consistent verification.
- PII scrubbing and non-fatal reporting policy are not yet centralized.

## 6. Proposed new information architecture

Owner bottom navigation:

```text
1 Home
  - shop name/sync/status
  - Today totals
  - New bill
  - Needs attention
  - Recent bills
  - quick links
2 Billing
  - search/scan/voice
  - cart
  - collect payment
  - receipt
3 Khata
  - customer balances
  - money to collect
  - payments
4 Stock
  - inventory
  - low stock
  - purchase orders
  - suppliers
5 More
  - grouped sections
```

More:

```text
Sales & Money
Invoices, Transactions, Payments received, Expenses, Day closing, Profit & loss

GST & Accounts
GST filing, GST export, Tally export, Bank reconciliation

Customers & Growth
Loyalty, Gift cards, Schemes/offers, Marketing, Festival alerts

Online
Online store, Orders, WhatsApp orders, Store QR/share

Staff
Workers, Attendance, Commission, Payroll

Shop settings
Shop profile, Printer, Payment alerts, Language, Backup & restore, Data protection

Help & legal
Help, Privacy policy, Terms, Delete account, App version
```

Worker: Billing, Attendance, and read-only/limited Stock only.

Customer: Home, Search, Cart, Orders, Account.

AI: assistant entry in Home search/mic; no primary tab until usage evidence makes it daily-core.

## 7. Proposed design tokens

### Brand and semantics

- Primary: `#2563EB`
- Navy: `#0F172A`
- Success: `#059669`, success tint `#ECFDF5`
- Warning/Udhaar: `#D97706`, warning tint `#FFFBEB`
- Error: `#DC2626`, error tint `#FEF2F2`
- Info: `#2563EB`, info tint `#EFF6FF`

### Neutral scale

Slate 50–900: `#F8FAFC`, `#F1F5F9`, `#E2E8F0`, `#CBD5E1`, `#94A3B8`, `#64748B`, `#475569`, `#334155`, `#1E293B`, `#0F172A`.

Dark theme should use navy surfaces, elevated slate borders, white/near-white text, and the same semantic accent hues with AA contrast.

### Typography

- Family: Inter with Noto Sans script fallbacks.
- Scale: 12, 14, 16, 18, 22, 28.
- Weights: 400, 500, 600.
- Body line height: 1.4–1.5.
- Money, quantity, and table values: tabular figures.
- Bundle fonts locally; remove runtime Google Fonts fetching.

### Spacing, radius, elevation, motion

- Spacing: 4, 8, 12, 16, 24, 32, 48.
- Radius: 6 inputs/chips/badges, 8 buttons/cards, 12 sheets/dialogs.
- Elevation: cards use 1px slate border, no shadow; sheets/menus/FAB may use one soft elevation.
- Motion: 150ms/200ms, `Curves.easeOut`, fade/small slide only.

## 8. Prioritized fix plan

### P0 — Before UI migration

1. Freeze navigation and confirm ownership of duplicate screens.
2. Decide `/invoices` and invoice/bill/receipt terminology.
3. Gate/remove dev/demo/investor surfaces from release reachability.
4. Remove or isolate SMS, accessibility, and battery-exemption access decisions.
5. Confirm secrets, Firebase, SMTP, and release signing state.
6. Establish redacted centralized logging and crash reporting.
7. Add a baseline branch/dirty-worktree change baseline so later diffs remain surgical.

### P1 — Design system and owner IA

1. Create the `rm_*` token/theme source and thin aliases.
2. Replace the bottom nav and implement role-aware destinations.
3. Build core Rm components and tests.
4. Split dashboard and billing compositions into feature widgets.
5. Implement the grouped More page.
6. Add light/dark/golden coverage for 360px and 1.3x text.

### P2 — Core UX migration

1. Home: Today, New bill, attention, recent bills.
2. Billing: search/cart/payment/receipt/voice/offline states.
3. Khata and stock.
4. Invoices, reports, day closing.
5. Settings and grouped More.
6. Customer app and auth/onboarding.

### P3 — Production hardening

1. Zero analyzer errors/warnings.
2. Remove PII logging and print usage.
3. Secrets cleanup, history review, rotation list.
4. Signed AAB and web builds.
5. Play policy documentation and Data safety.
6. CI quality gates and release documentation.

## 9. Open decisions requiring approval

1. Should AI remain a Home entry, or can product analytics prove it is a core daily flow?
2. Should SMS/notification detection remain in Play builds, become a separate flavor, or move to notification-only detection?
3. Which implementation is canonical for Khata, Gift cards, purchase orders, WhatsApp orders, bank reconciliation, and billing?
4. Is `/invoices` intended to mean “Bills/Invoices” or should it be removed and merged into transactions?
5. Should the accessibility service remain in the Play build?
6. Is SMTP onboarding intended to be removed from the app and moved fully backend-side?
7. What is the canonical shop logo/brand color, and may the primary blue remain `#2563EB`?

## Phase 0 acceptance

Read-only audit complete. No application code behavior was intentionally changed. Implementation starts only after explicit approval of this audit.
