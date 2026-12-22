# KALLAH V05 Android DEV pilot

This standalone Android project lives alongside the Flutter baseline. It uses Java views, Android Keystore and SQLCipher. Package com.dnatechy.kallahpos.dev.v05 has separate storage. It does not open any Flutter database or reuse its credentials.

## Build and smoke check

Use JDK 21, Android SDK 36 and Gradle 9.3.1. From native-pos run `.\build.ps1 -Task assemblePilot -InstallOn SERIAL` with an authorized ADB serial, or omit -InstallOn for a build only. Add -ArmOnly for a phone package or -Offline if dependencies are already cached. The script stages original launcher art. The pilot uses a DEV signing key. Keep signing keys outside Git. A different key cannot upgrade the installed package. Preserve pending data and stop on a signature conflict. Never uninstall to force an upgrade.

For a previously built pilot use `.\build.ps1 -ApkPath .\KALLAH-V05-DEV-4.apk -Sha256 EXPECTED_DIGEST -InstallOn SERIAL`. This checks the supplied SHA-256, uses adb install -r and verifies launch. Run `gradle :app:connectedDebugAndroidTest` on an isolated emulator. Debug tests use a separate .qa package and synthetic data. CI signing keys are disposable.

## DEV 5.0.0-dev.4

Use Explore a local demo for offline testing. The fourteen business profiles keep separate sample stores. For connected tests the DEV server needs V05 protocol 4 and clients must refresh their profiles. Server source and deployment are separate. No legacy Flutter accounts or databases are claimed. Only the DEV environment is supported. Keep real shop data out of this pilot.

This version adds weighed sales and stock, split tenders, bulk collections, order-linked goods receipts, manual loyalty adjustments, register reconciliation, camera scanning, Excel files, USB printing and receipt output through Android print. Review payment conflicts on every device after sync. A UPI QR requests a payment. Always confirm the actual payment independently. No provider callback or automatic settlement is enabled.

## Earlier DEV 5.0.0-dev.2

The foreground sync worker continues immediately after each eight-page batch while the server has more changes or the local device still has uploads. A stalled download cursor triggers a retry. A local stock check now runs inside the bill transaction as well as before payment. The active cart saves customer or table edits even when item quantities stay unchanged. Wait for an active sign-in request before switching to demo or starting another request.

## Earlier DEV 5.0.0-dev.3 native port

This is a separate Android project on V05. No Flutter runtime, platform bridge, database migration or production connectivity. Install with the same DEV signing identity to retain dev.2 data. Keep any pending changes and never clear storage to work around a signature mismatch. Protocol 3 was required for dev.3. Existing owners need an online account check once. Local demo data remains separate for each business.

### Finding a screen

The header shows shop, business, role, current section, page and sync state. Tap the breadcrumb or More to search the modules available to the current user. Home clears navigation history. The contextual tab changes with business type. Choose up to six shortcuts through Home → Edit, and one of eight palettes through Settings. Four saved billing carts survive app restarts. A keyboard scanner can enter a barcode followed by Enter. Use the camera scanner in dev.4 or enter a code manually.

### Native coverage against V02 feature groups

| Area | Current Android workflow | Remaining work |
| --- | --- | --- |
| Dashboard and administration | Searchable drawer, breadcrumb, role-based tabs, quick actions, themes, active devices, pending count, review queue, shop alerts, role-specific help, owner activity log | Full V02 visual and settings parity, push notifications, user attribution and recovery |
| Sales and returns | Saved carts, quotations copied into empty carts, invoice search, discount, single additional tax, credit, receipts, full returns, weighed units and split tender | Dual units, line-level tax, partial returns, exchanges and statutory documents |
| Orders | Running orders, grouped tables, kitchen tickets, ready and settlement | Seat-level transfer, merged bills and automated routing |
| Inventory | Local item and batch search, expiry, variants, barcode, category and unit summaries, reorder levels, reasoned stock changes and stock ledger, local XLSX import and export | Full master edits, conversions, valuation and multi-sheet mapping |
| Purchase and suppliers | Supplier profiles, quotations, linked purchases, purchase orders, order-linked receipt and payables | Partial PO matching, supplier returns and complete statements |
| Customers and credit | Customer groups, linked bills, feedback, dated follow-ups, party summaries, ageing, part payments, bulk allocation, manual loyalty adjustments and reminders | Automatic reminders and complete customer pricing rules |
| Cash, expenses and reports | Cash in, out and counts, expense categories, period summaries, tenders, units, day book CSV and register variance | Full shift control, margins, statutory exports and consolidated branch reports |
| Employees, assets and branches | Staff profiles, attendance, leave, payroll and incentive entries, invitations, disable access, asset assignment, maintenance, lifecycle notes, warranty dates and branch directory | Payroll calculations, granular feature overrides, branch provisioning and switching |
| Printing and sharing | Share text, LAN, USB, paired Bluetooth Classic, Android print, payment QR, raster receipt output at 384 or 576 dots | Template designer, bank confirmation and hardware validation |

The fourteen business profiles change labels, shortcuts, stock defaults and relevant screens. Some use common registers. A branch directory entry is a local business record and does not create a server branch. Payment modes are records only. There is no online storefront, live payment processing or government filing integration.

### Shop alerts and owner history

The dashboard bell opens a local summary of held bills and orders, sync and review status for connected accounts, reorder and seven-day expiry warnings where applicable, and dated customer or asset reminders. Only the most recent dated entry recorded per profile is considered for follow-up or warranty reminders. Open the linked profile to record a new date. Refresh alerts to recalculate. Help opens shortcuts that are visible to the current role. Owners can open Settings → Activity log for the branch records stored here, 40 at a time, including their pending and review states. This log cannot establish who performed every action.

### Staff and sign-in

By default a registered DEV Admin releases the four-digit code after independent checks. Optional server-side SNS supports six-digit SMS codes for enrolled DEV numbers only. See the API V05 documentation for prerequisites. Live delivery has not been verified. The owner opens Team access, checks the staff member's number and full login request ID, and assigns a role before verification. The new member accepts the offer on their own installation after verification. Device caps apply. Owners should first sync and reconcile all staff devices before disabling a member. An offline device learns of revocation after reconnecting or local expiry. Role checks apply to navigation, writes and the server journal.

| Role | Additional access |
| --- | --- |
| Employee | Counter billing, orders, kitchen, customers, quotations, product lookup |
| Senior employee | Discounts, returns, credit and customer collections |
| Manager | Product writes, CSV and XLSX exchange, purchases, suppliers, expenses, stock, attendance, reports |
| Owner | Team access, linked owner devices, branch and employee registers |

### Linked profiles

Choose a customer or supplier when preparing a document. Only explicitly linked documents appear in that party's account summary. Matching free-text names never combines customers. Open a saved directory entry to see its activity and available actions. Employee records and team invitations are separate. Payroll and incentive entries do not initiate a payout or automatically post a duplicate expense. Follow-ups and warranty dates are shown on profiles. There are no automatic notifications.

### Files and data

Product export reads the current local device stock. Use the UTF-8 template from Products for new products. Keep barcodes as text, use one row per product, rupees with at most two decimal places, whole units or up to three decimal places for kg, L and m, stock tracking 1 or 0 and ISO expiry dates. No embedded newlines. Up to 500 products. Use the first worksheet with plain values and no formulas. Keep leading zeros by formatting barcodes as text. Duplicate barcode and batch combinations, or matching names and batches when no barcode exists, cancel the local transaction. Import enqueues normal product events. Other offline devices may still independently create duplicates. Day book export uses the selected report period. Files saved through Android's document picker are unencrypted. Choose a trusted location.

Store uses a separate encrypted branch database for owners and separate member and role scopes for staff. Do not clear app data. Foreground sync runs on resume, network availability, writes and manual refresh. The first accepted ticket transition wins. Stale invoice collections and losing transitions are marked for review and excluded from totals. Always reconcile actual cash and refunds. Independent offline sales can oversell.

### Verification before wider DEV use

- On a test installation, choose demo, add items, switch carts, restart, settle a sale and issue a full return. Check quantities and the day book.
- Test one invalid CSV row among valid rows. Confirm no partial stock, then correct the file and check the export.
- On two isolated DEV devices verify owner and staff sign-in, role filtering, staff removal, cold start, offline billing, conflicting collections and reconnect. Check each role against the server and the UI.
- Verify on small phones and tablets with a real printer and keyboard scanner. The source is a partial port. Do not use real shop data until Android build, device, MariaDB, API integration and migration checks pass.
