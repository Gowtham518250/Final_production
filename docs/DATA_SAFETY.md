# Data Safety Draft

## Data categories

- Account identity: phone, email, name and authentication identifiers.
- Shop profile: shop name, address, phone and business details.
- Financial records: bills, payments, balances, expenses and GST records.
- Inventory: products, quantities and supplier records.
- Worker/attendance: worker identity and work sessions.
- Customer/marketplace: customer account, shop selections, cart and order records.
- Device/performance: optional crash, connectivity and performance diagnostics.
- Sensitive access: notification/SMS/accessibility-derived payment event metadata only with user-enabled Android access.

## Storage and sharing

- Primary records are stored with local app storage and synchronized to backend/Firebase APIs.
- Authentication tokens use secure storage integrations.
- Payment and subscription verification must remain server-side.
- External sharing may occur only through user-selected WhatsApp, printing, PDF and export actions.

## Encryption and deletion

- Transport: HTTPS is required for release API calls.
- Android: application backup is disabled in the manifest.
- Deletion: in-app delete-account flow exists, but backend deletion completion must be manually verified.
- Retention: backend retention periods are not proven by source audit and require provider confirmation.

## Manual actions

- Confirm privacy and terms public URLs.
- Confirm deletion propagation across Firebase, backend records and local secure storage.
- Complete Google Play Data safety from verified backend/provider records.
