# Retail Mind — Phase 0 UI Redesign Audit

Date: 2026-12-01

## Baseline

- Branch: `ui-prod-ready`
- Commit: `96840e5`
- Working tree: dirty at audit start.
- Existing changes are widespread across `lib/`, tests, documentation, Android flavor files and assets.
- No code or UI files were changed by this Phase 0 audit.

## Baseline quality

| Metric | Result |
|---|---:|
| Analyzer errors | 0 |
| Analyzer warnings | 556 |
| Analyzer infos | 2,048 |
| Tests passed | 1,076 |
| Tests skipped | 39 |
| Tests failed | 0 |

## Verified visual baseline

Repository-wide scan of `lib/**/*.dart`:

| Pattern | Verified count |
|---|---:|
| `Color(0x...)` literals | 3,396 |
| `GoogleFonts.*` usages | 2,327 |
| Linear/Radial/Sweep gradients | 162 |
| `BackdropFilter` usages | 6 |
| `BoxShadow` usages | 254 |
| `BorderRadius.circular()` radius >= 13 | 761 |
| Emoji/sample emoji glyphs | 129 |
| Marketing-style terms (`Premium`, `Smart`, `AI-powered`, `Enterprise`, `Supercharge`, `Unlock`) | 167 |
| Looping/scale motion patterns | 90 |

Scan method: ripgrep/Select-String over Dart files only. Counts include third-party wrappers and intentional chart/status/native integrations, so final cleanup targets should be applied selectively.

## Theme state

Two theme sources still coexist conceptually:

- [rm_theme.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/theme/rm_theme.dart) provides a centralized RM theme.
- [app_theme.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/theme/app_theme.dart) is now compatibility-alias territory but still contains a legacy history.
- [main.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/main.dart) still wires `AppTheme.buildTheme` in at least one application theme path.
- [visual_widgets.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/visual_widgets.dart) still exposes `AppColors` compatibility values and legacy palette members.

This is a partial migration, not one finished design system. Phase 1 must make the RM theme the only source used by application ThemeData and convert aliases to thin deprecated compatibility shims.

## Main screen audit

### Owner bottom navigation

- [app_bottom_nav.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/app_bottom_nav.dart:1) has a role-aware `NavigationBar`.
- It currently resolves owner, worker and customer destinations through shared role configuration.
- Mobile labels and icons are visible, but it has not yet been removed from direct state checks and fully tested against route loss/back behavior.

Top problems:

1. Role loading is async and can briefly show an owner configuration.
2. Customer navigation is configured but is not guaranteed to be the active app shell.
3. Navigation callbacks route directly to namespaced paths rather than a centralized guard/composition.
4. Tab-state preservation and Android back behavior are not verified.

### Dashboard

- [dashboard_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/dashboard_page.dart:16350) remains an oversized composition file.
- [home_overview.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/home/widgets/home_overview.dart) is a usable extracted core overview.

Top problems:

1. The file still contains many unreachable legacy presentation helpers after partial extraction.
2. Dashboard sections remain interleaved with setup, marketing, charts and operational banners.
3. The Today overview uses compact cards, but the surrounding page still pushes too much lower-priority content before recent bills.
4. Hardcoded navy/slate/background colors remain in the composition.
5. The page still contains long-lived animation, decorative charts and legacy action surfaces.

### Billing

- [sales_entry_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/sales_entry_page.dart:6258) contains the canonical route's sticky total/action area.
- [sales_entry_screen.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/sales_entry/sales_entry_screen.dart:23) and [enhanced_billing_screen.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/sales_entry/enhanced_billing_screen.dart:14) remain alternate implementations.
- [voice_billing_widget.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/features/sales_entry/widgets/voice_billing_widget.dart:1) still has decorative rotating/pulsing voice presentation.

Top problems:

1. `sales_entry_page.dart` is approximately 11,400 lines and mixes UI, provider state and business callbacks.
2. Sticky actions include Save, Collect and Borrow but can become dense on 360px widths.
3. The app bar, row surfaces and dialogs still use Poppins/other fonts and hardcoded radii/colors.
4. Voice billing contains repeated pulse/wave/scale motion.
5. Product/cart rows are not yet standardized around a single RmListTile/cart component.

### Inventory

- [inventory_page.dart](/D:/retail_mind/FinalProduction_clean_20261023/lib/inventory_page.dart:2271) has the current Stock app bar and list composition.

Top problems:

1. Large use of GoogleFonts/Poppins and hardcoded colors.
2. Multiple dialogs and search/edit surfaces have inconsistent radii and borders.
3. Inventory states need consistent loading/empty/error/offline presentation.
4. Product rows have dense but not yet standardized quantity/status information.
5. The file is large and contains voice, upload, scan and offline logic close to presentation code.

### Khata

- [khata_page.dart](/D:\retail_mind\FinalProduction_clean_20261023\lib\khata_page.dart:1586) is the canonical Khata implementation; an advanced duplicate remains.

Top problems:

1. Duplicate Khata implementations remain.
2. The page mixes Khata, customer analytics and invoice analytics.
3. It still uses multiple font families and hardcoded amber/red/blue values.
4. Customer cards need 56–64dp list density and consistent status badges.
5. The outstanding summary needs a simpler Money to collect hierarchy.

### More and Settings

- [more_page.dart](/D:/retail_mind\FinalProduction_clean_20261023/lib/more_page.dart:1) is grouped and flat but still uses static hardcoded route strings.

Top problems:

1. Modules and production-reachable settings are not fully centralized.
2. App version is informational and should remain non-actionable.
3. Store QR/backup/GST/privacy routes should be verified for canonical screen availability.
4. The page is statically grouped; role/module visibility is not fully configuration-driven.

### Customer app

- Core files are under [lib/screens/customer/](/D:/retail_mind\FinalProduction_clean_20261023/lib/screens/customer/).

Top problems:

1. Some customer screens still inherit dark or marketing visual styles.
2. Duplicate cart implementations remain in root and feature screens.
3. Marketplace cards/search surfaces need consistent compact financial/product hierarchy.
4. Customer navigation is not fully isolated in a dedicated navigation shell.

### Auth, onboarding and AI

Top problems:

1. Splash/onboarding/login/register still contain gradients, shadows and decorative circles in places.
2. Role/onboarding content uses scale/slide/looping presentation.
3. AI screens contain large rounded panels and repeated indigo/purple palettes.
4. Voice transcript, listening, processing and error states are not standardized through one calm component pattern.

## Proposed exact token values

Brand:

- Primary: `#2563EB`
- Navy: `#0F172A`

Semantic:

- Success/Paid: `#059669`
- Success tint: `#ECFDF5`
- Warning/Udhaar/Low stock: `#D97706`
- Warning tint: `#FFFBEB`
- Error: `#DC2626`
- Error tint: `#FEF2F2`
- Info: `#2563EB`
- Info tint: `#EFF6FF`

Neutral slate scale:

- 50 `#F8FAFC`
- 100 `#F1F5F9`
- 200 `#E2E8F0`
- 300 `#CBD5E1`
- 400 `#94A3B8`
- 500 `#64748B`
- 600 `#475569`
- 700 `#334155`
- 800 `#1E293B`
- 900 `#0F172A`

Typography:

- Family: Inter.
- Fallbacks: Noto Sans and current Indic fallback assets.
- Scale: 12, 14, 16, 18, 22, 28.
- Weights: 400, 500, 600.
- Body line height: 1.4–1.5.
- Money/quantity/table values use `FontFeature.tabularFigures()`.

Spacing:

- 4, 8, 12, 16, 24, 32.

Radius:

- 6: input, chips, badges.
- 8: buttons and cards.
- 12: bottom sheets and dialogs.
- Circular only for avatars/status indicators.

Elevation:

- Cards: 1px border, no shadow.
- Dialogs, menus, bottom sheets and FAB: one soft shadow level.

Motion:

- 150ms/200ms.
- `Curves.easeOut`.
- Fade and small vertical slide only.
- No scale-on-tap bounces or looping decorative animations.

## Priority proposal

1. Complete the RM theme alias cleanup.
2. Remove remaining Poppins/GoogleFonts in migrated core screens.
3. Replace the dashboard with a thin composition and extracted Rm widgets.
4. Standardize billing sticky total, cart rows and payment selection.
5. Standardize Khata, Stock and Bill/Transaction list rows.
6. Complete More/settings route and role configuration.
7. Migrate customer app and auth/onboarding.
8. Remove global gradients/shadows/radii/emojis with exact before/after counts.

## Open questions

1. Should we keep `AppColors` and `AppTheme` as deprecated aliases indefinitely, or remove them once all direct usages are migrated?
2. Is billing canonical route `/sales-entry` and its current implementation approved as no-redirect?
3. Should the old Khata advanced implementation remain hidden/deprecated in release?
4. Is the existing Inter bundled asset enough for Indic scripts, or are specific Noto Sans Indic fonts needed?
5. Should owner dashboard first block remain fixed at 360px height, or fit-by-wrap on 360x640?

## Phase 0 status

Read-only audit complete. No UI or business code was modified during this audit.
