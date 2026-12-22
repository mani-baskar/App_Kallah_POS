# KALLAH V05 Android DEV pilot

This standalone Android project lives alongside the Flutter baseline. It uses Java views, Android Keystore and SQLCipher. Package com.dnatechy.kallahpos.dev.v05 has separate storage. It does not open any Flutter database or reuse its credentials.

## Build and smoke check

Use Android Studio JBR 17+, Android SDK 36 and Gradle 9.3.1. From native-pos run .\build.ps1 -Task assemblePilot. For a smaller ARM64 phone package add -ArmOnly. If all Google Maven artifacts have already been cached, add -Offline. The initial offline build used -SkipPilotLint because lint-gradle was unavailable. Pilot is signed for DEV testing only. Release keys must stay outside Git. The build copies the original launcher artwork locally.

Choose Explore a local demo for a separate offline sample per business. Add an item, create a bill, reopen and check stock and returns. For connected testing the DEV V05 API and a registered DEV Admin phone must be enabled. Match the request ID and independently verify the tester before confirming. No SMS is sent. Another installation uses the same mobile with a fresh Admin approval. No legacy accounts are claimed. A revoked offline installation can only learn about revocation on reconnect.

## DEV 5.0.0-dev.2

The foreground sync worker continues immediately after each eight-page batch while the server has more changes or the local device still has uploads. A stalled download cursor triggers a retry. A local stock check now runs inside the bill transaction as well as before payment. The active cart saves customer or table edits even when item quantities stay unchanged. Wait for an active sign-in request before switching to demo or starting another request.

## Boundaries

- MainActivity handles navigation and lifecycle. Onboarding owns phone, code and profile selection. Ui contains shared views. Business defines fourteen profiles and quick actions.
- Shop owns the dashboard, summary reports, device management and simple registers. Catalog, Billing, Tickets and Receipts own stock, the cart, order transitions, sharing and ESC/POS LAN and paired Bluetooth Classic printing with Tamil-capable raster output at 384 and 576 dots.
- Store keeps a separate encrypted database per branch with an atomic outbox, stock and sale projections and a saved billing cart. Vault protects the local key. Api is pinned to DEV. Sync runs only in the foreground, on resume, connectivity, writes and manual refresh. Poll intervals are four seconds for orders and kitchen and thirty seconds elsewhere, with backoff.
- The first accepted ticket transition wins. Rejected duplicates stay visible on the originating device for manual payment checks. Refunds and cash reconciliation require human review. Independent offline sales may oversell. Do not clear app data with pending changes.

## Pilot limits

New V05 shops only. No full migration, legacy reporting projection or bidirectional Flutter sync. Full Flutter UI and configuration parity, employee permissions, GST and discounts, fractional units, detailed ledgers, Excel workflows, USB printing, background sync and supervised recovery are pending. Payments record a mode only. Pharmacy batches and expiry checks are inventory aids. Other verticals share billing and register screens. Test on actual printer hardware before enabling automatic printing. Use test data only.
