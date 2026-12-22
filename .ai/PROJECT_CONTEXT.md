## 2026-12-19 - Retired sale lines

Keep source deletion times on feed replay. An equal-revision sales check can restore retired timestamps under the existing pull marker when both sides have retired the same line and no local edits are pending. Always recheck against hosting.

## 2026-12-19 - DEV retry timing

Scheduled command delays are 5, 10, 20, 40 and 60 seconds. Android background jobs and offline devices can take longer. Sync transport and media API calls retry a TLS protocol alert once with unchanged signed bytes. Keep certificate validation and redirect restrictions. Empty queue with an outstanding pull is not confirmation.

## 2026-12-19 - Sync status on startup

Only show All synced after a page or general pull, with an empty queue and no active sync or holds. A heartbeat alone only confirms connectivity.

## 2026-12-19 - DEV business sync structure

Continue importing lib/core/common/sync/business_transaction/business_transaction_engine.dart. The engine owns local commits and record recovery. Keep fields and branch checks in their owning adapters.

| Folder | Responsibility |
| --- | --- |
| replica/ | contracts, HTTP, outbox scheduling, conflict decisions and push/pull processing |
| adapters/ | customers, branch settings, work items, inventory, local commands, module graphs, relationships and operational rows |

DEV API counterpart 0756659. No database, route, role or printer policy changes. The branch settings test now verifies the saved branch payload separately from the device calibration introduced in cc0a3a9. Never mark delivery complete from a device status label alone.

## 2026-12-19 - DEV Android worker startup and Windows KPI

PendingBillSyncJobService acknowledges Android before worker preparation. Flutter initialization waits asynchronously with a startup timeout and verifies ownership before dispatch. An earlier DEV exit record showed a job start ANR. A separate emulator cold launch also reported slow process startup. Monitor on physical devices. Windows KPI retains role and plan checks, accepts only the Windows Hello not-configured signal when no credential is set and keeps cancellation, policy errors and mobile privacy locked.

## 2026-12-19 - DEV record retries and Android sync

Independent page, general and outbox retry timers. Failed background push still permits peer pulls. Keep failed records and their successors queued with backoff. Scoped snapshots never acknowledge an incomplete stream. Extract replica adapters and the Android worker. Android status notification offers Pull, Push and Refresh. Requires notification permission and OS job execution. Force stop and device lock after reboot can delay work. The API probe now waits 30 minutes. Cron email setup in API Dev_v01 6e8e0aa.

## 2026-12-18 - Prevent circular waits after retry sequence collisions

BusinessTransactionEngine now uses base revision then local sequence in both scheduled retry and outbox dispatch. Unresolved holds still block the same record. New SQLite tests failed before and passed after for sales and inventory units. 63 SQLite and billing tests passed. Broader regression 127 passed, nine role and thermal assertions failed. No changes to permissions, printer policy, schema or hosting. DEV live replay pending.

## 2026-12-18 - DEV-SYNC-20261218

Recover posted sales edits and voids without resending unrelated customer price memory. Require complete, balanced replacement lines and retain pending work. Recover an archived conflicting edit only for equivalent unlinked lines with matching financial facts. On peer apply failure, use itemized snapshot recovery without acknowledging gaps. Retry overdue commands, catch up on reconnect/resume and once per minute while active, keep minimized Windows sync running and retry failed background pulls. API counterpart Dev_v01 2992ecf accepts valid legacy voids and verifies matching second cancellations.

77 SQLite/sales/UI tests and one Windows lifecycle test passed. DEV Android and Windows debug builds passed with the pre-existing local pubspec version edit excluded from commit. See Testing Check list for pending live checks. No schema changes, production writes or releases.

## 2026-12-16 - Shared dependent sales filters (DEV)

Bill History now has a pinned Filters action beside its existing payment-status and compact controls. It defaults/resets to All Time, preserving access to older and future-dated bills. Overview defaults to Today. Both open the shared analytics_filter.dart UI through sales_filter.dart. Current period and selected customer restrict available categories/products; category selection restricts products. Incompatible child selections are removed before Apply. Optional groups, dependencies, related records, default period and date controls are page parameters, so other modules can omit Customer or Product without copying the page. Available sales options come from posted, nondeleted local bill/line history for the active branch.

SalesService supplies read-only filter relationships and existing analytics queries return complete matching bills. A scoped billHeader fallback preserves customer/date when editing or repeating a filtered bill outside the recent 500-row snapshot. Walk-in and uncategorized filters use ID 0. No API, schema, dependency, business-write, TST/PRD or R2 change. Existing local pubspec.yaml version edit is preserved and excluded from this task's commit.

Verification: existing sales baseline 17/17 PASS; final sales_redesign + sales_billing 26/26 PASS, including 390x844/1280x800 pinned controls, cascading selections, optional groups/dates, reset, error/retry, saved customer fallback and real SQLite employee/branch/draft/deletion checks. Targeted analysis has 0 errors, 1 existing unused voice-method warning and 8 existing info notices. Android DEV debug 1.4.6+22 built and updated in place on emulator-5554. Live UI verified fixed History button, category-only products, customer-restricted categories/products, Apply results and Reset. Windows is covered by 1280x800 widget tests; no native Windows or live sync/deployment acceptance claimed.

## 2026-12-13 - Owner row repair (DEV)

Verified record-sync dialogs show only Close. Sales History, Held Bills and Customer actions show Insert this row left of Send Error only on issues and for owners. The preview displays hosting and device values and requires Force Insert to submit the scoped confirmation. The DEV API rechecks the preview and commits canonical evidence and a manual_record_repair audit in one transaction. The client verifies hosting before retiring the selected installation's superseded proposals and acknowledging unchanged sale rows. Immutable posted evidence and unrelated records are protected. Pending linked operations still use normal sync.

Verification: 50 SQLite/system-sync tests passed, including both popup outcomes. DEV API operational sync suite passed 42 tests. A subsequent evidence-omission guard was verified with all four focused repair tests. API deployment and live device repair are separate acceptance steps. No schema migration.

## 2026-12-12 - Android pending-bill background sync (DEV)

Existing Android JobScheduler now owns persisted network-constrained outbox jobs: one-shot 93542 after commit/pause/startup (5-second coalescing), plus network-only 15-minute safety job 93543 for crash/registration and completion races. Backoff retains pending commands on offline/server/permission/schema failure. Android may defer jobs for battery/Doze; force-stop requires reopening the app. No always-on foreground service, new dependency or source file.

The existing controller can run a bounded 75-second push pass while lifecycle-paused, serialized with foreground/record sync. It rechecks capabilities, installation/epoch/filter/domain scope, uses original immutable commands and acknowledges only matching receipts. Native jobs are serialized. A cold job uses main.dart's retained headless entrypoint and the existing secure session, SQLCipher path, signing verifier and replica. Foreground startup cancels cold work at the next safe boundary and waits for its session/DB cleanup, preventing concurrent refresh/upload. UI privacy locks and normal Windows behavior remain unchanged. No activation/license/device-key reset, new DB schema or hosting/API change.

Focused SQLite background test PASS: offline pending retention, retry, overlap single-flight, screen-lock pause, cancellation before receipt acknowledgement/replay, installation isolation and no page pulls. Static analysis: no errors/warnings (11 info notices). First DEV APK built and installed in place on both emulators. On 5554, a persisted job survived process reclamation while offline; internet restoration while screen remained Asleep started a new headless process and completed without reopening the app (queue was empty; no live bill-upload claim). Final safety-job APK rebuilt and installed in place on both emulators; periodic jobs registered and existing-engine jobs finished without retry. Final cold entrypoint also finished without retry in an explicitly forced safety-job smoke test (not automatic reconnect evidence). Artifact SHA-256 d539477edf13aa450389b79b071c67a2f8578b2ca012d82be0c1e8a99c364d01. Real offline bill -> lock -> reconnect -> hosting/peer receipt remains WAITING_OWNER_TEST. DEV only; no TST/PRD promotion/R2 release.

## 2026-12-12 - Reuse verified Android update APKs (DEV)

Update retries now keep a completed APK in application-support/kallah_update, keyed by build and SHA-256. Each attempt rechecks authenticated release/environment metadata and file size/hash; installer cancellation or process restart reuses the verified file. Downloads stage as .part and are promoted only after integrity checks. Native Android accepts the app-private update directory, verifies SHA-256 again and copies the versioned file to its existing share provider. Once PackageInfo confirms the installed build, next startup/update check removes only owned APKs/partials with build <= installed from private storage and share cache; future builds/unrelated files stay. Windows retains its existing download/install flow with checksum verification.

Observed lifecycle: Android lock/background pauses ControllingEngine; resume retries the durable outbox. No foreground service/WorkManager exists, and this patch does not add background sync or explain/fix server HTTP 409. Android/Windows updater+notice tests passed (3): repeated/cancelled/failed installer, fresh engine reuse, tamper/partial rejection, installed-build cleanup and unrelated/future-file preservation. Static analysis has no errors/warnings (13 existing test info notices). Targeted DEV Android compileDebugKotlin passed with compileFlutterBuildDebug excluded (Dart updater already compiled by tests); this is not a full APK build. Physical installer/back/update acceptance remains pending. No promotion, R2 publishing or production changes.

## 2026-12-12 - Preserve hosting sync conflict diagnostics (DEV only)

PRD owner reports BD0009 and BD0013 contained only http_409. Read-only hosting result: BD0009 has an APPLIED draft (base 0 -> revision 1, local_seq 47); BD0013 has no matching canonical document/receipt in the query. Exact failing server code cannot be recovered from those reports. BackendTransport discarded structured error envelopes, and Send error can override the displayed message. DEV now retains bounded structured API code/message/request ID in BackendHttpError; record diagnostics keep them in reason/diff so Send error retains the cause. Raw HTML, details and response data are omitted. Three focused Backend tests passed including 401 refresh/scope checks and malformed/non-JSON replies. No hosting/API/data change, build/install, promotion or pending-bill recovery verified.

## 2026-12-12 - Keep unchanged held bill lines on Release

An unchanged held bill keeps its saved line UIDs during checkout, so posting no longer asks hosting to tombstone and recreate those lines. Payment, stock and credit still go through the existing atomic sale command. Edited held lines still require the existing host line soft-delete migration. Record checks report when current hosting verification is unavailable.

Verified one focused SQLite checkout test (holds, original line UID on checkout, stock and cash/credit). Companion DEV API tests verified the old-schema hold-to-post path and the peer POSTED change; an existing edited checkout rejected by missing schema succeeded when retried with the same operation after adding the column to the isolated fixture. No live device test or PRD recovery in this change.

## 2026-12-11 - DEV record cloud sync

Bill History, Held Bills and the Customer Directory expose a record cloud action. Bill and customer details have Sync this record. Employee access follows the existing signed session and domain permission. The action serializes with background sync, sends only the selected aggregate and its linked payment commands, and compares saved data against canonical hosting rows through DEV API 86d080a. It can replay original acknowledged commands when hosting is behind and verify again, or apply a single consecutive canonical server revision when no local work is unresolved. It does not reconstruct financial data when the original commands or trustworthy canonical evidence are missing.

DEV verification: 62 POS sales/SQLite tests and 13 API financial tests passed. Coverage includes selected bill and linked payment isolation, replay with matching receipts, stale/missing physical rows, and branch isolation. The initial UI scope is sales and customer masters. Live DEV acceptance needs the deployed API and a matching app build.


## 2026-12-06 — Cash Handling Overview UI Redesign

**Problem (from Windows/wide screenshot):**
- `_buildOverviewTab` in `lib/features/cash/cash_page.dart` previously used `GridView.count(crossAxisCount: 2, childAspectRatio: 1.48)`, stretching each KPI card to ~380–500px tall on desktop/tablet screens with vast empty pastel space and clipping the remaining KPIs and activity below the fold.
- `Cash In / Out` used `cs.primary` (red in the crimson theme), coloring positive `Cash In` totals red.
- `Recent Drawer Movements` rendered only `fin_cash_entries`, omitting confirmed POS cash bills (`data.payments`) that were already included in `totalCashInPaise`.

**Changes:**
- `lib/features/cash/cash_page.dart`:
  - Replaced `_buildOverviewTab` and `_kpiTile` with a responsive `LayoutBuilder` layout (`isWide >= 680`, `isSplit >= 900`) preserving all 38 `CashFunctionKeys` gates.
  - Added a compact Shift & Register Hero card showing `activeDrawerName`, shift/frozen/closed badge, branch/cashier/open timestamp, and inline actions (`Open Register`, `Cash Book`, `Cash In`, `Record Payment`, `Transfer`, `Close Shift`).
  - Changed the KPI grid to fixed-height cards (`mainAxisExtent: 118`, 2–5 responsive columns) with crisp surface styling, semantic emerald green styling for `Cash In / Out`, and ValueKeys (`cash-kpi-<id>`).
  - Added unified `Recent Cash Activity` merging `data.entries` and confirmed POS cash `data.payments` sorted descending by timestamp (`POS Cash Sale` + tap-to-inspect source links), paired alongside `Cash Flow Breakdown` and `Cash Workspaces` quick-jump chips in a 2-column split on wide screens.
- `test/cash_module_test.dart`: Added `testWidgets` layout & POS cash sale activity test verifying zero exceptions at `1280×800` and `390×844` and KPI height `<= 130`.

**Verification:**
- `flutter analyze --no-fatal-infos --no-fatal-warnings lib/features/cash/cash_page.dart test/cash_module_test.dart`: **No issues found**.
- `flutter test test/cash_module_test.dart`: **4/4 passed**.

## 2026-12-06 — Synchronous R2 Publish (`rclone`) & 1-Minute App Update Poll

**Root Cause of Unseen `1.2.1+6` Build on R2 & Emulators:**
- `Build_Android_R2.ps1` copied `kallah-pos-v1.2.1-b6.apk` (`130,782,527` bytes) and `latest.json` onto the `R:` drive mount (`rclone mount --vfs-cache-mode writes --vfs-write-back 5s`) at `19:56:24–19:56:28`. At `19:56:30` (before the 5s write-back flushed to Cloudflare R2), the `rclone` mount stopped (`R:: Unmounted rclone mount`), leaving Cloudflare R2 `r2:kallah-dev/app-updates/kallah-pos/android/latest.json` stuck at `1.2` (build `5`).
- Mounted VFS write-back can also upload tiny `latest.json` before a ~125 MB APK finishes uploading, creating a `404 UPDATE_FILE_NOT_FOUND` window.
- Additionally, `SystemSyncEngine` previously refreshed `/api/v1/app-updates/latest` only on startup, hourly (`SystemSyncEngine.interval`), or manual `Sync`.

**Changes:**
- Uploaded the built `kallah-pos-v1.2.1-b6.apk` (`130,782,527` bytes) first and `latest.json` (`1.2.1` build `6`) second synchronously to `r2:kallah-dev/app-updates/kallah-pos/android/`.
- `.ai/Scripts/Build_Android_R2.ps1` & `.ai/Scripts/Build_Windows_R2.ps1`: Switched to synchronous `rclone.exe` reads/uploads (`cat`, `copyto` artifact first -> remote size verification via `rclone lsf` -> `copyto latest.json` second) with mounted-drive `Copy-Item` fallback when `rclone.exe` is absent; removed mandatory `R:` mount preflight when `rclone.exe` is present.
- `lib/core/common/sync/system_sync/system_sync_engine.dart`: Added `checkAppUpdateNow()` to refresh `/api/v1/app-updates/latest` and emit updated notices immediately if the `r2-app-update:` entry changes.
- `lib/core/common/controlling/controlling_engine.dart`: Called `_system.checkAppUpdateNow()` at the start of `_startMediaSync()` (~1-minute cadence).

**Verification:**
- Triggered `Sync` on both `emulator-5554` and `emulator-5556` (keeping active sessions): both immediately displayed `App Update Available · v1.2.1` / `KALLAH POS 1.2.1 (build 6)` with `Update`.
- PowerShell AST parser (`Parser::ParseFile`) passed with 0 errors on `Build_Android_R2.ps1` and `Build_Windows_R2.ps1`.
- `flutter analyze --no-fatal-infos --no-fatal-warnings lib/core/common/sync/system_sync/system_sync_engine.dart lib/core/common/controlling/controlling_engine.dart`: exited 0 (0 errors, 0 warnings, 7 pre-existing info notices).
- `flutter test test/sqlite_system_sync_test.dart`: **45/45 passed**.

## 2026-12-06 — R2 Auto-Bump +0.01 & DEV Update Notification Root Cause

**Root Cause of Missing Update Notification on DEV Emulators:**
- `R:\kallah-dev\app-updates\kallah-pos\android\latest.json` was published at `"version": "1.2", "version_code": 5`, while `emulator-5554` and `emulator-5556` already had `versionName=1.2.0`, `versionCode=5` installed (`9ed1c707` had `versionCode=4`).
- `SystemSyncEngine` (`lib/core/common/sync/system_sync/system_sync_engine.dart`) triggers the update banner only when `_installedBuildNumber < targetCode` (`5 < 5` is false). Because `Build_Android_R2.ps1` only bumped when `pubVerKey <= r2VerKey` or `buildNumber <= r2Build` (and bumped by `+0.1`), publishing when `pubspec.yaml` (`1.2.0+5`) was already ahead of R2 (`1.1.0+4`) reused `b5` instead of bumping.

**Changes:**
- `.ai/Scripts/Build_Android_R2.ps1` & `.ai/Scripts/Build_Windows_R2.ps1`:
  - Changed auto-bump on `-PublishToR2` (unless `-NoAutoBump`) to **always** increment by `+0.01` (`(major*100)+(minor*10)+patch + 1`, e.g. `1.2.0 -> 1.2.1 -> ... -> 1.2.9 -> 1.3.0`) and `version_code + 1` from `max(pubspec.yaml, R2 latest.json)`.
  - Preserved full 3-part `$displayVersion` (`1.2.1`, `1.3.0`) instead of stripping `.0`.
- Confirmed SQLite schema upgrades (`lib/core/database/app_database.dart` uses `DatabaseTables.version` and `MigrationManager.upgrade`) are completely independent of `pubspec.yaml` app version, so `+0.01` app bumps will never disrupt SQLite migrations.

**Verification:**
- PowerShell AST parser passed with 0 errors on both `Build_Android_R2.ps1` and `Build_Windows_R2.ps1`.
- Restored `pubspec.yaml` to `1.2.0+5` so the next `android-publish.bat` DEV run bumps cleanly to `1.2.1+6` (`version_code: 6 > 5`).

## 2026-12-06 — Hide Help (?) Icon & Open Test Page on About Long-Press

**Problem & Request:**
- The top AppBar previously displayed a `?` (`help-button`, `Icons.help_outline`) icon that opened `KALLAH Help` with a button to launch the UI Templates Test Page (`_openTest()`).
- User requested hiding the `?` button and opening the Test Page via long-pressing `About KALLAH POS` (`menu-about`), while preserving normal tap on `About KALLAH POS` (`_showAbout`).

**Changes:**
- `lib/app.dart`:
  - Removed the AppBar `IconButton` (`help-button` / `Icons.help_outline`) and unused `_showHelp()` dialog.
  - Added `onLongPress` to all three `menu-about` (`About KALLAH POS`) entries (expanded desktop sidebar, collapsed desktop sidebar, and mobile drawer — closing the drawer first on mobile) to call `unawaited(_openTest())`, while keeping `onTap` bound to `_showAbout`.
- `test/widget_test.dart`: Updated `Header notifications open the animated right drawer and Help opens Test Page` to assert `help-button` is absent (`findsNothing`) and long-pressing `menu-about` opens `'KALLAH UI Templates · Test'`.

**Verification:**
- `flutter analyze --no-fatal-infos --no-fatal-warnings lib/app.dart test/widget_test.dart`: exited 0 (0 errors, 3 pre-existing info/warnings in `lib/app.dart`).
- `flutter test test/widget_test.dart` was run and showed pre-existing failures/hangs in unrelated tests (`hub-dashboard`, `hub-more`, `open-drawer` missing in `KallahApp.testing()`), so UI behavior should be visually verified on device/emulator.

## 2026-12-06 — R2 Publish Scripts Environment Selector (DEV / TST / PRD)

**Problem & Request:**
- Double-clicking `.ai/Scripts/android-publish.bat` or `.ai/Scripts/windows-publish.bat` previously hard-coded `-Environment prd` (`R:\app-updates\kallah-pos\...`). The mounted `KALLAH R2 (R:)` drive exposes separate bucket directories: `R:\kallah` (PRD), `R:\kallah-tst` (TST), and `R:\kallah-dev` (DEV).
- `Build_Android_R2.ps1` also had a corrupted duplicate tail (lines 568–1088) and truncated regex on line 50, and both `Build_Android_R2.ps1` and `Build_Windows_R2.ps1` blocked mounted-directory publishing for `dev`/`tst` in favor of `rclone`. Additionally, `Build_Windows_R2.ps1` lacked the pinned `dev`/`tst` Ed25519 public key fallback.

**Changes:**
- `.ai/Scripts/android-publish.bat` & `.ai/Scripts/windows-publish.bat`: Added interactive `choice` prompt (`[1] DEV`, `[2] TST`, `[3] PRD`, `[0] Cancel`) routing directly to:
  - DEV: `R:\kallah-dev\app-updates\kallah-pos\<android|windows>`
  - TST: `R:\kallah-tst\app-updates\kallah-pos\<android|windows>`
  - PRD: `R:\kallah\app-updates\kallah-pos\<android|windows>`
- `.ai/Scripts/Build_Android_R2.ps1`: Fixed line 50 syntax and removed duplicated tail (lines 568–1088); defaulted `$R2AndroidDir` to `R:\$r2Bucket\app-updates\kallah-pos\android`; enabled direct mounted R2 drive publishing with SHA-256 verification for `dev`, `tst`, and `prd`.
- `.ai/Scripts/Build_Windows_R2.ps1`: Defaulted `$R2WindowsDir` to `R:\$r2Bucket\app-updates\kallah-pos\windows`; added pinned `dev`/`tst` Ed25519 public key fallback matching `sync_policy.dart`; enabled direct mounted R2 drive publishing with SHA-256 verification for `dev`, `tst`, and `prd`.

**Verification:**
- PowerShell AST parser (`[System.Management.Automation.Language.Parser]::ParseFile`) passed with 0 errors on both `Build_Android_R2.ps1` and `Build_Windows_R2.ps1`.
- Verified `R:\kallah`, `R:\kallah-dev`, and `R:\kallah-tst` exist on the mounted drive, and verified the `0` (Cancel) menu path on both `.bat` files. Full release build/publish was not run (source-only script update).

## 2026-12-06 — Full LOCAL DEV Sync Audit & P0–P3 End-to-End Implementation (Option A + Complete P3)

**Problem & Root Causes:**
1. **LOCAL DEV v2 Transport Origin Block (P0):** `BackendTransport._exchange` compared `uri.origin != base.origin` (`https://192.168.1.4:8443` vs `https://local-dev.kallah.invalid`), blocking 100% of v2 sync endpoints locally with `StateError('Invalid authenticated exchange')`.
2. **LOCAL DEV Signed Write Lease Verification (P0):** `SignedEnvelopeVerifier.forEnvironment` only knew hosted DEV/TST Ed25519 keys, causing `SystemSyncEngine` to reject local DEV's distinct lease signing key (`KALLAH_LOCAL_DEV_LEASE_PUBLIC_KEY_HEX`) and disabling local Data Import / business writes. Explicit `'prd'` also previously fell back to the DEV key.
3. **Offline Restart `syn_queue` Backfill Deadlock (P1):** `syncBackfillSql` re-enqueued local business rows that were already tracked in `syn_replica_commands` or `syn_replica_identity` upon cold restart.
4. **Extended 12-Module v2 Sync & Replay Gaps (P2/P3):** Extended domains (`order_document`, `purchase_document`, `return_document`, `expense_entry`, `staff_hr`, `branch_ops`, `asset_ops`, `report_def`, `supplier_catalog`, `crm_engagement`, plus non-`upsert` actions on `customer`/`supplier`/`crm_group`) lacked canonical graph capture, complete table/step/source registrations, `'credit'` page alias, `scanned_through` checkpoint advancement, `saveOrder` edit UID preservation, deterministic `branch_item_uid`, chunked sales history import, legacy customer/supplier v2 import routing, offline `branch_settings` enqueueing, `VoiceModelStore.pullLatestFromR2()`, and numeric-or-`system:user:<tid>:<uid>` user resolution (`resolveUser`) during peer graph replay.

**Affected Files (POS `v1.0.1`):**
- `lib/core/config/app_environment.dart`: Added `AppEnvironment.transportBase(Uri base)` and reused it in `endpoint(...)`.
- `lib/core/common/sync/infrastructure/infrastructure_engine.dart`: Validated `uri.origin != AppEnvironment.transportBase(base).origin`.
- `lib/core/common/sync/sync_policy.dart`: Added debug-only `KALLAH_LOCAL_DEV_LEASE_PUBLIC_KEY_HEX` support when `KALLAH_LOCAL_DEV_URL` is set; removed DEV-key fallback for explicit `'prd'`.
- `lib/core/database/database_tables.dart`: Hardened `syncBackfillSql` to skip rows already owned by `syn_replica_commands` or `syn_replica_identity`.
- `lib/core/common/sync/business_transaction/business_transaction_engine.dart`: Added `'credit'` page alias and aligned `'returns'` domains; added `lastScannedThrough` checkpoint tracking; generalized `_FinancialWriteCapture` (`_alwaysCapturedGraphDomains`) for all 12 extended module domains; delegated `CustomerDomainAdapter` `canonical_graph` payloads; registered all missing tables/step kinds/source kinds in `ModuleDomainAdapter`; updated `resolveUser` to match both `u.user_uid` (`system:user:<tid>:<id>`) and numeric `u.user_id` within the active branch/tenant.
- `lib/features/orders/orders_service.dart`: Preserved existing `sale_uid` on order edit.
- `lib/features/inventory/inventory_service.dart`: Deterministic `branch_item_uid` (`bi-<sha256_32hex>`).
- `lib/features/sales/sales_service.dart`: Chunked `importHistory` into batches of max 25 bills per command.
- `lib/features/administration/data_import_service.dart`: Exact formula column in rejection message; routed legacy Customers/Suppliers imports through v2 `syn_replica_commands`; added offline `_enqueueOfflineBranchSetting`.
- `lib/core/common/voice_model/voice_model_store.dart` & `lib/core/common/controlling/controlling_engine.dart`: Added best-effort `VoiceModelStore.pullLatestFromR2()` on media sync start.

**Cross-Project Dependencies:**
- Paired with API `Dev_v01` (`app/modules/sync/business/module_graphs.py`, `app/modules/sync/service.py`, `app/modules/sync/business/customers.py`, `app/modules/media_sync/service.py`, `app/modules/voice_models/service.py`, `app/modules/devices/service.py`, `app/modules/platform_admin/*`) and Admin `Dev_v01` (`branch_permissions_page.dart`, `permissions_page.dart`, `entity_schema.dart`).

**Verification Actually Run (LOCAL DEV ONLY):**
- `flutter analyze` on all 12 modified files: **0 errors, 0 warnings**.
- `flutter test` across 18 module & sync test suites (including post-fix `cash_module_test.dart` + `sqlite_system_sync_test.dart`): **143/143 passed** (48/48 re-verified after final `resolveUser` edit).
- Built x64 debug APK (`KALLAH_LOCAL_DEV_URL`, `KALLAH_LOCAL_DEV_CA_B64`, `KALLAH_LOCAL_DEV_LEASE_PUBLIC_KEY_HEX`) and installed in-place (`adb install -r -t`) on both `emulator-5554` (Owner, `b82cb465...`) and `emulator-5556` (Employee, `7ed16de1...`) preserving existing activations and SQLCipher DBs.
- **Live End-to-End LOCAL DEV Emulator + MariaDB (`192.168.1.13:3306/dnatechy_kallah`) + R2 (`kallah-dev/local-dev/`) Verification:**
  - Created cleaned copy `KALLAH_Customer_Onboarding_121_Products_CLEAN.xlsx` (cleared 21 external `MATCH(...)` formulas in `03_CATEGORIES_UNITS!D2:D22`; original file SHA256 unchanged).
  - Imported via Owner `Administration → Data Management → Import`: 265 new records (5 units, 16 categories, 122 products, 122 branch prices; 15 DEMO rows skipped; 0 errors) → pushed to MariaDB (`replica_head_seq: 265`, 0 conflicts/rejects) → automatically pulled on Employee (`122 stocked`, `applied_seq: 265`).
  - Re-validated clean workbook on Owner: `0 new / 265 updates` (duplicate prevention verified).
  - Edited `BADAM MILK` price (`₹25 → ₹26`), cost (`₹15`), opening stock (`+50 CUP`), and uploaded product photo on Owner → verified R2 `local-dev/tenants/K3F1A2-B3F/media/manifest.json` & `badam_milk_30f84aae.png`, MariaDB `inv_stock_movements: 1`, and live display of ₹26.00 / 50 CUP / synced photo on Employee.
  - Offline recovery: Enabled airplane mode on Employee, posted Cash Bill #1 (`2 × BADAM MILK = ₹52.00`), force-stopped and cold-restarted app while offline (zero crash, zero phantom `syn_queue` backfill), re-enabled network → automatic push (`sales_document` seq 270, `fin_payments: 1`, `inv_stock_movements: 2`) and visible in Owner Cash Book (`₹52.00`).
  - Live CRUD & auto-recovery: Created & soft-deleted `KarthikTest` customer (caught & fixed MariaDB `char(36)` `client_record_id` overflow; auto-retried to `APPLIED` seq 271 & 272; Employee synced create and removed on archive); created `KPSFlourMill` supplier (`APPLIED` seq 273); created `MilkSupply` expense via `canonical_graph` v1 (`APPLIED` seq 274, `fin_expenses: 1`); opened Cash Register shift (`₹2000` float; caught & fixed `system:user:<tid>:<uid>` actor check; auto-retried to `APPLIED` seq 275, `fin_cash_sessions: 1`). Final Owner Sync Attention: `Queue pending: 0`, `Failed: 0`, `Replica commands pending: 0`, `Conflicts: 0`; MariaDB: `275/275 APPLIED`, `0 non-applied`.

**Remaining Work / Deployment Boundary:**
- LOCAL DEV implementation and dual-emulator verification are complete. Hosting DEV deployment, TST promotion, PRD promotion, and live hosted device acceptance remain pending explicit owner approval.

## 2026-12-06 — Separate LOCAL DEV activation identity

Local MariaDB is no longer the hosted DEV database. The debug transport requires stable local identity https://local-dev.kallah.invalid/dev, returned by the local API and persisted in activation, mapped to the configured private HTTPS address. LD format/header remain unchanged. Hosted sessions cannot be used in local mode; local sessions cannot be used in hosted mode. Use fresh emulator app data or separate AVDs, never clear a business device to switch environment. Do not copy SQLite queues, secrets or records between environments. Hosting routes unchanged. Source regression updated; device sync acceptance pending.

## 2026-12-06 — Local DEV API transport (owner approved)

Debug builds may set KALLAH_LOCAL_DEV_URL=https://<private IPv4>:8443/dev and KALLAH_LOCAL_DEV_CA_B64 to a trusted local HTTPS CA. AppEnvironment keeps the canonical hosted activation/session identity, maps only canonical DEV requests to the local transport at endpoint creation, rejects non-DEV in local mode, and locks profile/release endpoint origins to api.kallah.in. No certificate validation bypass. Switching back requires restarting with the hosting debug build (omit the local defines); do not reset SQLite or activation. Existing legacy/unmarked activation is not supported in local mode; use an LD test device. Real local DEV API, remote MySQL TLS, Flutter execution and device sync acceptance are pending. No hosting deploy or database changes.

# KALLAH POS — Project Context & Decisions

## 2026-12-05 — Integration test recovery and mobile acceptance

Baseline POS cf00cdd, Admin 3632518. Reuse the existing test/sqlite_system_sync_test.dart activation fixture: the former assertion expected a direct DEV activation URL, but cf00cdd intentionally sends fresh LD/LT activation through the common gateway. The revised mock covers both prefixes, mismatched returned environment and canonical URL rejection, persistence/offline restore, same-environment reactivation through the saved mount, refusal to switch without reset, invalid saved URL and traversal rejection. LP mapping is a pure local assertion; no PRD request. No production Dart, dependency, SQLite schema, folder or sync policy change.

Admin companion recovery e1fed62 updates five existing Flutter regression files and project documentation; CI run 47504325218 started (result pending at POS documentation time). DEV/TST Admin hosting requires separately scoped enable flags, distinct valid Admin secrets, schema v5 and enrolled trusted phone. The PRD release hold remains in force; Publish must remain untouched.

Verification: GitHub source checked; this environment has no Flutter/Dart SDK and POS has no push workflow for cf00cdd. Run locally from the authorized POS checkout after fast-forward pull:
- flutter pub get
- flutter analyze --no-fatal-infos
- flutter test test/sqlite_system_sync_test.dart

Then use disposable DEV/TST devices only. Verify clean LD/LT common activation, saved base, correct environment-specific offline lease verification, restart without network, offline sale queue and reconnect push/ACK/replay, same-branch second-device pull, no cross-branch or cross-environment access. In the selected Admin environment, use enrolled-phone signed approvals to turn module/submodule/function/role grants off and on; POS must update local SQLite visibility and block denied operations, including offline. Do not reset existing operational data, enable PRD, modify Publish, or claim manual acceptance without evidence. No APK build, live configuration or device verification performed here.


## 2026-12-05 — Common activation and direct session routes

Fresh LD, LT and LP licenses activate through the common API by default. A build configured for the exact matching mount can also activate directly. The POS verifies the returned environment and canonical /dev, /tst or /prd URL before binding the session. Existing LC, unmarked and historical root routes retain their previous database selection. The activation screen accepts the production prefix. Offline restore uses the protected session. The API gateway and child Passenger mounts must be deployed before using a new build.

## 2026-12-04 – Environment-bound POS source

License prefixes `LD` and `LT` select the approved DEV and TST API URLs.
Activation verifies the server identity before saving its route with the
session in protected storage. Old unmarked licenses continue through the
legacy endpoint, and existing activation records retain their legacy DB
header. Changing environments requires the confirmed fresh setup flow,
which archives the old DB, media and voice files.

System Sync, v2 business and infrastructure exchange, media and voice use
the authenticated session route. DEV/TST updates require a device session
and matching platform and environment release metadata. Signed offline
leases use the corresponding embedded public key. Android and Windows
build scripts preserve the production installer paths and support separate
DEV/TST buckets. No SQLite schema change or hosting rollout is part of
this source update. Run the hosting and real-device checks before promotion.

**Repository:** https://github.com/mani-baskar/App_Kallah_POS
**Working branch:** `v1.0.1` ONLY
**Updated:** 2026-11-18
**Companion rules:** [AGENT_RULES.md](./AGENT_RULES.md)

## 1. Why this project is a clean restart

The user previously developed a different KALLAH app under `Dev_v01`. Despite substantial development, it did not match expectations. Too many files and poorly localized logic made it hard to locate and debug issues. This project deliberately starts with a small, understandable codebase.

**Main goal:** One maintainable Flutter/Dart POS application targeting Android mobile and Windows desktop, with offline/local-first behavior. Do not migrate the old project or reproduce all its features by default.

**Development principles:** reuse existing code first; minimal files; clear ownership; easy debugging; no unnecessary layers or copied components; common theme; strictly approval-controlled structure.

## 2. Approved high-level architecture (proposal implemented as empty skeleton)

```text
App_Kallah_POS/
├── .ai/
│   ├── AGENT_RULES.md             # Strict shared agent rules
│   └── PROJECT_CONTEXT.md         # Decisions and handoff (this document)
├── android/
│   └── .gitkeep
├── windows/
│   └── .gitkeep
├── assets/
│   └── .gitkeep
├── lib/
│   ├── main.dart                  # Entry point
│   ├── app.dart                   # App setup and navigation
│   ├── core/
│   │   ├── theme/
│   │   │   └── .gitkeep           # One shared theme system
│   │   ├── widgets/
│   │   │   └── .gitkeep           # Reusable UI pieces
│   │   └── database/
│   │       ├── app_database.dart  # Single SQLite manager
│   │       └── database_tables.dart # CREATE TABLE / indexes
│   └── features/
│       ├── home/.gitkeep
│       ├── sales/.gitkeep
│       ├── inventory/.gitkeep
│       ├── people/.gitkeep
│       └── more/.gitkeep
├── test/
│   └── .gitkeep
├── pubspec.yaml
└── README.md                      # Existing file
```

Folders with `.gitkeep` are intentional placeholders. They are not functioning modules. `main.dart`, `app.dart`, both database Dart files and `pubspec.yaml` were created empty on request. `android/` and `windows/` are not yet populated by Flutter-generated native project files.

## 3. What each major location owns

| Location | Responsibility | Boundary |
| --- | --- | --- |
| `lib/main.dart` | App entry point | No business logic |
| `lib/app.dart` | Top-level Flutter app/navigation | Reuse shared theme/widgets |
| `lib/core/theme/` | Central colors, fonts, theme definitions | No per-screen competing theme constants |
| `lib/core/widgets/` | Reusable UI | Do not duplicate widget code in features |
| `lib/core/database/app_database.dart` | SQLite open/create, version, migrations, close | Features reuse it; no separate per-screen DB managers |
| `lib/core/database/database_tables.dart` | Table/index SQL declarations | No scattered duplicate CREATE TABLE strings |
| `lib/features/home/` | Home screen and feature-specific logic | Keep focused |
| `lib/features/sales/` | Sales screen and feature-specific logic | Keep focused |
| `lib/features/inventory/` | Inventory screen and feature-specific logic | Keep focused |
| `lib/features/people/` | People screen and feature-specific logic | Keep focused |
| `lib/features/more/` | More/settings screen and feature-specific logic | Keep focused |
| `test/` | Focused tests | Add only when functionality is approved |
| `.ai/` | Approved agent instructions and project decisions | Not application runtime code |

The five feature folders follow the previously proposed simple POS navigation grouping; this **does not mean those screens have been implemented**.

## 4. Local database decision

Agreed proposal:
- Use **local SQLite**, supporting offline Android and Windows.
- Put connection and lifecycle handling in `lib/core/database/app_database.dart`.
- Put CREATE TABLE and index SQL in `lib/core/database/database_tables.dart`.
- Use one common database manager, shared by all features.
- Use OS-specific app data storage for the runtime SQLite file; do not commit a `.db` file.
- Proposed example filename: `kallah.db` (not yet finalized as implementation).

**Not yet decided or implemented:** exact tables/columns, schema version, migration policy details, Dart database package, SQLCipher/encryption choice, synchronization, backup, API/server integration, or business data models. Ask the user before making these decisions.

## 5. Current exact status

As of this documentation task:
- Working branch `v1.0.1` contains only the approved empty Flutter-oriented skeleton, existing `README.md`, and these `.ai/` documentation files.
- No Dart application logic, UI screens, database creation, SQL tables, dependencies or tests have been implemented.
- `pubspec.yaml` is empty; native platform scaffolding is placeholder-only.
- There is **no working APK, Windows executable or runnable Flutter project** yet.
- No other branch, API repository, hosting, or production environment is in scope.

## 6. Approval procedure for the next task

Before adding even one screen, package, SQL table or config file, the contributing agent must:

1. Read [AGENT_RULES.md](./AGENT_RULES.md) and this document.
2. Inspect latest `v1.0.1` state and search for reusable existing code.
3. Present **exact paths** to be created/edited, **why**, **connections/dependencies** and **verification steps** in understandable Tamil/Tanglish.
4. Wait for user approval; then implement **only** the approved paths and behavior.
5. Report actual checks, modified paths and commit after the work.

Do not silently create `services/`, `repositories/`, `controllers/`, `models/`, `providers/` or additional folder trees. New architecture is a separate proposal requiring approval.

## 7. User preferences captured so far

- Prefer a simple and readable repository over a large theoretical architecture.
- Minimize code duplication and reuse functions/widgets everywhere possible.
- Keep common UI, navigation and theme definitions centralized.
- Make bugs straightforward to trace to a particular file.
- Mobile + Windows are both intended targets.
- Local-first operation has priority over cloud features at this stage.
- Communicate change requests clearly and briefly in Tamil/Tanglish.
- Never treat a plan, empty folder or placeholder file as a completed implementation.

## 8. Change log

| Date | Decision |
| --- | --- |
| 2026-11-18 | User asked for a basic Flutter folder proposal for a fresh KALLAH POS project. |
| 2026-11-18 | Agreed on `lib/main.dart`, `lib/app.dart`, shared `core/`, five `features/` folders, `assets/`, `android/`, `windows/`, `test/` and `.ai/`. |
| 2026-11-18 | Agreed that SQLite implementation will be centered in `lib/core/database/app_database.dart` and `database_tables.dart`. |
| 2026-11-18 | User explicitly approved committing **only empty files and placeholders** to branch `v1.0.1`; committed as `d223f2e`. |
| 2026-11-18 | User requested shared agent documentation inside `.ai/` to support Antigravity; documentation only, no application code. |

**Important:** This document records agreed scope; it is not authorization to implement features without a new user approval.


## 9. Approved UI foundation — 2026-11-19

- Reference only: dnatechy/App_Kallah at Dev_v01. Never push there.
- Implemented in mani-baskar/App_Kallah_POS branch v1.0.1.
- lib/main.dart starts the UI and requests Android immersive full-screen; no SQLite startup.
- lib/app.dart owns the common header, drawer, bottom shortcuts, four themes,
  icon arrangement, confirm-and-exit action, and local UI settings persistence.
- Original Flutter counter example was replaced with a navigation-only shell.
- The 15 module config JSONs live directly in
  lib/core/database/Data Inject/Modules/. The existing
  sales & Billing.json was reused; every JSON has id, title, group, icon, order,
  and status. status=enable shows the module, disable hides it.
- The app discovers module assets through Flutter AssetManifest, not SQL tables.
  Editing bundled JSON requires rebuilding/reinstalling the app.
- Initial module screens intentionally have only placeholder content.
- Bottom navigation defaults to Home, Stock, Sales, People, More; More is fixed
  at the far right. Layout supports 2-5 customized shortcuts plus More.
- Coral Red, Sunrise Orange, Ocean Blue and Royal Purple palettes are centralized
  in lib/app.dart. Theme and icon order are stored per device using
  shared_preferences, without using SQLite.
- assets/Kallah Logo.png is a small crop from the supplied screenshot
  because the original legacy PNG could not be imported as binary.
  Replace with a high-resolution, approved original asset when available.
- business.json supplies the initial business display name in the header.
- Windows code remains cross-platform; Android immersive fullscreen is the
  only OS-level fullscreen mode configured for this task.
- Out of scope: SQL table creation, default data injection, module business logic,
  backend, auth, licensing, sales metrics and real POS operations.


## 10. Common Data Provider — approved 2026-11-19

- New folder: `lib/core/common/` with exactly two files:
  - `app_data_provider.dart`: shared read/write entry point, resource registry,
    current UI preference persistence; future adapters must preserve data shape.
  - `json_loader.dart`: centralized Flutter asset JSON decode and folder discovery.
- No `sqlite_loader.dart` file, SQLite queries, schema changes, or database
  initialization were approved in this phase.
- Current provider reads: `modules`, `business`, `dashboard`, `ui.theme`,
  and `ui.shortcuts`. Only the two UI preferences can currently be written.
- Existing preferences keys remain `kallah.ui.theme.v1` and
  `kallah.ui.shortcuts.v1` to preserve themes/navigation after upgrading.
- Existing `lib/app.dart` and `lib/features/home/dashboard_page.dart` have
  been migrated to call `AppDataProvider.shared`; they do not load JSON
  assets or access preferences directly.
- UI components must access data only through the provider for future modules.
  The separate, existing developer-only `data_inject.dart` SQLite import
  utility was not modified or activated.
- Bundled JSON assets are read-only. Writes to unsupported resources throw
  `UnsupportedError` instead of pretending to save.
- Future local SQLite/database migration: map approved tables/views to the
  same data contract via the provider; do not couple screen widgets to SQL.
- Local-first: future sales/purchase operations should save transactionally to
  local database and use separately approved background synchronization;
  remote calls must not block local UI when offline operation is permitted.


## 11. Approved Dashboard visual refresh — 2026-11-19

**User approval:** The user approved the previously displayed premium dashboard reference image and explicitly limited edits to four existing files. No folder, file, package, business logic, database or API additions were authorized.

**Modified existing files only:**
1. `lib/features/home/dashboard_page.dart` — existing provider-driven Dashboard screen: one gradient hero for the supplied Overall Sales KPI; compact responsive two-/three-/four-column KPI cards; full-width Cash drawer card; improved date picker, shaded sales trend graph and three quick summary values. Reuses the existing CustomPainter, period selection, tap/arrow chart selection and source keys.
2. `lib/app.dart` — reused shared header and existing theme selection; refined title/logo spacing and made the shared mobile bottom shortcuts a rounded, theme-aware navigation bar. Retained More, drawer, dynamic shortcuts and icon rearrangement.
3. `test/widget_test.dart` — retained prior tests, added widget assertions for highlighted/source-backed KPIs, no fabricated percentage, refresh and trend selection.
4. `.ai/PROJECT_CONTEXT.md` — this handoff note.

**Data and integrity:**
- The one source for display data remains `AppDataProvider.shared.read('dashboard')` backed by the existing `lib/core/database/Data Inject/Modules/Dashboard.json`. The JSON data was not modified.
- The mockup's sample "+12.4%" comparison is intentionally **not** displayed because no comparable prior-period source field exists. A later percentage feature would require an separately approved data contract and calculation.
- Existing Today / Last 7 Days / Last 30 Days labels, monetary values, posted-versus-saved descriptions, current-session cash drawer, and warning semantics are unchanged.
- The color palette is derived from the user's selected global Flutter theme (Coral Red, Sunrise Orange, Ocean Blue, Royal Purple); the visual concept is most closely matched when Royal Purple is selected.
- No new Flutter dependencies, SQL writes, provider migrations, route behavior or native platform changes.

**Verification boundary:** File contents and affected source contracts were checked; the execution environment has no Flutter or Dart executable, so `flutter analyze`, `flutter test` and Android/Windows builds were **not executed** during this update. Those checks remain required on a configured Flutter development machine.

**Strict next steps:** Do not create folders/files, add growth metrics, alter database schema, or change unrelated features based solely on this visual refresh. Ask for explicit file-level approval for future changes.

## 12. Dashboard KPI icon sizing — approved 2026-11-19

- User reviewed the refreshed Android Dashboard screenshot and approved making KPI card icons slightly larger, limited to existing Dashboard, widget test and this handoff document.
- `lib/features/home/dashboard_page.dart`: reused `_IconTile` with **standard icon 21 → 26 logical pixels** and **tile 38 → 46**, **Cash drawer icon 29 → 33** and **tile 54 → 60**; existing Overall Sales hero storefront icon increased **31 → 36** without changing its tile or card structure.
- `test/widget_test.dart`: added a focused mobile test for hero, UPI and Cash drawer icon sizes.
- No card grid sizing, headings, labels, KPI values, business JSON, `lib/app.dart`, theme definitions, SQLite, packages, folders or other modules changed.
- Verification: exact code replacements and test source manually reviewed. Flutter/Dart SDK absent from this execution environment; `flutter analyze`, `flutter test`, Android and Windows builds were not run. Verify on a Flutter-equipped machine before calling it device-tested.

## 13. Common header gradient — approved 2026-11-19

- User explicitly approved updating **only** `lib/app.dart`, `test/widget_test.dart`, and `.ai/PROJECT_CONTEXT.md` on `v1.0.1` so the common main-header region and the space above it use the same selected-theme gradient as the Overall Sales hero card.
- `lib/app.dart`: the existing `_workspace` AppBar now paints its full surface, including the top system/status-bar inset (`primary: true` remains default), through `flexibleSpace: DecoratedBox` with `LinearGradient(topLeft → bottomRight, [p.primary, Color.lerp(p.primary, p.secondary, 0.65)!])`. This reuses the existing `_ThemePreset.palette`, without adding another color source.
- AppBar background fallback is `p.primary`, with white foreground/title/menu/help/alert icons and white 86%-opacity business subtitle for contrast. System status bar background is transparent with light Android icons; the Layout/arrange subpage header is unchanged.
- `test/widget_test.dart`: added a focused widget test to inspect the AppBar gradient and status-bar configuration, change theme using existing More → Layout → Royal Purple flow, and check mobile/desktop viewport behavior.
- Only the common main module header appearance was changed; `lib/main.dart`, Dashboard KPI code, date range, cash values, JSON/provider data, bottom navigation, drawer behavior, theme persistence, database, API and every other file are untouched.
- **Verification:** source read/patch checks and final repository scope comparison. Flutter/Dart SDK is not available in the execution environment: widget tests, `flutter analyze`, Android and Windows builds are **not run** here. This does not establish pixel-perfect Android status-bar output; verify visually after a fresh device build.

## 14. Two-column KPI cards and taller summary cards — approved 2026-11-19

- User supplied an Android Dashboard screenshot and explicitly approved direct implementation on `v1.0.1`: standard KPI cards should show a noticeably larger icon on the left, the title and amount in the second/right column, and the small description below. The final three quick-summary cards under Sales Trend must have larger icons and more height.
- **Existing files only:** `lib/features/home/dashboard_page.dart`, `test/widget_test.dart`, `.ai/PROJECT_CONTEXT.md`. No new files, folders, packages, migrations, branch or alternate repository.
- In `DashboardPage`, reused `_KpiCard`, `_IconTile`, `_QuickSummary`, the existing `AppDataProvider.shared.read('dashboard')` contract and selected-theme colors. Standard KPI icon tile 46 → 62 logical pixels, icon glyph 26 → 35. The existing Cash drawer full-width icon tile becomes 66 (was 60) and glyph 37 (was 33) through the same icon widget; the Overall Sales hero is unchanged.
- KPI top row is now two columns: icon on the left, title and actual KPI value on the right. `FittedBox(scaleDown)` keeps long source values from overflowing at narrow mobile widths; existing small descriptions remain at the card bottom. Grid dimensions/period data are unchanged.
- The three existing bottom quick summaries (Sales Bills, Collections, Cash drawer) now use 34-pixel icons (was 21), `minHeight: 116` logical pixels, more padding/spacing and stable `dashboard-summary-*` widget keys for focused tests.
- `test/widget_test.dart` updates existing icon-size assertions and adds a mobile geometry/summary-height regression test. All previous test cases retained.
- **Verification boundary:** exact source replacements, widget keys and prior logic reviewed, with GitHub branch/changed-path check. Flutter/Dart SDK is not available in the execution environment; `flutter analyze`, `flutter test`, Android and Windows builds were **not run**. Device screenshot/layout validation is still needed.

## 15. KPI title-first three-row correction — approved 2026-11-19

- The user rejected the previous alignment because titles sat squeezed beside the enlarged icon. The approved correction is explicit: **row 1 = full-width title; row 2 = existing large icon on the left and amount on the right; row 3 = full-width small description at the card bottom**.
- Changed existing files only: `lib/features/home/dashboard_page.dart`, `test/widget_test.dart`, and `.ai/PROJECT_CONTEXT.md`; no file/folder addition, renaming or deletion.
- In `lib/features/home/dashboard_page.dart`, only existing `_KpiCard` layout changed: the title Text now appears directly under the card's Column in its own first row, the middle Row uses existing `_IconTile` and right-side `Expanded` + `FittedBox(scaleDown)` for long source values, and bottom description uses existing `Spacer` and text style.
- Existing KPI grid extent (143 logical pixels), 62-pixel normal icon tile / 35-pixel icon glyph, theme colors, icon mappings, values, JSON/provider read contract, dates and other 14 modules are unchanged.
- The Overall Sales hero card, Cash drawer full-width card, Sales Trend chart, and final three quick-summary cards (34-pixel icons; minHeight 116) remain unchanged.
- `test/widget_test.dart` revises its existing KPI layout test to verify title above both icon and amount, icon to the left of amount in the middle row, and description beneath the icon; the earlier summary-height/icon assertions remain.
- Verification: source-boundary and content checks plus GitHub changed-file scope comparison. Flutter/Dart SDK not available here: `flutter analyze`, widget tests and Android/Windows builds were **not executed**. A fresh Android screenshot should be used to confirm the visual spacing.

## 16. Build, Provider, Test & Windows/Android Environment Fixes — 2026-11-19

- **Scope & commits on `v1.0.1`:** `92c22e4`, `f74528e`, `8c21a86`, `c8ff0f4` (all approved by user).
- **Android build fixes for Windows (`D:\` FAT32 + `C:\` Pub cache):**
  - `android/gradle.properties`: Added `kotlin.incremental=false` to prevent Kotlin incremental compiler crash (`IllegalArgumentException: this and base files have different roots`) when the workspace is on `D:\` and Flutter Pub cache plugins (`shared_preferences_android`, etc.) are on `C:\`.
  - `android/app/build.gradle.kts`: Added a Windows-only `afterEvaluate` rule that routes `MergeSourceSetFolders` tasks ending in `JniLibFolders` to `%TEMP%\app_kallah_pos_jni\<taskName>` (NTFS). This fixes `java.nio.file.AccessDeniedException` on `out\x86_64` caused by FAT32 `DELETE_PENDING` when switching between 3-ABI `flutter build apk --debug` and 1-ABI `flutter run` with SQLCipher Native Assets (`libsqlcipher.so`). Final APK output remains in `build/app/outputs/flutter-apk/`.
- **Windows desktop scaffold & environment notes:**
  - Added Flutter-generated `windows/` desktop platform scaffold (`windows/`, `.metadata`, `analysis_options.yaml`) in commit `8c21a86`.
  - Because `D:\` is formatted as **FAT32** (which does not support Windows symlinks required by Flutter Windows plugins), run `flutter build windows` from an **NTFS** clone (e.g. `C:\Projects\App_Kallah_POS`), while Android development (`flutter run` / `flutter build apk --debug`) works directly from `D:\My Project\Flutter\App_Kallah_POS`.
  - Windows C++ prerequisite: `flutter_secure_storage_windows` requires **C++ ATL for latest build tools (x86 & x64)** (`atlstr.h`) installed via Visual Studio Installer.
- **Provider, Dashboard overflow, widget tests & static analysis:**
  - `lib/core/common/app_data_provider.dart`: Lazily initializes `SharedPreferencesAsync` via `_prefs` getter so JSON-only reads (`modules`, `business`, `dashboard`) do not throw `SharedPreferencesAsyncPlatform` errors.
  - `lib/core/common/json_loader.dart`: Caches the resolved `AssetManifest` object instead of a zone-bound `Future<AssetManifest>`.
  - `lib/features/home/dashboard_page.dart`: Increased KPI `GridView` `mainAxisExtent` from `143` to `156` to fix the 4px bottom `RenderFlex` overflow on 2-line mobile KPI cards.
  - `lib/app.dart`: Migrated `ReorderableListView` from deprecated `onReorder` to `onReorderItem`.
  - `test/widget_test.dart`: Clears `rootBundle` in `setUp()`, scrolls to `layout-icon-rearrange`, passes explicit `scrollable: find.byType(Scrollable).first` to dashboard `scrollUntilVisible` calls, and verifies `drawer-brand-lockup` `SizedBox(width: 8)` directly with positive rendered spacing.
  - Cleaned string interpolation and initializing-formal lints across `app.dart`, `dashboard_page.dart`, `activation_service.dart`, `app_database.dart`, `database_tables.dart`, and `data_inject.dart`. Existing filenames `lib/activation/Page.dart` and `lib/core/database/Default Data Injecting.dart` were intentionally not renamed.
- **Agent rules update:** Added the mandatory detailed commit-and-push rule (`Why` / `What changed` / `Verification` on `v1.0.1`) to `.ai/AGENT_RULES.md` (`f74528e`).
- **Verification (executed on local Flutter 3.47.9 / Dart 3.13.7 machine):**
  - `flutter test`: **12/12 passed**.
  - `flutter analyze`: **0 errors, 0 warnings** (only the 2 pre-existing `file_names` info lints).
  - Android builds verified on both `D:\My Project\Flutter\App_Kallah_POS` (3-ABI → `arm64` switch) and `C:\Projects\App_Kallah_POS`: `app-debug.apk` built cleanly.

## 17. Live Device Activation Fix & Device Verification — 2026-11-19

- **Problem observed:** Entering valid Admin-issued credentials on the Android device (`motorola edge 70 pro`) failed to activate and showed a generic Tamil error without entering the POS workspace.
- **Root causes identified against live `POST https://api.kallah.in/api/v1/devices/activate`:**
  1. **Request payload field mismatches:** `ActivationService` sent `username`, `license_key`, `device_key`, and `device_platform`, whereas the live API requires `email`, `activation_key`, `installation_key`, and `platform`.
  2. **Missing required UUID v4 fields:** The live API rejects activation requests without a valid `installation_instance_id` (and expects `activation_request_id`).
  3. **Response parsing mismatches:** Live API returns the 32-byte SQLCipher key under `sqlite_key_hex` (64-char hex) and returns `tenant_id` / `branch_id` as integers rather than strings.
  4. **Hidden server error messages:** Live API returns errors as nested JSON (`{"error":{"code":"...","message":"..."},"success":false}`), which `_serverMessage` previously ignored because it only checked top-level string fields.
  5. **Email input autocorrect:** The Username/Email `TextFormField` had autocorrect/suggestions enabled, which could alter email addresses on mobile keyboards.
- **Fixes implemented (commit `d5a27e3`, existing files only — no new files or packages):**
  - `lib/activation/activation_service.dart`:
    - Updated `POST /api/v1/devices/activate` JSON body to send `email`, `password`, `activation_key` (uppercased), `installation_key` (uppercased), `platform`, `installation_instance_id`, and `activation_request_id`.
    - Added `sqlite_key_hex` to database key extraction and added `_readId()` so both string and numeric `tenant_id` / `branch_id` values are accepted.
    - Updated `_serverMessage()` to extract nested `error.message` / `error.detail` / `error.code` so real server errors (e.g., `Device already activated`) display clearly in the UI.
  - `lib/activation/secure_device_store.dart`:
    - Added `SecureDeviceStore.generateUuidV4()` (using `dart:math` `Random.secure()`, zero extra dependencies) and `getOrCreateInstallationInstanceId()` persisted under `kallah.installation.instance_id.v1` in `FlutterSecureStorage`.
  - `lib/activation/Page.dart`:
    - Set `autocorrect: false`, `enableSuggestions: false`, and `keyboardType: TextInputType.emailAddress` on the Username/Email field.
- **End-to-end verification (2026-11-19):**
  - `flutter analyze` on all 3 modified activation files: **0 issues**.
  - Rebuilt and installed debug APK on `motorola edge 70 pro (ZD2232WCSL)`:
    - Already-used device key accurately displayed `Device already activated` from the live API.
    - Fresh user/device credentials from the Admin app **activated successfully end-to-end** and entered the KALLAH POS workspace (confirmed by user on device).
  - Security: No real emails, passwords, license keys, device keys, or tokens are stored in source control.


## 18. Dashboard Privacy Lock — approved 2026-11-19

- User approved the seven original existing files plus three additional existing Android/dependency files after the local_auth Android setup review. Only these 10 existing paths are in scope; no new files/folders, renames, moves, database changes, API changes or Windows runner edits.
- lib/app.dart:
  - Uses local_auth to invoke the operating system's authentication UI. Android uses fingerprint/face when available and retains device PIN, pattern or password fallback (biometricOnly: false).
  - Authentication is fail-closed: exceptions, rejection and cancellation keep the dashboard hidden. The plugin receives no app-stored credential; no biometric template, PIN, pattern or password is written to SQLite, preferences or secure storage.
  - App lifecycle transitions away from resumed lock an already revealed dashboard immediately. Backgrounding during the OS prompt is not retried (persistAcrossBackgrounding: false).
  - A 30-second idle timer starts only after successful authentication. Pointer activity anywhere in the workspace restarts it. Navigating away from Dashboard locks it.
- lib/features/home/dashboard_page.dart: Added the eye control beside Refresh. Default state is masked. One opaque privacy surface covers every KPI/financial value, bill/count summary and the Sales Trend chart; the hidden subtree is removed from accessibility semantics and pointer interaction. Existing provider data, calculations, period selection and card implementation are reused unchanged underneath.
- Android integration: pubspec.yaml / pubspec.lock add local_auth 3.0.2; AndroidManifest.xml declares USE_BIOMETRIC; MainActivity.kt uses FlutterFragmentActivity; both Android theme files use an AppCompat DayNight NoActionBar parent required by the plugin.
- test/widget_test.dart: Existing dashboard layout/data tests use the explicit testing-only unlocked constructor. Added coverage for default masking (including chart coverage and semantics), successful unlock, failed/cancelled auth, 30-second idle hide, touch-reset timer, and immediate lifecycle lock.
- No user biometric data or device credentials are stored by KALLAH. The Android OS owns and verifies those credentials.
- Verification boundary: source/lock/path checks were reviewed before commit. This execution environment has Git but no Flutter/Dart SDK, so flutter pub get, dart format, flutter analyze, flutter test and Android APK build are NOT RUN here. Windows runner/build was deliberately not touched or run. A Flutter-equipped Windows machine must run the recorded checks and verify on an Android device.


## 15. Secret Page OTP gate — POS-side implementation checkpoint

**User-approved behavior (2026-11-19):**
- In the More drawer, tapping the existing **KALLAH POS** brand lockup 15 consecutive times within a 4-second sequence triggers the hosting API request.
- POS does not generate, store, compare or bypass the OTP locally.
- The hosting API must create a request bound to the authenticated POS device and make it available to the enrolled Admin App.
- The Admin App displays the server-generated four-digit one-time code after the existing Admin confirmation flow.
- POS opens the OTP entry screen only after the API confirms that the request was created.
- Secret Page opens only after the hosting API returns `verified: true`.
- Wrong/expired OTP, missing internet, API failure or missing activation/session must deny access. There is no offline fallback.

**POS files changed in this checkpoint:**
- `lib/app.dart` — exact More drawer KALLAH POS tap target, 15-tap counter, request trigger and navigation.
- `lib/activation/activation_service.dart` — authenticated request/verify calls and access-token refresh using the existing auth refresh endpoint.
- `lib/activation/secure_device_store.dart` — persist server `device_id` and access-token expiry with the existing protected activation record; older records attempt authenticated device-status recovery.
- `lib/Secret Page/secret_page.dart` — OTP entry, expiry countdown, fail-closed verification and verified destination page.
- `test/widget_test.dart` — 15-tap, successful OTP, and wrong/offline OTP widget tests.

**Required API contract for the companion backend work:**
- `POST /api/v1/devices/secret-access/request` — authenticated POS bearer session; create a device-bound pending request and return `request_id`, `status: "pending"`, and `expires_at`. The OTP itself must never be returned to POS.
- `POST /api/v1/devices/secret-access/verify` — authenticated POS bearer session; accept `request_id` and four-digit `code`; atomically enforce request/device binding, expiry, attempt limit and one-time use; return `verified: true` only on success.
- The API must reuse the existing platform-admin OTP challenge/phone-confirmation security pattern and make the pending POS request visible to the existing foreground Admin App polling flow. Store only a protected OTP verifier, not plaintext.
- Existing `POST /api/v1/auth/refresh` and `GET /api/v1/devices/status` are reused to maintain the POS device session.

**Integration boundary:** This checkpoint changes only `mani-baskar/App_Kallah_POS`, branch `v1.0.1`. The API and Admin repositories were not modified. Therefore the two Secret Access endpoints and Admin App pending-request UI must be implemented in their own approved repositories before end-to-end OTP access can work. Until then, missing endpoints fail closed and do not open the page.

**Verification:** Focused widget tests were added. Flutter/Dart executables are not available in the current editing environment, so `flutter analyze`, `flutter test`, Android build and Windows build were not run. No live API integration or device test is claimed.

 
## 19. Secret DB Console — owner-approved 2026-11-19

**Source of truth:** App_Kallah_POS / `v1.0.1`. This feature is accessible exclusively after the existing backend-confirmed Admin OTP from More → 15 KALLAH POS taps. It never bypasses network/OTP verification and does not store a second SQLCipher key.

**Approved source paths:**
- `lib/Secret Page/secret_page.dart` — preserves 4-digit server OTP gate; injects the activated AppDatabase into the verified-only console.
- `lib/Secret Page/secret_db_dashboard_tab.dart` (NEW) — dashboard, 4 navigation tabs, 30-second idle timeout, 3 Back presses within 5 seconds, background auto-exit and in-memory session revocation. Exit navigates to root Dashboard.
- `lib/Secret Page/secret_db_service.dart` (NEW) — schema/table introspection, counts, search/paged reads and guarded transactional inserts/updates/soft-deletes; reuses the existing AppDatabase SQLCipher connection. Mutations write a local, device-attributed `sys_audit_events` row in the same database transaction.
- `lib/Secret Page/secret_db_tables_tab.dart` (NEW) — SQLite table selector, row search/pagination, Add/Edit and guarded Delete.
- `lib/Secret Page/secret_db_editor_tab.dart` (NEW) — dynamic schema-based editor; PKs, stable UIDs and sync/version fields protected from update.
- `lib/Secret Page/secret_db_export_service.dart` (NEW) — streaming CSV and ZIP32 export, one CSV per table, no SQLCipher key or .db copy.
- `lib/Secret Page/secret_db_export_tab.dart` (NEW) — selected CSV, all-tables ZIP, explicit unencrypted export warning, save to OS Downloads when platform permits.
- `lib/app.dart` — passes the *already activated* AppDatabase into the verified-only Secret Console, revokes access on exit and selects the POS Dashboard.
- `test/secret_db_service_test.dart` (NEW) — SQLCipher + table discovery, master CRUD, optimistic row version, atomic audit, soft deletion, CSV/ZIP and expired-session checks.

**Integrity boundary:** All 25 application tables can be read/exported. Protected finance/stock-ledger/audit/auth/system tables are **read-only** in the generic editor. Only approved master/config tables (`mst_categories`, `mst_units`, `mst_items`, `mst_branch_items`, `mst_parties`, `biz_resources`, `app_settings`, `app_modules`, `app_features`) permit direct edits. SQL hard-delete is disallowed by existing schema triggers; the editor instead updates `deleted_at_ms` in a transaction and the existing dirty trigger updates `sync_status` and `row_version`. Stale row versions reject overwrites. No schema, migrations, database keys, packages, API/Admin code or Windows native runner were changed.

**Downloads caveat:** `path_provider.getDownloadsDirectory()` is reused (already installed). Modern Android scoped storage can restrict writing to public Downloads even when a directory is returned. The app must show an error rather than pretending a file downloaded. Reliable public Android Downloads/Save As requires separate approval for Android native MediaStore/SAF bridge or a new supported export package; not included in this approved file list.

**Verification:** Source-level inspection of the current branch and exact path/AST-like checks. Flutter/Dart SDK not available in this execution environment; `dart format`, `flutter analyze`, `flutter test`, Android and Windows builds and physical device CSV/ZIP verification are **NOT RUN**. This checkpoint must not be marked device-accepted before those checks.


## 20. Two-second local-first queue sync — client implementation, 2026-11-19

**Owner decision:** No WebSocket now. Every two seconds while the POS app is in the foreground, one non-overlapping Dart worker independently checks PUSH and PULL. Billing never awaits network. Existing 25 encrypted SQLite tables stay under one AppDatabase manager.

**Local schema v3:** Exactly one new local table, `syn_queue`, with 10 columns: `id`, `event_uid`, `direction` (PUSH/PULL), `table_name`, `record_uid`, `changes_json`, `device_uid`, `branch_uid`, `created_at`, and `status`. Includes indexes, v2→v3 migration and trigger-based auto-capture for INSERT/UPDATE/soft-delete on 24 synced business tables. `sys_audit_events` stays local only. Migration backfills existing dirty rows into the queue; verified device/branch identity is used in generated trigger values. PULL application is atomic and guarded against generating another PUSH.

**Files:** `lib/core/database/database_tables.dart`, `lib/core/database/app_database.dart`, `lib/core/common/sync_engine.dart` (only new Dart file), `lib/activation/activation_service.dart`, `lib/app.dart`, and `test/widget_test.dart`. No new folders or packages. Existing secure device storage and common data provider are reused without modification because device ID and local-first read interfaces already exist.

**Client-facing API contract for future hosting work:**
- POST `/api/v1/sync/push`: idempotent by `event_uid`, scoped to verified tenant/branch/device. Respond with same `event_uid` and `status: APPLIED` only after a durable, conflict-checked business transaction. RECEIVED is not sufficient to mark a local row SYNCED.
- GET `/api/v1/sync/pull?after=N&limit=50`: returns ordered `events` with `server_sequence`, event/record/table/device/branch UIDs and `changes`; outbound events carry `ref_uids` for cross-device foreign-key translation, and inbound events require `ref_uids` mapped to local integer IDs. Never reuse another device's numeric FK IDs.
- If hosting returns HTTP 404/501, the app retains local events and suspends unsupported endpoint requests until sync restart, rather than hammering shared hosting.
- Pushes are one-by-one in FIFO order; push and pull network calls can run concurrently, with SQLite transactions serialized. Conflicting local/remote updates are retained, never silently overwritten.

**Important limits:** This repository contains only Flutter code; hosting queue, Python worker and these API endpoints have NOT been implemented or deployed. Cross-device working sync is therefore NOT yet verified or usable in production. Sales/Purchase screens are not yet connected to real billing transactions through AppDataProvider; a future user-approved business module must preserve main-table + queue atomicity and cross-table bill grouping. Stock 10 vs concurrent offline sales 12 requires server-side validation/stock policy. Two-second timer operates while app is running/foreground, not as a guaranteed background OS service. Windows runtime and Android device validation remain pending.

**Verification:** Added a source-level SQLCipher queue/PULL/ACK/duplicate test in `test/widget_test.dart`. Flutter SDK unavailable in the current execution container; formatter, analyzer, widget tests, mobile and Windows builds remain **NOT RUN**. Do not claim end-to-end sync until backend API and actual device tests pass.

**Delivery contract:** Hosting PULL responses must exclude events originating from the requesting device; otherwise the local PUSH event UID deduplicates the event but does not advance its PULL cursor. Remote stock validation, group-atomic bill application and per-branch ordering are hosting prerequisites.


## 21. Secret DB Console — approved UI polish from visual mockup (2026-11-20)

- **Scope:** `mani-baskar/App_Kallah_POS`, branch `v1.0.1`; three existing Secret DB Console UI files plus this project-context document. No new files/folders/packages/SQL migrations or changes to API/Admin.
- `lib/Secret Page/secret_db_dashboard_tab.dart`: compact KALLAH POS/Secret DB Console title and subtitle, primary-color outlined 30-second countdown, pale status hint, coordinated four-tab bottom navigation with selected-color pill, refreshed dashboard title, two-by-two compact metric cards, themed action buttons and a grouped/outlined list of tables with small count badges.
- `lib/Secret Page/secret_db_tables_tab.dart`: themed Table Explorer heading, rounded table selector and search field, compact result count and Add action, a meaningful empty-state illustration with conditional Add Record button, and visually unified record cards. Read-only tables never display a write button. Existing search, pagination, editor navigation, soft-delete confirmation and service calls are unchanged.
- `lib/Secret Page/secret_db_export_tab.dart`: themed Export & Insights heading, rounded table selector, full-width CSV/ZIP actions, a friendly no-export empty state, styled exported-file history and a concise platform storage warning. File handling, warning confirmation, scoped-storage failure message and exporter service remain unchanged.
- The design reuses `Theme.of(context).colorScheme` so the selected KALLAH theme drives accent colors; it does not hardcode a new palette, add image assets, or replace a functional screen with a static image.
- **Preserved:** server-verified OTP entry; existing encrypted `AppDatabase`; 30-second idle auto-close; three Back presses; activity/lifecycle revocation; database table schema, CRUD, ZIP/CSV logic, permissions and local-first sync.
- **Verification:** source-level compile-risk and wiring checks only; `dart format`, `flutter analyze`, `flutter test`, Android and Windows builds have not run in this editing environment, which has no Flutter/Dart executable. Validate visual sizes and data behavior with a real device build before marking accepted.


## 22. Secret DB Console — Android public Downloads export (2026-11-20)

**Goal:** CSV/ZIP files exported from the OTP-gated Secret DB Console must be visible in the device's public Files → Downloads folder, not in the application's private data/download directory.

**Modified files only:**
- `lib/Secret Page/secret_db_export_tab.dart`: keep generating the CSV/ZIP using the approved existing exporter in temporary app storage, then send the finished file path + safe filename to the Android native MethodChannel `kallah/secret_db_exports`. Treat success as a publicly saved file only after the native API returns a `content://` URI. Show `Downloads/<filename>` in the UI. On Windows, retain `path_provider.getDownloadsDirectory()`. The temporary plaintext export is deleted in the existing finally clause. Do not silently fallback to app-private storage.
- `android/app/src/main/kotlin/com/example/app_kallah_pos/MainActivity.kt`: add MethodChannel `saveToPublicDownloads` using Android 10+ `MediaStore.Downloads`, `RELATIVE_PATH=Download` and `IS_PENDING` until a 64-KiB-buffer file stream completes; publish the file and return its content URI. Validate that the source file is in the application's cache and filename ends in CSV/ZIP. On failure delete incomplete public media. No broad storage permissions, no new plugin, no SDK/manifest changes.

**Scope/compatibility:** Android API 29+ public Downloads. Android API 28 or earlier fail with an explicit unsupported message rather than claiming a saved file. Windows uses its actual user Downloads directory. The existing owner confirmation explicitly warns that CSV/ZIP exports are unencrypted. No DB data, SQLCipher key, OTP logic, navigation, export formats or APIs changed.

**Verification:** source/contract checks only in this session; Flutter/Dart and Android Gradle builds were unavailable. Physical mobile test required: Files → Downloads shows selected CSV and All CSV ZIP and the exported content is intact. `getDownloadsDirectory()` on Android may return an app-specific path and is intentionally no longer used for Android.


## 23. Activation-screen Secret DB recovery and delivery rule ? 2026-11-20

**Problem:** The activation screen already counted 15 KALLAH POS taps, but requested the active-login Secret Access API. An invalid stored login failed refresh with `Session is inactive or invalid` before creating an Admin OTP request. An independent API startup bug (app_updates imported after use) initially caused HTTP 500; API commit `b2399ac` corrected that startup failure.

**Resulting behavior:** `lib/activation/Page.dart` requests and verifies Admin OTP with `recovery: true` and displays request progress. `lib/activation/activation_service.dart` uses `/api/v1/devices/secret-access/recovery/request` and `/recovery/verify`, sending the existing signed POS token and original `installation_instance_id` without refreshing/reactivating the invalid login. `lib/activation/secure_device_store.dart` provides read-only installation-ID lookup. The backend verifies the historical signature and original server/device/user/branch binding, then reuses the trusted Admin phone signature, 90-second OTP, three-attempt lock, one-time consumption and audits. It creates a distinct recovery identity and issues no business-login tokens. Inactive/revoked devices, disabled scopes and revoked licenses remain denied; an expired license date alone can be recovered with Admin approval.

**Database:** Only after server `verified: true`, reopen the existing SQLCipher file with its original protected key. The recovery entry never replaces the database/key. Existing console idle/lifecycle revocation and guarded editing/export behavior remain in effect.

**Related reactivation fix:** Source commit `9ce95a8` also adds `preferStoredSession` to `validateDeviceSession` and passes false from `lib/app.dart` `_completeActivation`, so a fresh activation response is not overwritten by the older revoked stored session. Background session checks continue preferring stored rotated credentials.

**Source/integration checkpoints:** API `Publish` commit `15f0293` adds the recovery endpoints and tests and was pushed. POS `v1.0.1` commit `9ce95a8` includes the client recovery and fresh-session changes and is already committed/pushed. Existing Admin pending-request and confirmation UI remains compatible; no Admin runtime change, SQL migration, new package or new environment variable is required. Hosting source deployment, phone installation and completed real OTP acceptance are separate from Git push.

**Verification:** API focused suite 24/24 PASS (11 recovery, 10 startup/app-update, 3 normal Secret Access). Current-source POS recovery/fresh-reactivation service tests 6/6 PASS and four relevant activation/drawer/OTP widget checks PASS in an isolated build copy because an existing flutter_tester locks the original Windows SQLCipher DLL. Changed-file analyzer PASS. The current-source rerun includes the fresh-session test added in `9ce95a8`. A live recovery request-route probe now returns JSON (route is present), and the connected phone is on the POS Dashboard after reactivation; an invalid-session physical recovery plus completed Admin OTP exchange is not yet accepted.

**User delivery rule 2:** Root `AGENTS.md` now requires detailed context documentation, a descriptive commit title/body, push to the task's authorized branch, and explicit reporting of validation and remaining work after every implementation. Preserve unrelated local changes.

 
## 22. Hourly lightweight SYSTEM Sync — 2026-11-20

**Owner scope:** System Sync remains separate from the existing two-second business PUSH/PULL worker. No promotional announcements, incoming order requests, WebView, generic notification center or frequent alerts are implemented. They require a later, separately approved Dart worker.

**Lifecycle:** While the POS is activated and in the foreground, run an immediate check at startup, every hour during continuous use, and after a background/resume gap of at least one hour. Stop the timer in the background and on expiry/logout. Network requests have a bounded timeout and never block local billing.

**One authenticated API:** `GET /api/v1/devices/system-sync`, with the installed app version and last catalog/notices SHA-256 revisions. API responds with the activated device scope, authoritative license expiry and effective module/feature permissions. Full catalogs/notices only transfer if their revision changed; a no-change request is small. Existing 10-minute activation security checks remain separate and unchanged. Catalog is UI cache only, not local permission grants.

**New Flutter folder/file:** `lib/core/system_sync/system_sync.dart`. Owns the hourly timer/network/cache, app update/renewal/extension condition evaluator, once/repeat close policy and two shared UI widgets (`SystemSyncLoadingLine`, `SystemNoticeBar`). The three-pixel moving theme-colored line appears directly under the shared AppBar only while an hourly API check runs; system-only notices appear under the line and above current page content. Multiple notices swipe horizontally and each has an X. No notice means zero empty banner height.

**Existing files:** `lib/app.dart` wires lifecycle, header gap and re-reading enabled modules; `lib/core/common/app_data_provider.dart` overlays server-owned SQLite modules over the existing JSON asset metadata, with JSON fallback before first successful sync; `lib/core/database/app_database.dart` atomically projects module/feature records into existing SQLCipher `app_modules` and `app_features`, suppressing re-PUSH and preserving branch FK. `pubspec.yaml` adds `package_info_plus` to obtain the installed Android/Windows app version without a hardcoded build number. `test/widget_test.dart` adds local catalog/no-echo and UI tests. No new local SQLite table or database version increment.

**System notices only:** app-update notices until a target installed version, license renewal when 1–30 days remain, and one-time notice if server expiry increased since the last locally persisted authenticated snapshot. Dismissed `once` IDs and last revisions are stored as scoped non-secret SharedPreferences; `repeat` closes the current view, then can appear again on refresh/reopen.

**API dependency:** Companion `dnatechy/App_api.kallah.in:Publish` adds the system-sync route, effective permission projection and optional app-update notice table migration. The migration is operator-applied; no hosted SQL or live deployment occurs merely because the GitHub branch is pushed. Promotion/order notification engines are explicitly out of scope.

**Verification:** Source inspection and focused test additions only. Flutter/Dart executable and native Android/Windows runtimes are unavailable here. Run `flutter pub get` to refresh the pre-existing `pubspec.lock`, then `dart format`, `flutter analyze`, `flutter test` and physical/Windows UAT. Do not represent these as passed or live until they actually run.

 
## 24. Secret DB Console — real SQLite grid, cross-tab navigation and FK picker (2026-11-20)

**Approved behavior:** Replace the Tables tab's record cards with a genuine `DataTable` grid, scrollable both horizontally and vertically (40 rows per existing page). The **first grid column is Edit** (pencil for editable master/config rows, eye for protected read-only rows), followed by every real SQLite column. Values truncate with a tooltip; tap the first action to open that exact row in Editor. Edit/Delete no longer occupy space beside every record.

**Cross-tab navigation:** Each Dashboard 'Records per Table' row/count is clickable; it opens the Tables tab with that same table automatically selected and rows loaded. The table selection is retained when switching to Editor; Save and the new **Cancel** action return to Tables with the selected table reloaded. No change to the existing pager, schema rules or guarded CRUD service.

**Editor references:** Use read-only `PRAGMA foreign_key_list` on the already-open local SQLCipher database to detect real single-column SQLite foreign keys. Selecting a FK opens a searchable picker (up to 100 matching references at a time) listing the referenced integer/text ID **and** a meaningful name/title/code from the referenced table. Picks are written to the existing typed editor controller; the existing SQLite FK constraint and transactional audit checks remain authoritative. Current IDs are included even if outside the initial result page. A nullable FK can be cleared to NULL. Composite FKs remain typed fields, not fabricated independent dropdowns. Primary keys are shown as locked identity fields for existing records, and auto-generated on insert; they cannot be reassigned.

**Removed header text:** The lengthy '3 consecutive Back presses to exit • 30 seconds idle auto-close' banner is removed only from the visible Secret Console header. The 30-second timer and three-Back exit behavior remain enforced; the compact countdown remains visible.

**Exact modified paths (no new files/folders/packages/schema):**
- `lib/Secret Page/secret_db_tables_tab.dart` — horizontal+vertical SQLite `DataTable` / first-column row edit, preserves search, Add and pagination, receives selected-table route.
- `lib/Secret Page/secret_db_dashboard_tab.dart` — clickable table/count rows, selected-table parent state, Editor Cancel/Save return navigation, remove notice banner.
- `lib/Secret Page/secret_db_editor_tab.dart` — PK identity display, FK searchable ID+name picker, Cancel alongside Update/Delete/Clear.
- `lib/Secret Page/secret_db_service.dart` — introspect declared FKs and safely query referenced IDs/names; no schema or mutation changes.
- `test/secret_db_service_test.dart` — FK metadata/options, grid axes/Edit, dashboard-to-tables and Editor Cancel tests.
- `.ai/PROJECT_CONTEXT.md` — this checkpoint.

**Scope:** `mani-baskar/App_Kallah_POS:v1.0.1` only; no API/Admin, SQL migration, package, native code, database keys, OTP or sync logic touched. Protected tables remain view-only. Flutter/Dart executables are not installed in this editing runtime; real analyzer/widget/Android/Windows checks remain necessary before acceptance.


## 23. Hourly System Sync — activated branch device/employee roster, 2026-11-20

**Owner-approved restriction:** No Sales History, 2-second Business Sync, promotional/announcement notifications, order workflows or extra Dart worker. Same existing hourly System Sync call now includes (only when the catalog revision changes) the authenticated branch's active registered device roster and currently assigned user/employee roster.

**Server:** Existing API `Publish` device System Sync implementation queries `org_devices`, `org_user_branches`, `org_users` and optional `org_staff_profiles`, always restricted by trusted tenant/branch session IDs. It never returns email, phone, passwords, installation IDs, secrets, or credential/grant state. Device fields: `device_id,label,platform,status`. User fields: `user_id,display_name,role_code,status`. Missing staff profile display name falls back to User ID label. Disabled or revoked device records and expired user assignments are not broadcast. Two identity snapshots are included in the existing effective `catalog_revision` SHA-256 digest; unchanged revision means no catalog or roster retransmission. No new API route, query field or hosting SQL table.

**Flutter:** Existing `lib/core/system_sync/system_sync.dart` retrieves branch devices/users alongside the changed modules/features. The one existing activated SQLCipher connection `lib/core/database/app_database.dart` atomically replaces both lists in a reserved branch-scoped `app_settings` row `system.branch_roster.v1` under a PULL/APPLYING trigger guard, so no outbound PUSH occurs. Existing `lib/core/common/app_data_provider.dart` provides `branch.roster`, `branch.devices` and `branch.users` for future UI reuse; no new screen. The previous catalog revision is sent only when both the cached catalog and cached roster exist, ensuring older app versions and cache loss recover. No new local table, schema version or folder.

**Tests/limits:** Edited existing `test/widget_test.dart` and API `.ai/tests/test_device_system_sync.py` for four-device scoped caching, revocation/removal, no PUSH echo, stable row reuse, revision and authentication. This data is **display metadata only**; it is not an offline authentication, permission or activity-audit source. API hosting deployment and Flutter/Android/Windows tests remain separately required; do not claim they passed without runtime results.


## 25. Secret DB Console — resizable grid columns and full-value inspection (2026-11-20)

**Owner-approved fix:** The SQL table grid's columns were fixed to 150 logical pixels and row values were truncated with an ellipsis, making it impossible to see longer SQLite values. `lib/Secret Page/secret_db_tables_tab.dart` now stores independent column widths for each table during the active screen session (default 150, min 96, drag max 1200 logical pixels). Every column header has a visible right-edge resize handle: drag it horizontally on touch or Windows mouse to change width. Double-tap the header text to auto-fit the column based on the header and the *currently loaded page's* row values, capped at 900 logical pixels to keep the table usable. The grid's content width recomputes to keep both horizontal and vertical scrolling functional as columns resize.

**Full-value access:** Tapping a grid cell opens a read-only, scrollable dialog named after that SQLite column with `SelectableText` showing the complete value and a **Copy** option. For BLOB values the detail view shows lossless Base64 instead of the grid's length summary. No raw SQL is run and cells are not edited directly. Existing first-column Edit/View button still opens the original Editor tab.

**Files (existing only):**
- `lib/Secret Page/secret_db_tables_tab.dart` — per-table resize state, responsive DataTable width, resize handles and header auto-fit, read-only value dialog and copy.
- `test/secret_db_service_test.dart` — focused grid drag-width, double-tap auto-fit and long value dialog widget test.
- `.ai/PROJECT_CONTEXT.md` — this design/verification checkpoint.

**Unchanged:** Hosting OTP gate, SQLCipher connection, SQLite tables and migrations, permission/CRUD restrictions, cross-tab navigation, search, 40-record pagination, 30-second session timeout, three-Back exit, CSV/ZIP and all API/Admin repositories. No new file/folder, packages or native platform changes.

**Verification status:** Source-level checks and source-contract review only at code authoring time. This execution environment has no Flutter/Dart toolchain; `dart format`, `flutter analyze`, `flutter test`, real Android touch drag and Windows mouse UAT must be run separately before acceptance. Do not claim a device-tested feature solely from the code commit.

## KALLAH POS app branding and version — approved 2026-11-20

**Scope:** User approved original attached KALLAH handshake/rupee logo,
consistent Flutter startup/header/activation, Android/Windows native
identities/icons, and safe version tracking. Reuse existing files/structure.
Only new path is the already-approved native drawable launch_logo.png.
No changes to API, Admin, database, sync, or other branches.

- `pubspec.yaml`: `1.0.0+2` is the release version/build number (user requests display `1.0`).
  Android versionName/versionCode already come from Flutter Gradle; Windows
  Runner.rc already derives the file/product versions from Flutter CMake macros.
  Increase *both* app version and build number for future releases.
- `lib/app.dart`: shared logo with white contrast backing in common header,
  branded startup/activation-check loading widget, existing More drawer version
  label via the already-installed package_info_plus dependency.
- `lib/activation/Page.dart`: larger logo, reuse same asset reference.
  Original artwork is source for the Flutter logo and platform icon rasters.
- Android manifest label is `KALLAH POS`, while its existing applicationId
  remains `com.example.app_kallah_pos`. Android launch layouts use a white
  background and centered `launch_logo`; Android 12+ OS splash may derive
  its image from the launcher icon instead.
- Windows taskbar icon/resource metadata/window title updated to KALLAH POS.
  Windows executable remains `app_kallah_pos.exe` for compatibility.
- APK updates without uninstall require the SAME applicationId and SAME
  signing certificate AND a higher versionCode. The repo previously signed
  release APKs using the debug key. Gradle preserves that local development
  fallback, and accepts optional KALLAH_RELEASE_KEYSTORE_PATH,
  KALLAH_RELEASE_STORE_PASSWORD, KALLAH_RELEASE_KEY_ALIAS and
  KALLAH_RELEASE_KEY_PASSWORD for a verified production key. Never save
  secrets in GitHub. A new production certificate cannot upgrade an
  already-installed debug-signed APK; check installed and new APK signing
  fingerprints before distributing. No production keystore was provided.
- No automatic update polling/download/install implementation was approved
  in this branding update; app release metadata alone cannot auto-install.
- Validation boundary: source and exact-path review only. Flutter/Dart/Android
  SDKs and Windows build tools are not installed in this execution container;
  flutter analyze, tests, APK/AAB, Windows builds and in-place device
  update cannot be honestly declared passed.


## User version display correction — 2026-11-20

User explicitly requested app version be shown as **1.0** (not 1.0.1).
Changed only `pubspec.yaml`, `lib/app.dart` and this existing context.
Actual Flutter semantic version is `1.0.0` with Android build code `2`
(`version: 1.0.0+2`), retaining a higher build code for potential in-place
updates from `1.0.0+1` installations with matching package id and signing key.
The More drawer displays `1.0` by omitting trailing `.0` from the installed
version (through existing PackageInfo); no hardcoded UI version and no new file.
No release APK or device installation was tested here.

## Android / R2 build command — 2026-11-20

User explicitly requested one PowerShell command/script under `.ai/Scripts`,
with Android Studio ADB path discovery, to build an Android release APK
that can be manually uploaded to Cloudflare R2.

- NEW: `.ai/Scripts/Build_Android_R2.ps1` (the only new tracked file).
  Its parent `.ai/Scripts/` is the user-requested folder. No other
  source tree changes.
- Run from repository root:
  `powershell -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1"`.
  Optional test install (explicit only): add `-InstallOnPhone`. This uses
  `adb install -r`, preserving app data only when installed package ID,
  signing certificate and increased version code are compatible.
- Script checks that current branch is `v1.0.1` when Git is present; checks
  fixed existing applicationId; reads `pubspec.yaml` version and build code
  without editing it; discovers Android SDK/adb from `android/local.properties`,
  `ANDROID_SDK_ROOT`, `ANDROID_HOME`, or standard Android Studio SDK path.
  Uses Flutter in PATH or a few conventional Flutter SDK locations.
- Performs `flutter pub get` and `flutter build apk --release`.
  Stages versioned APK at
  `build/R2_Upload/app-updates/kallah-pos/android/releases/kallah-pos-v1.0.0-b2.apk`
  for current `1.0.0+2`, verifies SHA-256 after copy, optionally verifies
  Android signature using SDK apksigner.
- Generates local `build/R2_Upload/app-updates/kallah-pos/android/latest.json`
  (not source tracked) matching existing R2 update contract:
  `version` (display `1.0`), `version_code` (`2`), `apk_key`,
  `sha256`, `force_update` (false), `release_notes`.
  Upload APK first, then `latest.json`, into R2 bucket `kallah`.
  Does not access R2, deploy API, or modify other repositories.
- The previously approved Gradle build currently FALLS BACK to debug signing
  if four external release keystore environment variables are unset. Script
  warns loudly: test-only APK, not a publicly distributed production release.
  A new signing certificate cannot update a previously debug-signed app;
  comparison on existing device remains necessary. Never commit credentials.
- Build artifacts live under existing gitignored `build/`; runtime
  output folders are not new tracked source structure.
- Validation: code and GitHub tree review. Cannot run PowerShell 5/Windows,
  Flutter/Gradle, Android Studio ADB, or actual APK install in this container.


## 24. Correction: Branch roster MUST populate real SQLCipher tables (2026-11-20)

**Latest owner approval overrides earlier JSON-cache approach.** Previous section 23's `app_settings` JSON-only roster implementation was not accepted. Store hosting-owned records directly in existing `org_users` and `org_user_branches`, plus a small, NEW local `org_devices` SQLite table. Do not copy phone/email/passwords, device keys or user sessions. This is still hourly System Sync; no Sales History, business PUSH/PULL, promotional alerts, orders or other changes.

**Minimal local schema v4:** `org_devices` has exactly FIVE columns: `device_id INTEGER PRIMARY KEY` (internal hosted ID), `branch_id INTEGER REFERENCES org_branches(branch_id)`, `device_label TEXT NOT NULL` (exact hosting Admin name), `platform TEXT`, `status TEXT`. No duplicate tenant/device UID or credentials. Its physical table is created for fresh databases and by the v3→v4 migration, with one branch index. It has no business sync capture triggers; hosting is authoritative.

**Identity mapping:** API System Sync already supplies branch-scoped `branch_devices` and `branch_users`. Client validates them (up to 100 devices, 300 users; active device must be present). In ONE atomic transaction under existing PULL/APPLYING guard, real `org_devices`, `org_users` and `org_user_branches` tables are UPSERTed. Hosted user_id is preserved as SQLite user_id; stable `user_uid` and assignment UID values are generated from verified tenant/branch/user context. Role/status are normalized to the existing uppercase SQLite CHECK values. Local branch_id is looked up from the verified `org_branches` row. Disappearing devices are removed from the server-only `org_devices`; missing branch assignments are soft-deleted and unassigned server users are tombstoned only when no other active assignment remains. Foreign keys and other tenants' data must not be altered. Collision with unrelated local user IDs fails closed.

**Legacy cleanup:** Old `app_settings` key `system.branch_roster.v1` is cleared/tombstoned after a successful physical-table save; `readSystemRoster` and `hasSystemRoster` now read actual SQLite tables. Old v3 catalog revisions force first refresh because the physical roster has not yet been populated. No JSON settings as the roster source of truth.

**UI contract:** `AppDataProvider.read('branch.devices')` / `read('branch.roster')` deliberately hide device_id from UI maps, returning `label`, `platform`, `status`. The visible name is exactly `org_devices.device_label` from the Admin-assigned hosting label, NOT a device number. Numeric ID is internal for matching and FK only. No new screen is created in this task.

**Source files only:** `lib/core/database/database_tables.dart`, `lib/core/database/app_database.dart`, `lib/core/common/app_data_provider.dart`, `test/widget_test.dart`, `.ai/PROJECT_CONTEXT.md`. API companion `Publish` adjusts only `app/modules/devices/system_sync.py`, `.ai/tests/test_device_system_sync.py` and `.ai/ChatGPTHandBook.md` for safe device label fallback and all registered active branch devices (including those not yet activated). No new Dart file/folder or hosting SQL migration.

**Validation:** SQLite CREATE/FK SQL tested separately. New Flutter regression checks real database rows, 4 devices, 2 users, FK integrity, removal, no PUSH echo, and label-only UI; API regression checks exact labels, safe missing-label fallback and unactivated registered devices. Flutter/Dart runtime, SQLCipher native, and live API hosting UAT remain **NOT RUN** until performed.


## KALLAH POS final Android package identity and developer metadata — 2026-11-20

User approved the prior explicit eight-path proposal and the single Kotlin
MainActivity folder move. Approved permanent Android applicationId and namespace:
`com.dnatechy.kallahpos`. The UI brand remains KALLAH POS, product remains
KALLAH, and developer is **dnatechy**. No pubspec/Dart package rename,
database schema change, API/Admin edit, or Windows executable rename.

- Android `build.gradle.kts` changed both namespace and applicationId. The
  existing signing configuration was preserved. With a changed applicationId,
  Android sees this as a NEW APP: old `com.example.app_kallah_pos` and new
  `com.dnatechy.kallahpos` can coexist. SQLite, SecureStorage, and activation
  from the old app do not migrate automatically. Do NOT uninstall the old app
  before exporting/preserving important business data. A fresh activation and
  potentially additional licensed device slot may be required. All future
  upgrades of the *new* ID must use the SAME package ID and signing certificate
  with increasing build number.
- Kotlin `MainActivity.kt` moved from
  `android/app/src/main/kotlin/com/example/app_kallah_pos/` to the user-approved
  `android/app/src/main/kotlin/com/dnatechy/kallahpos/` and updated its package
  declaration. Existing download MethodChannel `kallah/secret_db_exports`
  and MediaStore logic were preserved byte-for-byte.
- AndroidManifest keeps launcher label `KALLAH POS` and stores
  non-authoritative application metadata: `dnatechy`, `KALLAH`,
  `https://kallah.in`, `support@dnatechy.com`, Android/Windows and
  Copyright 2026 DNA Techy. Android OS Settings may not surface these fields;
  APK signatures, not metadata strings, establish publisher authenticity.
- The newer `lib/menu/` architecture was preserved unchanged (not included
  in user's approval). More's About item was added by composing the existing
  `MenuDrawer` inside `lib/app.dart`; it displays developer, product, version,
  website, support and copyright without a new Dart file. Existing premium/
  classic menu selection and Secret Access trigger remain untouched.
- Windows `Runner.rc` CompanyName changed to `dnatechy`; legal copyright
  changed to `Copyright (C) 2026 DNA Techy`; executable stays unchanged.
- Existing `.ai/Scripts/Build_Android_R2.ps1` now checks the new package ID
  and reports pub resolve/build timings. Its build invokes `--no-pub` because
  `flutter pub get` was just executed, avoiding redundant dependency resolution;
  first Gradle/Android native release build and uncached downloads remain slow.
- Existing `test/widget_test.dart` includes a new More->About developer
  information regression test. Existing root `pubspec.yaml` remains at
  version `1.0.0+2`, displayed as `1.0` to users.
- Validation: source diff, exact path scope, Kotlin and Manifest consistency,
  R2 script package check, and existing widget test references. No actual
  Android build, Flutter analyzer, widget test runtime, or device activation
  performed in this tool environment; do not report these as passed.

## Windows desktop release script / concise Build Scripts guide — 2026-11-20

User expressly approved creating two new files inside existing `.ai/Scripts/`
to build Windows desktop and document how to run Android/Windows build scripts.
No Windows CMake, runner, Flutter source, API/Admin, release signing, folder
structure or version changes.

- NEW `.ai/Scripts/Build_Windows_R2.ps1`: run from repo root with
  `powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"`.
  Windows-only, checks optional Git branch `v1.0.1`, fixed CMake binary name
  `app_kallah_pos` and `pubspec.yaml` version/build; uses Flutter PATH or
  conventional Flutter SDK paths. Runs pub get once, then
  `flutter build windows --release --no-pub` with step durations.
- Windows needs Visual Studio with C++ Desktop tools and Windows SDK; native
  SQLCipher dependencies may also require MSVC ATL headers (`atlstr.h`).
  Build failures remain visible; script does not run clean or modify source.
- Checks runner executable, `flutter_windows.dll`, `data/`; ZIPs the
  COMPLETE Windows Release directory, not only `app_kallah_pos.exe`.
  Checks ZIP contents, generates SHA-256 and local `release-info.json`,
  and prints R2 object key for manual upload to bucket `kallah`:
  `app-updates/kallah-pos/windows/releases/kallah-pos-windows-v1.0.0-b2.zip`
  for current `pubspec.yaml` version `1.0.0+2`. This is a portable ZIP,
  NOT a Windows installer and NOT an auto-update system. EXE is unsigned.
- NEW `.ai/Scripts/README.md`: short commands for both Windows/Android
  builds, Android optional ADB `-InstallOnPhone`, R2 upload paths,
  signing/Windows warnings and release-version instructions.
- All staged output is in existing gitignored `build/` directories;
  scripts never upload automatically or touch hosting. Verification:
  GitHub source/tree and intended file scope checks only; no Windows,
  PowerShell, Flutter, SQLCipher or application runtime here. Build and
  Windows smoke tests remain to be run on user's development computer.


## Phase 1 SQLite-first system metadata — 2026-11-21

User approved local-only execution: all app operations use encrypted SQLite
for plan, device/role lookup and module navigation. Hosting is permitted only
to deliver periodic SystemSync snapshots; import feature/role/limit gating
remains deliberately deferred to Phase 2.

- Existing APP repo/branch only: \`mani-baskar/App_Kallah_POS\` / \`v1.0.1\`.
  API \`Publish\` and Admin \`Dev_v01\` were NOT modified or deployed.
- \`lib/core/database/database_tables.dart\`: schema version 5. Existing
  \`org_devices\` gets nullable \`assigned_user_id\` foreign key to \`org_users\`.
  \`lib/core/database/app_database.dart\` migrates v4 databases by adding the
  column if absent, without rebuilding or deleting existing device rows.
- \`applySystemRoster\` accepts optional \`branch_devices[].assigned_user_id\`
  and checks each non-null ID against its own branch's user roster. Assignments
  update only after the corresponding users/roles have been upserted. Absence
  clears stale mappings. \`readSystemRoster\` exposes assigned display name/
  role; \`AppDataProvider.read('branch.devices')\` displays labels/name/role
  without exposing internal device ID. \`branch.users\` includes assigned
  device labels.
- \`applySystemPlan\` stores \`plan.current\` and \`plan.import_limits\` as
  branch-scoped, SYNCED \`app_settings\` entries using the existing PULL
  suppression marker; no duplicate table and no outgoing PUSH.
  \`readSystemPlan\` and \`AppDataProvider.read('plan.current')\` or
  \`read('plan.import_limits')\` read only local encrypted SQLite.
- Expected additive hourly API response fields (NOT implemented on hosting):
  \`data.plan = {"code":"gold","name":"Gold","status":"ACTIVE","valid_until":"2027-11-20T00:00:00Z"}\`;
  \`data.plan_limits = {"employees":12,"products":4000}\`;
  \`data.branch_devices[n].assigned_user_id = <branch user_id or null>\`.
  For these to sync, \`catalog_changed=true\` must accompany changed
  assignment data, or the existing system sync digest must invalidate; plan
  snapshots may be supplied every hourly response.
  Older server responses without these fields remain accepted but leave
  plan values missing and devices unassigned. No plan value is invented.
- Active device navigation reads \`app_modules\` exclusively: \`title\`,
  \`group_key\`, \`icon_key\`, \`display_order\`, \`enabled\`. JSON remains a
  one-time seed for new records and a pre-activation testing fallback only.
  Hourly catalog sync updates existing rows' \`enabled\` state but preserves
  SQLite name/icon/order/group. Menu refreshes after hourly catalog sync and
  verified Secret Console returns; People hub disappears if its modules
  are all disabled.
- \`test/sqlite_system_sync_test.dart\` (NEW) tests local plan snapshots,
  device-user mapping and revocation, SQLite module changes and v4->v5
  migration. \`test/widget_test.dart\` updates the expected device schema
  and exercises module label/visibility through a SQL-backed drawer.
- Verification boundary: GitHub source inspection and exact-path patches
  performed; no Flutter/Dart SDK is present in this execution environment,
  so analyzer, widget tests and Android/Windows builds have NOT been run.
  Run \`flutter pub get\`, \`flutter analyze\`,
  \`flutter test test/sqlite_system_sync_test.dart test/widget_test.dart\`,
  and Android/Windows smoke tests on the user's dev machine.

## 2026-11-21 — Stock-only WhatsApp attachment smoke test (owner-approved)

- Approved files: NEW `lib/core/common/whatsapp_share.dart`; MODIFY `lib/app.dart`, `pubspec.yaml`, `pubspec.lock` (dependency resolution intended), and `.ai/PROJECT_CONTEXT.md`. No new folder and no change to SQLite, API/Admin, existing stock data or navigation.
- `WhatsAppShare.shareAttachment` shares PNG/JPEG/PDF bytes plus a caption using the Android native share sheet (`share_plus`). It optionally accepts a phone number, validates 10–15 digits, prefixes 91 for Indian 10-digit inputs, and copies the normalized number to the clipboard for manual pasting in the WhatsApp recipient picker.
- IMPORTANT limitation: a free, supported WhatsApp integration cannot reliably preselect a specific recipient AND attach a file. Passing `contact` does NOT silently route the attachment to that person's chat. Some WhatsApp versions may discard accompanying caption. Users explicitly select WhatsApp, choose their recipient, and tap Send. No send confirmation is inferred from the share-sheet result.
- The existing `inventory`/Stock placeholder area in `lib/app.dart` now shows exactly two centered smoke-test buttons. Image: existing `assets/Kallah Logo.png` plus dummy English caption, with optional contact dialog. PDF: in-memory demo invoice DEMO-001, total INR 200, with dummy caption and no preselected contact. Neither action reads/writes business SQLite nor creates a real invoice.
- The buttons use the common sharing function, retain the existing global theme and navigation, and do not modify `lib/features/modules/inventory/`. The PDF uses package `pdf`, and native attachment share uses `share_plus`; prior `path_provider`/Flutter asset plumbing is reused.
- Local build and Android/Windows manual share acceptance require the user's Flutter workstation. This execution environment has no Dart/Flutter installed, so `flutter analyze`, `flutter pub get`, device share and PDF rendering are NOT yet verified. Regenerate `pubspec.lock` using `flutter pub get` on the workstation before a release build; do not handcraft a lock with guessed package hashes.
- Follow-up after user device test: decide whether a contact-specific workflow requires a separately approved native integration. No additional Dart file, platform manifest, role/feature change or production sharing automation is authorized by this test.

## 2026-11-21 — Android WhatsApp direct draft test (requested correction)

- User requested NO system Share menu. Stock page must show a phone field directly above the same two Image/PDF buttons. One tap should open installed WhatsApp directly with caption and attachment and require only the user's Send tap where WhatsApp honors recipient routing.
- Files changed (all EXISTING, no new directory): `lib/app.dart` shows one optional phone field shared by the existing two buttons; `lib/core/common/whatsapp_share.dart` validates input and invokes one Android MethodChannel; `android/app/src/main/kotlin/com/dnatechy/kallahpos/MainActivity.kt` creates a temporary file in the existing share_plus provider cache and uses Android ACTION_SEND, EXTRA_STREAM, EXTRA_TEXT, and WhatsApp's undocumented `jid` hint; this context file records the behavior. No AndroidManifest, pubspec, SQLite or API/Admin changes.
- Phone normalization: local ten-digit phone numbers get +91 (as digits in the `jid`); international 10–15 digit numbers already including country code stay unchanged. Blank input skips recipient hint so WhatsApp itself can show its recipient picker. Both existing buttons use the same field and the same sharing function. No hidden automatic sending.
- Standard Android ACTION_SEND file/caption handoff is supported; the WhatsApp-specific `jid` extra is NOT an official stable WhatsApp contract. Particularly for new chats, WhatsApp may ignore the hint and show recipient selection; it may also handle EXTRA_TEXT differently for image versus PDF. Never claim recipient, caption or attachment pairing is verified without testing on the installed WhatsApp build.
- No generic system share fallback; tries `com.whatsapp` then `com.whatsapp.w4b`. On Windows/non-Android, the direct method returns an explicit unsupported-platform error instead of silently opening a different application.
- Development validation required: `flutter pub get`, `flutter analyze`, Android debug APK build, real Android WA/WA Business tests with known existing chat and new number, image/PDF and caption, manual Send only, then Back to same Stock page. GitHub source inspection and deterministic patch checks were performed, but Flutter Android device acceptance is NOT available in the execution environment. No compile/test success should be inferred from a source-only push.

## 2026-11-21 — PDF caption compatibility fallback (Stock WhatsApp test)

- User confirmed Android image + caption and direct WhatsApp recipient picker work, and PDF attachment works; only WhatsApp's PDF caption preview is missing on their device.
- Relevant Android ACTION_SEND passes both `EXTRA_STREAM` and `EXTRA_TEXT` already. WhatsApp may ignore `EXTRA_TEXT` for `application/pdf` files; there is no documented/guaranteed one-tap external-app PDF caption autofill. Do not claim this is 100% fixed.
- In the existing `lib/core/common/whatsapp_share.dart`, PDF-only caption is now additionally copied to Android clipboard before handing off the original PDF + text intent. The existing PNG/JPEG share behavior is untouched. Users can paste the caption in WhatsApp's document caption field when it is absent, then tap Send.
- In the existing `lib/app.dart` Stock smoke test, the explanation reflects the copy/paste fallback. No new file/folder/table/package, no Android native code, no API/Admin change.
- Clipboard is OS-visible temporary data: this test currently contains dummy caption only. Before real customer invoices use this fallback, review privacy behavior and consent. Manual Android verification pending; no Flutter/Dart binary available in this execution environment.

## 2026-11-21 — Developer-only icon-first Vertical Scroll UI Kit (approved)

**Owner correction:** Vertical scrolling means the same 14 selectable icon/image
category tile designs as the horizontal UI Kit, stacked vertically with one
clickable category per item. It does NOT mean record lists, timelines, grouped
business data, swipe-to-delete, or customer-selectable layout types. The owner
approved the revised 01–14 icon-stack image references and implementation.

**Scope (exact six approved files):**
- MODIFY `lib/ui_kit/core/ui_styles.dart`: append `UiVerticalStyle`, stable
  IDs, names and row heights. Preserve the existing 14 horizontal style values.
- NEW `lib/ui_kit/scrolling/vertical_scroll.dart`: generic
  `UiVerticalScroll<T>` using existing `UiItem<T>`, Flutter's lazy builders,
  default long-press reorder, typed tap callbacks, selected IDs, badges,
  optional images/icons/details, 14 visual renderers and theme-aware colors.
  Windows/macOS/Linux also display a dedicated mouse drag handle.
- NEW `lib/ui_kit/vertical_gallery.dart`: standalone developer-only visual
  style picker with one active vertically scrollable preview at a time;
  not connected to customer navigation or Layout settings.
- MODIFY `lib/ui_kit/ui_kit.dart`: export only the two new reusable entrypoints;
  leave existing horizontal developer gallery and public exports intact.
- NEW `test/ui_kit_vertical_scroll_test.dart`: style registry/rendering for all
  14, typed taps, disabled tiles, reorder callback, external order updates,
  non-reorderable mode, developer-only preview.
- MODIFY `.ai/PROJECT_CONTEXT.md`: this decision and verification boundary.

**Reuse:** Existing `UiItem<T>` unchanged. No backend, SQLite, permissions,
activation, API/Admin coupling, external image assets or dependency changes.
Existing `lib/ui_kit/scrolling/horizontal_scroll.dart` remains unmodified.
The native `ReorderableListView.builder` handles drag/reorder, while
`ListView.builder` handles regular lazy scrolling; no custom scroll engine.
The parent supplies a bounded height (e.g. `Expanded`) and owns any order
persistence through `onReorder`. For external changes, parent supplies a new
list instance with stable unique IDs.

**Performance:** Only the selected preview style is built in the gallery.
Item height is fixed per style unless overridden, no heavy per-item GPU blur
or new packages; images are supplied and constrained by parents. Desktop
drag handles do not affect mobile's long-press gesture.

**Verification boundary:** GitHub read-only baseline inspection and static
source checks for 14 stable style IDs, 14 exhaustive rendering cases, bracket
balance, imports and absence of backend coupling were completed. No Flutter or
Dart SDK is installed in the execution environment, so `flutter analyze`,
`flutter test` and physical Android/Windows device tests were NOT executed.
They remain required before a release.

## 2026-11-21 — Direct 15-module feature structure, owner-approved

**Approval:** Owner approved the previously reviewed 15-module direct-folder migration and explicitly requested removal of the unused `lib/features/more/` placeholder. No new Admin functionality, API/Admin-repository changes, database schema or menu behavior was approved.

- `lib/features/modules/` is removed after moving its 15 business feature folders directly to `lib/features/`: `administration`, `assets`, `branches`, `cash`, `customers`, `dashboard`, `employees`, `expenses`, `inventory`, `orders`, `purchase`, `reports`, `returns`, `sales`, `suppliers`.
- Existing direct `inventory/` and `sales/` .gitkeep placeholders are retained; the redundant counterparts in the wrapper are removed rather than creating duplicates. Existing `home/` and `people/` navigation-hub placeholders remain; only `more/.gitkeep` and its unused directory are removed.
- `lib/features/home/dashboard_page.dart` is moved unchanged to `lib/features/dashboard/dashboard_page.dart`; the existing Administration `data_import_page.dart` and `data_import_service.dart` move unchanged in behavior to `lib/features/administration/`, adjusting only their relative core database imports.
- `lib/app.dart` and `test/widget_test.dart` update only moved Dart import paths; the More button/menu is still powered by `lib/app.dart` and `lib/menu/`, not the deleted placeholder folder.
- `.ai/AGENT_RULES.md` and `docs/FOLDER_STRUCTURE_TAMIL.md` describe the new strict direct module folder contract. Older dated path mentions elsewhere in this chronological context describe their historical implementation.
- Unchanged: `lib/core/database/Data Inject/Modules/` JSON catalog, activated `app_modules` SQLite data, all module IDs, provider, sync, SQLCipher, UI Kit, themes, Android/Windows platform files, dependencies and API/Admin repos.
- Verification requirements: inspect Git tree for exactly 15 direct business folders and no old wrapper/More placeholder; check all source import paths and unchanged code/placeholder blob hashes. On a Flutter-enabled workstation run `flutter analyze`, `flutter test test/widget_test.dart` and relevant Administration/Android/Windows navigation smoke checks. Do not report runtime tests as passed unless actually executed.

## 2026-11-21 — Administration seven sub-modules, Template 04 only

**Owner approval:** Administration has exactly seven fixed sub-module pages with
Overview first. Each lives as a separate Dart file directly inside
`lib/features/administration/`, without adding nested folders.
The owner explicitly selected **Sub Module Template 04 (Underlined Tabs)** for
Administration only, not as a global UI preference or a change to other modules.

**New, approved Dart pages:**
- `administration_page.dart`: the 7-tab controller; reuses
  `UiSubModuleNavigation<void>` with `UiSubModuleStyle.underlinedTabs`,
  stable IDs, fixed Overview-first order (`reorderable: false`), shared
  theme and tab-click/content-swipe synchronization.
- `overview_page.dart`: navigation shortcuts to the six other areas, with
  no fabricated local metrics or status.
- `data_management_page.dart`: delegates directly to existing
  `data_import_page.dart` and its existing `data_import_service.dart`.
  Excel/CSV permission checks, validation and local SQLCipher save behavior
  remain unchanged; export and import history are only proposed.
- `access_security_page.dart`, `license_devices_page.dart`,
  `business_settings_page.dart`, `backup_sync_page.dart`,
  `system_maintenance_page.dart`: separately owned, labeled placeholders
  documenting planned scope; they do not pretend to modify policies, devices,
  business settings, backups, sync, server modules or app updates.

**Modified existing paths only:**
- `lib/app.dart`: replace the direct `DataImportPage` entry for the
  existing `administration` main-module ID with `AdministrationPage`.
  No other menu/navigation behaviors or module enablement logic changed.
- `test/widget_test.dart`: regression for 7 stable tabs, Overview first,
  Admin-only Template 04, non-reorderable order, Data Management reuse, overview
  quick access and a content swipe.
- `.ai/PROJECT_CONTEXT.md`: document exact approved ownership and scope.

**Unchanged:** `lib/ui_kit/` and the developer Test gallery (no style change
for other modules); `lib/core/`, SQLCipher schema, sync, provider, activation,
module JSON, menu/layout/theme, Android/Windows native files, API and web Admin
repositories, dependencies, and existing Data Import implementation.

**Verification:** GitHub path/import review and new-blob static checks.
No Flutter/Dart SDK or Android/Windows app runtime is available in this
execution environment, so `flutter analyze`, `flutter test`, mobile UI
acceptance, and Windows app tests are NOT claimed. Run on user's local machine
before a release.



## Inventory & Stock implementation — 2026-11-21

**Approved by owner:** Seven Inventory submodules with UI Kit Template 03 (Icon + Label Tabs), independent Dart pages directly under `lib/features/inventory/`, existing branch-first SQLCipher tables, no new folders, tables, migrations, API/admin edits or dependencies.

### Files and responsibilities

- `lib/features/inventory/inventory_page.dart` — module entry, seven stable tabs and long-press reorder using existing `UiSubModuleNavigation`; saves device-only order through `AppDataProvider`.
- `inventory_overview_page.dart` — KPIs: products, cost-price stock value, low/out stock and recent movements.
- `inventory_products_page.dart` — search, add/edit product and barcode, branch pricing, reorder level, optional first opening quantity.
- `inventory_categories_units_page.dart` — list/add/edit category and unit masters; no category hierarchy or unit precision editor.
- `inventory_stock_balance_page.dart` — current branch quantities, price/minimum view, search and status filters.
- `inventory_count_adjustment_page.dart` — physical count, mandatory reason and difference-only ADJUSTMENT ledger writes.
- `inventory_stock_ledger_page.dart` — latest 200 source movements with reason filters.
- `inventory_reorder_alerts_page.dart` — read-only low/out alerts and suggested top-ups; NO Purchase Order creation.
- `inventory_service.dart` — one branch-scoped SQLite reader, fixed milli quantity and paise formatting, single-record Administration import service reuse, and protected movement insert.
- `test/inventory_module_test.dart` — fixed-point and snapshot unit cases, Overview/Alerts widget checks.

### Existing files changed

- `lib/app.dart` — activated Stock shortcut points to `InventoryPage(database: _database!)`. Existing WhatsApp demo retained unchanged and injected into developer Test gallery.
- `lib/core/common/test_page.dart` — optional WhatsApp demo builder and fourth preview button; business sharing logic remains in app shell, not in Test page.
- `lib/core/common/app_data_provider.dart` — new `ui.inventory.tabs` resource backed by validated `kallah.ui.inventory.tabs.v1` preference; existing theme/shortcut keys untouched.
- `docs/FOLDER_STRUCTURE_TAMIL.md` — Inventory paths and dependencies overview.

### Existing data contracts / invariants

- `mst_items`, `mst_units`, `mst_categories`, `mst_branch_items`, `inv_stock_movements` and `org_branches` unchanged. Stock = SUM(non-deleted `qty_delta_milli`), never a second stored stock total. `branch_id` and tenant identity constrain reads and count writes; no other tenant/branch joins.
- `DataImportService.commit(ImportDraft)` supplies existing local device-user Owner/Manager verification, synced plan quotas, product barcode checks, atomic upserts, and first opening-stock insert. Stock counting calls its `accessError()` before a local transaction and writes only the delta with `reason=ADJUSTMENT`.
- No new schema, migration, API endpoint, modules JSON changes or pubspec dependencies. No changes to Sales, Purchase, Return or SystemSync modules. Their future posted movements will appear automatically when those modules write the shared movement table.
- Category parent links and decimal precision are view-only; branch transfers, lots/expiry, global barcode catalog, manufacturing recipes, integrated supplier purchase suggestions and network sync acceptance are out of scope and require separate approval.
- Imported product without a branch price appears in Products but not Stock Balance/Adjustments until its branch price is saved.

### Verification and limitations

- Read current `v1.0.1` repository source and validated table, UI Kit and import contracts during implementation. Added regression test source.
- **Not executed:** `flutter analyze`, Flutter widget tests, Android APK/Windows builds, SQLCipher device tests or live hosting sync, because this execution environment has no Flutter/Dart SDK or checkout access. Do not interpret GitHub commit/push as device or production acceptance.
- Existing WhatsApp PDF caption limitation remains unchanged. No external API, Admin repo, server or R2 deployment was modified.


## 2026-11-21 — Sales & Billing seven sub-modules (owner approved)

Owner approved Sales & Billing functionality, then explicitly approved exact
10 NEW + 4 MODIFY paths for this seven-tab implementation. Work stays on
mani-baskar/App_Kallah_POS v1.0.1. No new folder, dependency, native plugin,
database schema/migration, API or Admin repository changes are authorized.

NEW in lib/features/sales/:
- sales_page.dart — sole 7-tab entry, Template 03, drag reorder persistence.
- sales_overview_page.dart — active branch snapshot sales KPIs/recent bills.
- sales_new_bill_page.dart — local product lookup/barcode, cart, discount,
  hold/post, CASH/UPI/split/credit.
- sales_quotation_orders_page.dart — explicitly unavailable durable quote,
  proforma/order conversion pending separately approved schema and workflow.
- sales_hold_recurring_page.dart — resume/void held drafts, recurring schedule
  clearly unavailable pending approved scheduling schema.
- sales_history_page.dart — historical invoice detail, PDF save, Android
  WhatsApp direct PDF share using existing shared component; Windows save PDF.
- sales_payments_page.dart — confirmed outstanding and payment registration.
- sales_bulk_import_page.dart — Owner/Manager-gated CSV/XLSX preview/validation
  and explicit import of historical posted invoices.
- sales_service.dart — one encrypted local branch-scoped SQLite service.

NEW test/sales_billing_test.dart: currency/qty calculation, importer validation,
visual screens, approved submodule list.

MODIFY:
- lib/app.dart — route sales module to SalesPage; preserve Inventory/Admin.
- lib/core/common/app_data_provider.dart — independent ui.sales.tabs order.
- lib/features/administration/data_import_service.dart — append only Sales
  History parser extension; preserve existing Administration import types.
- .ai/PROJECT_CONTEXT.md — approved handoff/limitations.

Sales writes reuse pos_sales, pos_sale_lines, fin_payments,
inv_stock_movements, mst_items, mst_branch_items and AppDatabase.transaction.
Posting PRODUCT lines checks stock and saves sale+lines+stock movements+
payments atomically. SERVICE items do not reduce stock. Only CASH is marked
CONFIRMED immediately; UPI/Card/Bank stay PENDING until a verified workflow
is approved. Local branch/activation and Sales module are checked for reads
and writes. No online business-sync guarantee is implied.

Historical import keeps posted snapshot/history and payment lines but does NOT
deduct stock again, so existing Inventory balances are preserved. Duplicate
invoice numbers, bad dates/products/quantity/discounts/payment amounts cause
the full transaction to roll back. Only clearly CASH-confirmed historical
payments are permitted; pending noncash reconciliation is a future workflow.

The existing schema has no distinct quotation/proforma document type, sale
order conversion reference or recurring schedule/idempotency. Those two
sections remain conspicuous placeholders; they NEVER fake a posted sale.
Automatic GST setting, printer integration, noncash verification, customer
specific pricing and historical noncash import require separate approvals.
WhatsApp PDF captions are best-effort on Android; the shared PDF clipboard
fallback remains in use.

Verification: inspect added/changed paths; static imports/links/validators;
run flutter analyze, flutter test and Android/Windows device acceptance on a
machine with Flutter SDK. Connector environment lacks the Flutter/Dart SDK,
so source review does NOT count as running Flutter tests.


## 2026-11-21 — Unfiltered Hosting org_features.feature_group → local module registry

**Approved design rule:** Every distinct `feature_group` from Hosting `org_features` becomes one `app_modules` row in this *activated branch's* encrypted SQLite, even when no permission to use it exists. Every `feature_code` in the Hosting table gets a corresponding branch-scoped `app_features` row. Server decisions from plan/module override/user+role permissions only determine `enabled=0/1`; they NEVER hide a feature group or prevent initial SQLite row creation. Example: newly registered group Credit, feature_code credit ⇒ `app_modules.module_key=credit`, `title=Credit`, `app_features.feature_key=credit`, `enabled=0` until authorized; enabled=1 once existing permission rules allow.

**API:** Publish `app/modules/devices/system_sync.py` obtains full unfiltered org_features feature_code/name/group and derives distinct module entries. Legacy 15 IDs retained for menu compatibility; new group keys are generated deterministically (collision-safe), so adding/renaming groups changes existing `catalog_revision`. No new endpoint or polling frequency change. Authenticated branch/user/plan scope still applies to permission decisions and data writes; do not expose another branch's business information.

**Local code:** `lib/core/database/app_database.dart` `applySystemCatalog()` accepts server `module.title` for newly created rows, leaves existing SQLite custom title/icon/order alone, writes features including name/group into existing config_json, and reparents existing feature_uid on Hosting group changes. Existing `app_modules`, `app_features` and the existing activated menu are reused. No new local table, folder, Dart screen or Business Sync modification. Regression added to existing `test/sqlite_system_sync_test.dart` for Credit visibility-in-DB when denied, 0→1 allowed, one row per group/feature, group reassignment, no outbound PUSH, branch FK integrity.

**Important UI distinction:** An unauthorized module is present in SQLite with `enabled=0` but stays hidden in normal POS menu by the existing visibility rule. A newly authorized group such as Credit can appear in menu with existing generic placeholder screen; building a dedicated Credit page is separate and requires approval. A Secret DB Explorer "Refresh" button rereads local rows only; System Sync remains startup, hourly or long-resume, and Hosting deploy / Android build are separate. Do not claim actual handset sync or tests until independently verified.


## 2026-11-21 — Cloudflare R2 in-app Android update check, download, SHA-256 verification and installer trigger

**Problem:**
- The API repository already provided `GET /api/v1/app-updates/latest?app=kallah-pos&platform=android` reading `app-updates/kallah-pos/android/latest.json` from the private `kallah` Cloudflare R2 bucket and signing a 10-minute presigned APK download URL, but the Flutter POS app only queried `/api/v1/devices/system-sync` and displayed text-only `SystemNoticeBar` banners without checking R2 releases or supporting in-app APK download and installation.
- `.ai/Scripts/Build_Android_R2.ps1` built a multi-ABI universal APK (~73 MB) instead of a slim `android-arm64` release APK (~25 MB).

**Resulting behavior:**
- During `SystemSync.syncNow()` (app startup, hourly timer, and resume after >= 1 hour), Android devices also query `GET /api/v1/app-updates/latest?app=kallah-pos&platform=android`.
- When `release_available == true` and `version_code` is greater than the installed `PackageInfo.buildNumber` (or semantic `version` is newer), `SystemNoticeBar` displays an actionable `App Update Available` banner with an **Update** button (and hides the dismiss `X` button when `force_update == true` or while downloading).
- Tapping **Update** fetches a fresh 10-minute presigned R2 URL from `/api/v1/app-updates/latest`, stream-downloads the APK into app cache (`share_plus/kallah-pos-update-b<version_code>.apk`) with progress updates, and invokes the native Android `kallah/app_updater` `MethodChannel` (`installApk`).
- `MainActivity.kt` verifies that the file resides inside `cacheDir`, computes its SHA-256 digest in 64 KB chunks against `expectedSha256` (deleting the file on mismatch), exposes a `content://` URI via the existing `${applicationId}.flutter.share_provider` `FileProvider`, and opens the Android system package installer (`Intent.ACTION_VIEW` with `application/vnd.android.package-archive`).
- `.ai/Scripts/Build_Android_R2.ps1` now passes `--target-platform android-arm64` to `flutter build apk --release --no-pub`, producing the ~25 MB `arm64-v8a` release APK and matching `latest.json`.

**Affected files:**
- `android/app/src/main/AndroidManifest.xml` — added `android.permission.REQUEST_INSTALL_PACKAGES`.
- `android/app/src/main/kotlin/com/dnatechy/kallahpos/MainActivity.kt` — added `kallah/app_updater` `MethodChannel` (`installApk`) with SHA-256 verification and `FileProvider` package-installer launch; also fixed Kotlin `bytes.isEmpty` -> `bytes.isEmpty()` syntax error introduced by the remote Instagram share channel commit on line 170.
- `lib/core/system_sync/system_sync.dart` — added R2 `/api/v1/app-updates/latest` polling, `version_code` + 2/3-part version comparison, `installUpdate()` streaming downloader, and `SystemNoticeBar` **Update** button / progress UI.
- `lib/app.dart` — wired `SystemNoticeBar` update action, progress, and failure `SnackBar` to `_systemSync`.
- `.ai/Scripts/Build_Android_R2.ps1` — added `--target-platform android-arm64` to the release APK build command.
- `test/sqlite_system_sync_test.dart` — added widget/unit test covering R2 update notice detection, `Update` button tap, APK stream download, and installer callback invocation.

**API / cross-project dependencies:**
- Consumes existing API endpoint `GET /api/v1/app-updates/latest?app=kallah-pos&platform=android` from `api.kallah.in/Publish` (`app/modules/app_updates/service.py`). No API or Admin code changes were required.
- No new Dart packages or `pubspec.yaml` dependencies were added.

**Checks actually run and results:**
- `flutter analyze lib/core/system_sync/system_sync.dart test/sqlite_system_sync_test.dart` — passed (`No issues found!`).
- `flutter test test/sqlite_system_sync_test.dart --no-pub` — all 5 tests passed (including R2 update detection, `Update` button tap, APK stream download, and installer callback invocation).
- `powershell -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -InstallOnPhone` — built slim `android-arm64` release APK `build\R2_Upload\app-updates\kallah-pos\android\releases\kallah-pos-v1.0.0-b2.apk` (26.4 MB, SHA-256 `ad54c39bd5bedb6eb76014c360b520583e08726533b218e5067b0eeef7b95d24`) + `build\R2_Upload\app-updates\kallah-pos\android\latest.json`, verified APK signature via `apksigner`, and installed over USB (`adb install -r`) onto connected device `9ed1c707` (`RMX3360`) with `Success`.

**Remaining work / limitations:**
- Upload the newly built 26.4 MB `kallah-pos-v1.0.0-b2.apk` and `latest.json` from `build/R2_Upload/app-updates/kallah-pos/android/` to the private `kallah` Cloudflare R2 bucket manually so R2 matches the slim `arm64-v8a` build installed on the phone.
- For future releases, increment the `+build` number in `pubspec.yaml` (e.g. `1.0.0+3`), run `.ai/Scripts/Build_Android_R2.ps1`, and upload the new APK and `latest.json` to R2; devices running this build will detect `version_code > installedBuildNumber` during System Sync and show the in-app **Update** button.
- Physical handset UI acceptance (tapping **Update** against a higher `version_code` on live R2 and completing the Android system package installer prompt) must be verified by the user on the device.

## 2026-11-21 — Android launcher icon visual-size correction (approved)

**User-reported issue:** On the handset launcher, the current KALLAH POS icon showed the rupee/handshake artwork visibly smaller than the older KALLAH app icon, even though both icons appeared in similar round icon tiles. The existing 192×192 source `assets/Kallah Logo.png` is transparent, so the launcher supplied a large white roundel and extra visible padding.

**Approved scope and result:** Only existing Android `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` files under `android/app/src/main/res/` were replaced, using one tested 192×192 indexed PNG in each existing path. The launcher raster now includes a white anti-aliased circular roundel (transparent corners), and the original rupee/handshake logo centered inside with wider apparent coverage of the white circle. The design, logo shapes, blue/orange colors, app display name and application ID are unchanged. This corrects visible-size/padding without cropping the distinctive handshake. Five launcher rasters intentionally share exactly the same image bytes, as before.

**Connected functionality and unaffected files:** AndroidManifest still references `@mipmap/ic_launcher`; no manifest/Gradle/Dart/native code was changed. `assets/Kallah Logo.png`, Android startup drawable, Flutter header, activation page and Windows branding remain untouched. No files/folders created in the repository, no database or API/Admin changes, no dependencies or update/version change.

**Checks performed:** Retrieved and inspected the current branch/source PNG; verified it was a valid 192×192 image. Generated the updated 192×192 icon from that existing artwork, checked the output with Pillow and visually reviewed a before/after preview; computed the new PNG Git blob SHA `89241e5a9be53407a14a367a2d3b3a145cc480d0` and verified the GitHub-uploaded blob SHA matches. After commit, confirm all five paths point to that SHA. Flutter analyze, Flutter tests, actual Android build and physical handset launcher acceptance were not run in the editing environment.

**Acceptance / rollout:** The user must install an APK built with the updated launcher resources (same package/signature and a higher build number when updating the already-installed app), then check the icon on the actual Android launcher. GitHub source push alone does not update the installed device or R2.


## 2026-11-21 — 16-Module Functional Expectation Canonical Function Key Optimization & Cross-Module Referential Integrity

**Problem:**
- Across all 16 module `lib/features/<module>/Functional Expectation.md` specifications, there were **1,299** overly granular micro-function keys (e.g., separate keys for tab opening, tab pinning, tab auto-scroll, input validation, delta calculation, zero-delta handling, result snackbars, and transaction rollback) that were too fragmented for subscription plan tiering (`Mini`, `Silver`, `Gold`, `Diamond`) and four-role permission gating (`Employee`, `Senior Employee`, `Manager`, `Owner`).
- Cross-module function keys referenced in consumer Section B / Section C tables were mismatched or missing against their owner module's Section B specification (including `credit.accounts.supplier_*` vs `credit.supplier_dues.supplier_*`, `employees.staff_management.employee_profile_view` vs `employees.staff_directory.employee_profile_view`, `sales.billing.post_invoice` vs `sales.billing.post_bill`, `sales.billing.share_invoice_text` vs `sales.history.share_text_invoice`, `customers.customer_directory.create_customer` vs `customers.customer_directory.add_customer`, `returns.refunds.customer_credit_adjustment` vs `returns.refunds.credit_balance_adjustment_handoff`, `cash.drawer.record_cash_movement` vs `cash.payments.record_sale_collection`, `reports.suppliers.supplier_performance_report` vs `reports.inventory_purchase.supplier_performance_report`, `suppliers.overview.branch_supplier_status` vs `suppliers.overview.supplier_status_summary`, and omitted owner keys in `branches`).
- Same-module duplicate keys existed across tabs in `orders` and `branches`.

**Resulting behavior:**
- Consolidated the micro-function keys across all 16 modules into **460** cohesive, medium-grained canonical owner function keys (keeping all **105** submodule visibility keys `module.submodule` and the exact Markdown document structure, headings, and table schemas intact).
- Every Section B functional row now includes an explicit `Intention: ... Covers: ...` description detailing the function's purpose and full operational coverage (all merged UI actions, validations, duplicate/concurrency/idempotency guards, and active-branch/role boundaries).
- Added the remaining missing owner function contracts (`branches.staff_allocation.temporary_transfer_request`, `branches.stock_transfer.confirm_dispatch`, `branches.stock_transfer.confirm_receipt`) to `branches` Section B and Section C alongside `branches.stock_transfer.receipt_discrepancy`, `returns.damaged_items.supplier_credit_adjustment`, `purchase.orders.pending_supplier_orders`, and `reports.inventory_purchase.supplier_performance_report`.
- Reconciled all cross-module references across Section B, Section C (and Section D in `assets`), and prose in all 16 files so that **100% of referenced 3-part function keys exist in their owner module's Section B** (`0` missing/unmatched keys, `0` same-module duplicate owner keys), and updated all self-reported row/key/dependency counts in each document.

**Affected files:**
- `lib/features/administration/Functional Expectation.md` (84 -> 49 owner keys)
- `lib/features/assets/Functional Expectation.md` (100 -> 40 owner keys)
- `lib/features/branches/Functional Expectation.md` (28 -> 18 owner keys; 39 total read-only rows)
- `lib/features/cash/Functional Expectation.md` (95 -> 38 owner keys)
- `lib/features/credit_dues/Functional Expectation.md` (87 -> 37 owner keys)
- `lib/features/customers/Functional Expectation.md` (91 -> 27 owner keys)
- `lib/features/dashboard/Functional Expectation.md` (27 -> 9 owner keys; 50 cross-owned KPI rows)
- `lib/features/employees/Functional Expectation.md` (91 -> 34 owner keys)
- `lib/features/expenses/Functional Expectation.md` (88 -> 25 owner keys)
- `lib/features/inventory/Functional Expectation.md` (97 -> 37 owner keys)
- `lib/features/orders/Functional Expectation.md` (85 -> 28 owner keys)
- `lib/features/purchase/Functional Expectation.md` (58 -> 20 owner keys)
- `lib/features/reports/Functional Expectation.md` (96 -> 23 owner keys)
- `lib/features/returns/Functional Expectation.md` (98 -> 23 owner keys)
- `lib/features/sales/Functional Expectation.md` (103 -> 27 owner keys)
- `lib/features/suppliers/Functional Expectation.md` (71 -> 25 owner keys)
- `.ai/PROJECT_CONTEXT.md` (this entry)

**API / cross-project dependencies:**
- Documentation-only optimization in `App_Kallah_POS` (`v1.0.1`). No Dart runtime code, SQLite schema, API (`api.kallah.in/Publish`), or Admin (`App_Kallah_Admin`) repository changes were made. Future Hosting `org_features` seeding and POS `app_features` enforcement should use this reconciled 460-key canonical catalog and 105 submodule visibility keys.

**Checks actually run and results:**
- Automated Python referential-integrity and structure audit across all 16 `Functional Expectation.md` files:
  - Total unique owner-defined function keys: **460** across 105 submodules.
  - Same-module duplicate owner keys: **0** across all 16 modules.
  - Unmatched/missing 3-part keys in Section B, Section C/D tables, or prose: **0**.
  - Unmatched/missing 2-part submodule visibility keys: **0**.
  - Document section headings and table column structures verified unchanged across all 16 files.

**Remaining work / limitations:**
- The 460 canonical function keys and 105 submodule visibility keys remain a documentation contract until seeded into Hosting `org_features` and wired into per-submodule/per-function runtime checks in Flutter Dart code.

## 2026-11-22 — Master offline-first database architecture and additive SQLite v6

The 16 feature specifications now have an owner-by-owner database and API mapping, with one source of truth for each of 460 functions. The audit reconciled 622 Section B rows, 624 canonical references and 162 consumer placements, including two composite Branches rows. All 105 submodule visibility gates remain in the design. None of the feature specifications were modified.

- Added `.ai/Database Sync & Control Architecture.md` and `.ai/Function Backend & Database Mapping.md`. They cover branch isolation, compatible identity/amount/quantity mappings, local authorization, atomic business/audit/outbox commits, independent page/general/control channels, conflict/revision handling, offline leases, recovery, retention, API contracts and the physical schema inventories.
- Added manual MariaDB 10.11 scripts under `.ai/Hosting Database SQL/`: `create table.sql`, then `alter table.sql`. `drop table.sql` contains comments only. Export baseline: 49 real tables plus one view, excluding the phpMyAdmin view stand-in. The target retains all 49, adds 32 and adds 20 nullable fields on 9 existing tables. The administration, key-management and authentication tables explain the hosted total of 81.
- Updated `lib/core/database/database_tables.dart` and `lib/core/database/app_database.dart` for v6. Fresh initialization and v5 upgrades share the same 89 DDL statements. They add 33 tables, 3 nullable columns and 4 branch-qualified legacy UID indexes. SQLite moves from 27 base tables to 60. Existing SQLCipher setup, migration order, rows, legacy table allowlist, dirty triggers, queues and v1 network code are preserved.
- Reviewed POS baseline `39bb9938`, API `dnatechy/App_api.kallah.in` Publish `cba98244` and Admin `dnatechy/App_Kallah_Admin` Dev_v01 `7424cab0`. Published API generic push expects a probe operations array and emits receipts. Current POS sends one event and expects an uppercase APPLIED acknowledgement. The corresponding pull envelopes and cursors differ too. A versioned adapter and independent v2 sequence are prerequisites to business replication. API/Admin sources and live hosting were read-only/out of deployment scope.
- Verification: source-extracted SQLite 3.54.1 in-memory DDL smoke, fresh initialization and v5 fixture upgrade. Both produced 60 tables, integrity ok, zero FK violations, legacy sample sale and PENDING outbox row preserved on upgrade. Checked declared columns/indexes on 33 extension tables. Static hosting dependency and column checks passed; no MariaDB execution. Exact-set function mapping passed with zero missing, extra or duplicate owner keys.
- Windows host disconnected after source inspection. The focused Dart analyzer and native encrypted Android/Windows migration were not run. Continue with native verification and a separately authorized MariaDB staging run before rollout. Existing app services do not yet write the new domains. Runtime policy gating, aggregate commands, page-filtered 2-second sync, hourly branch recovery sync, atomic policy apply, signed write leases and recovery restore remain future client/API/Admin integration. No hosting deployment, binary release or device installation is implied by this source change.


## 2026-11-22 — Approved three-letter table naming and SQLite schema v7

- Owner approved the 25-table naming map documented in the companion Function Backend & Database Mapping and Database Sync & Control Architecture files. All application-owned physical SQLite and Hosting tables must use exactly three lowercase letters plus an underscore.
- SQLite schema version advances from 6 to 7. The device remains at 60 logical tables; no table is added or removed. The v7 migration renames the approved 25 local tables in place and rewrites pending `syn_queue.table_name` values from legacy names to their approved names.
- The legacy media capture trigger names are removed during migration so the next activated open installs only the new capture triggers. Existing dirty/delete protection triggers remain attached to their renamed tables; SQLite updates their table references during `ALTER TABLE ... RENAME TO`.
- Fresh installations create the v7 names directly. Existing v6 installations migrate in place without clearing data, rotating the SQLCipher key, changing the application ID, or requiring uninstall/reinstall.
- Hosting CREATE DDL uses the approved prefixes for its 16 corresponding new physical tables. Existing canonical Hosting destinations (for example `fin_cash_entries`, `ops_asset_maintenance`, `org_staff_attendance`, `ops_replica_log`, and `ops_sync_operations`) remain mapped as documented; local and hosted names need not be identical.
- Hosting SQL remains a manual deployment artifact only. No live Hosting SQL was executed, and API `Publish` / Admin `Dev_v01` were not changed.
- Basic migration coverage is added to the existing SQLite system-sync test. Native Android/Windows SQLCipher and Flutter test execution must be reported separately; do not mark them passed unless actually run.

## 2026-11-22 — V2 business replication pilot, pinned Ed25519 leases, expanded device diagnostics & WAL-safe migration backup

**Problem / Remaining gaps from `58e96e1`:**
- `lib/app.dart` did not inject a real `BusinessReplica`, `WriteLeaseAuthority`, or `DeviceCommandChannel` into `ControllingEngine`.
- Business v2 had interfaces and HTTP transport, but lacked a real domain adapter, aggregate command/applier, signed snapshot verifier, and server-negotiated epoch adoption.
- Remote device-data reads supported only `device.queue_summary`.
- `MigrationManager._backup` copied the main DB and `-wal` during `onUpgrade` without a pre-upgrade WAL checkpoint, `-shm`/`-journal` sidecar checks, length verification, or failed-backup cleanup.

**What changed (existing files only; zero new folders/packages):**
- `lib/core/common/sync/sync_policy.dart`: Added zero-dependency pure-Dart SHA-256, SHA-512, RFC 8032 Ed25519 signature verifier (`KallahCrypto`), `SignedEnvelopeVerifier` (pinned to compile-time `KALLAH_LEASE_PUBLIC_KEY_HEX`; fails closed when absent), and `WriteLeaseAuthority.pinned(...)` verifying `write1.` signed write leases offline. Updated `SyncPolicy.remoteQueries` to use `DeviceDataAccessPolicy.queriesForTable`.
- `lib/core/common/sync/business_transaction/business_transaction_engine.dart`: Added `HttpBusinessReplica.adoptEpoch(...)`, `HttpBusinessReplica.installationProof(...)`, `HttpBusinessReplica.customerPilot(...)`, `CustomerDomainAdapter` (inbound `mst_parties` upsert/soft-delete + `snap1.` signed snapshot verification/apply), and `CustomerUpsertCommand` (`LocalBusinessCommand` writing `mst_parties` + `sys_audit_events`). All unsupported business domains remain disabled.
- `lib/core/common/controlling/controlling_engine.dart`: Adopts the verified `serverEpoch` from `/api/v1/sync/v2/capabilities` on `HttpBusinessReplica` when `capabilityStatus == 'compatible'`.
- `lib/core/common/device_data_access/device_data_access_policy.dart` & `device_data_request_engine.dart`: Added `DeviceQuerySpec` registry with 3 read-only allowlisted queries (`device.queue_summary`, `device.replica_status`, `device.audit_summary` with validated optional `since_ms`), zero-write enforcement, and `HttpDeviceCommandChannel.pinned(...)` verifying `cmd1.` Ed25519 envelopes.
- `lib/core/database/app_database.dart`: Added read-only `replicaStatusSummary` and `auditEventSummary`; added pre-upgrade `PRAGMA wal_checkpoint(TRUNCATE)` in `onConfigure` before `onUpgrade` begins.
- `lib/core/common/migration_manager/migration_manager.dart`: Hardened `_backup` to record `journal_mode`, copy `''`, `'-wal'`, `'-shm'`, `'-journal'` sidecars, verify copied byte lengths, and clean up incomplete temp directories on error.
- `lib/activation/activation_service.dart` & `lib/app.dart`: Exposed `installationInstanceId()` and wired real `WriteLeaseAuthority.pinned`, `HttpBusinessReplica.customerPilot`, and `HttpDeviceCommandChannel.pinned` in `_startController` when `KALLAH_LEASE_PUBLIC_KEY_HEX` is configured (fails closed with `null` otherwise; local-first and System Sync unaffected).
- `test/device_data_request_engine_test.dart`: Added tests for `device.replica_status`, `device.audit_summary`, cross-language Python-signed Ed25519 `write1.` verification + tamper rejection, and `CustomerUpsertCommand` + `BusinessTransactionEngine.commit`.

**Cross-project dependency (API `Publish`):**
- Companion API changes in `dnatechy/App_api.kallah.in` (`Publish`) implement `GET /api/v1/sync/v2/capabilities`, `POST /api/v1/sync/v2/commands`, `GET /api/v1/sync/v2/changes`, `POST /api/v1/sync/v2/checkpoints`, `GET /api/v1/sync/v2/snapshot`, `signed_write_lease` in `GET /api/v1/devices/system-sync`, and device command inbox routes (`/api/v1/device-data/requests*`, `/api/v1/devices/commands*`).
- Build-time `KALLAH_LEASE_PUBLIC_KEY_HEX` (matching API `KALLAH_LEASE_PRIVATE_KEY_HEX`) is required to enable v2 writes and remote device commands at runtime.
- Admin `Dev_v01` was not modified.

**Checks run:**
- `flutter analyze` on all 9 modified Dart files: 0 errors, 0 warnings.
- `flutter test test/device_data_request_engine_test.dart test/sqlite_system_sync_test.dart`: all passed (2/2 in `device_data_request_engine_test.dart`, 9/9 in `sqlite_system_sync_test.dart`).

**Remaining work / limitations:**
- Only the `customer` domain adapter is enabled in v2; all other business domains remain disabled until their validated adapters are built.
- Live Hosting SQL (`ops_device_commands` additive table), Hosting API deployment, release builds with `KALLAH_LEASE_PUBLIC_KEY_HEX`, and native Android/Windows SQLCipher device UAT remain separate steps.

### 2026-11-22 — Fix System Sync SQLite persistence for Hosting `org_modules`, `business`, and write-lease isolation

**Problem:**
After POS activation, only `app_settings` (`tenant.name` from `/api/v1/devices/status`) and `org_branches` updated, while `org_devices`, `org_users`, `org_user_branches`, `app_modules`, `app_features`, and `plan` were not populated. Investigation found:
1. API `Publish` (`app/modules/devices/system_sync.py`) threw HTTP 500 (`NameError: name '_revision' is not defined`) on every `/api/v1/devices/system-sync` request due to deleted helper functions in commit `095c465`.
2. In POS `system_sync_engine.dart`, any `writeLeases!.validate(...)` exception aborted the entire `syncNow()` call before `applySystemRoster`, `applySystemCatalog`, and `applySystemPlan` ran.
3. POS `system_sync_engine.dart` ignored `data['business']` (`tenant_name`), `app_database.dart` ignored Hosting-owned `group_key`/`icon_key`/`display_order` from `org_modules`, and `app.dart` `_reloadSystemModules()` did not refresh `_businessName`.

**What changed:**
- `lib/core/database/app_database.dart`: Added `applySystemBusiness(...)` reusing existing `app_settings` (`TENANT` / `tenant.name`); updated `applySystemCatalog(...)` to validate and persist Hosting-owned `group_key`, `icon_key`, `display_order`, and `title` from `org_modules` while preserving backwards compatibility with legacy snapshots.
- `lib/core/common/sync/system_sync/system_sync_engine.dart`: Parsed and persisted `data['business']`; isolated `writeLeases!.validate(...)` inside a `try/catch` so an invalid/mismatched offline write lease fails closed for offline writes without aborting System Sync catalog/roster/plan persistence.
- `lib/app.dart`: Refreshed `_businessName` from `_provider.read('business')` inside `_reloadSystemModules()`.
- `test/sqlite_system_sync_test.dart`: Added end-to-end `SystemSyncEngine.syncNow()` test verifying actual SQLite rows across `org_branches`, `org_devices`, `org_users`, `org_user_branches` (`SENIOR_EMPLOYEE`), `app_modules`, `app_features`, and `app_settings` (tenant name, plan, plan limits), plus module visibility and submodule permissions even when `signed_write_lease` fails validation.

**Checks run:**
- `flutter analyze`: 0 errors, 0 warnings.
- `flutter test test/sqlite_system_sync_test.dart`: 12/12 PASS.

**Remaining work / limitations:**
- Deploy API `Publish` fix to Hosting first, then rebuild/install POS on device/emulator and verify live activation and System Sync acceptance.



## 2026-11-22 — Authenticated current-user identity separated from device assignment

- Activation already authenticated a branch user and Hosting returned `user_id` / `role_code`, but Flutter did not retain those fields. The local roster also exposed the device's Admin-assigned user role through `readCurrentDeviceRole()`, which is not necessarily the employee currently authenticated on that POS.
- API activation already returns the authenticated user ID and role; authenticated device status now returns a compact `current_user` projection when session actor fields are available. System Sync returns the authenticated `current_user.user_id` and current branch `role_code` on every response, even when the catalog revision is unchanged. The role is checked against the same active branch roster and API session; no client-selected identity or new SQL table is introduced.
- POS `ActivationSession` securely retains `userId` and `roleCode`. Session status refresh updates the role from Hosting while rejecting a different authenticated user. Existing encrypted SQLite manager receives the session user ID; `AppDatabase.readCurrentUser()` / `readCurrentUserRole()` read that user's active `org_user_branches` row. Device assignment remains separately available through `readCurrentDeviceRole()`.
- System Sync validates the response actor against the activation session and local DB scope, applies the existing branch roster atomically, then checks the current user's local role. Module/feature decisions remain the Hosting policy result for the authenticated user; device assignment does not grant that user's permissions.
- Regression coverage distinguishes an Owner assigned to the tablet from a Manager logged in to the same tablet, checks secure-session persistence, current-user API snapshots/status, and the end-to-end senior-employee roster mapping.
- No new files/folders, physical tables, SQLite schema version change, live Hosting SQL, Admin changes, or deployment. Existing API tests and POS focused Flutter tests are the required verification; CI/device execution must be reported separately.

## 2026-11-23 — Complete Administration Module implementation (7 submodules + Owner Device Management)

**Problem / Goal:**
- Replace the 5 Administration submodule placeholders (`access_security`, `license_devices`, `business_settings`, `backup_sync`, `system_maintenance`) and expand `overview` and `data_management` into a complete, production-oriented Administration module covering all 49 canonical `admin.*` function keys documented in `.ai/Function Backend & Database Mapping.md` and `.ai/Database Sync & Control Architecture.md`, plus Owner Device Management with dynamic plan device quota enforcement.
- Strictly zero new files, zero new folders, zero new SQLite tables, zero new feature keys, and zero edits to `App_api.kallah.in`, `App_Kallah_Admin`, or live Hosting DB.

**What changed (existing files only):**
- `lib/core/common/sync/system_sync/system_sync_engine.dart`: Added read-only runtime getters (`lastCheckedAt`, `catalogRevision`, `noticesRevision`, `installedVersion`, `installedBuildNumber`, `cachedNotices`).
- `lib/core/common/controlling/controlling_engine.dart`: Exposed read-only runtime getters (`lastSystemSyncAt`, `systemCatalogRevision`, `installedVersion`, `installedBuildNumber`, `cachedNotices`).
- `lib/core/database/app_database.dart`: Exposed read-only `databasePath` getter (SQLCipher key remains private).
- `lib/features/administration/data_import_service.dart`:
  - Added atomic `sys_audit_events` commit logging and pre-open identity guard in `DataImportService`.
  - Added unified `AdministrationService` + `AdminFunctionKeys` (all 49 canonical `admin.*` keys) + typed models (`AdminPolicySnapshot`, `AdminActorContext`, `AdminFeatureRecord`, `AdminBusinessSettings`, `AdminSessionSecurityPolicy`, `AdminBackupRecord`, `AdminRestorePreviewResult`, `AdminDataQualityIssue`, `AdminExportResult`, `AdminTempCachePreview`, `AdminIntegrityResult`, `AdminAccessDeniedException`).
  - Implemented fail-closed role/plan/module/function/Owner-device verification, Owner Device Management (`requestPrepareStaffDevice`, `requestDeviceReassignment`, `requestDeviceRevocation`, `requestLicenseRotation`) using dynamic `plan.import_limits['devices']` (never hardcoded), role/function permission policy requests bounded by plan ceiling (`submitRolePermissionPolicyRequest`), session timeout & OS step-up auth (`saveSessionSecurityPolicy`, `authenticateStepUp`), secret-redacted audit logs (`loadAuditLogs`, `redactSecrets`), redacted CSV/Excel exports & data quality scanner (`exportDataset`, `loadDataJobHistory`, `scanDataQuality`), branch vs device-local business settings (`saveBusinessSettings`, `restoreBusinessSettingsDefaults`, `validateBusinessSettings`), WAL-checkpointed encrypted SQLCipher backups + SHA-256 restore eligibility preview + retention pruning (`createEncryptedBackup`, `previewBackupRestore`, `saveBackupRetentionAndPrune`, `runDatabaseIntegrityCheck`), and safe KALLAH-only temp cache cleanup + catalog change requests (`previewTempCacheCleanup`, `executeTempCacheCleanup`, `requestCatalogChange`).
- `lib/features/administration/overview_page.dart`: Live system status summary, sync attention card, license & dynamic device quota attention card, and permission-filtered shortcuts preserving `ValueKey('admin-overview-page')` and `ValueKey('admin-overview-open-<id>')`.
- `lib/features/administration/data_management_page.dart`: Segmented view preserving existing `DataImportPage` (Import) alongside redacted Export & Job History, non-destructive Data Quality Review, and v2 Onboarding Mapping status.
- `lib/features/administration/access_security_page.dart`: Actor & write-lease posture, synced branch roster & searchable function permission matrix with reason codes, Owner-gated role/function policy change dialog, session timeout & OS step-up policy controls, pending critical change approvals (`ops_work_items`) with cancel + Admin OTP Recovery handoff, and filterable secret-redacted `sys_audit_events` viewer.
- `lib/features/administration/license_devices_page.dart`: Synced plan summary & dynamic resource limits, dynamic device quota progress bar (`active + pending / plan_limit`), Owner Device Management controls (Prepare Staff Device, Reassign Staff, Revoke Device with OS step-up auth, License Key Rotation), authorized branch device list, signed lease health, and pending device requests.
- `lib/features/administration/business_settings_page.dart`: Read-only synced branch identity, branch-scoped GST/tax/currency, financial period, invoice numbering with live sample preview, receipt template with live mini-receipt preview, device-local bill printer & barcode label printer (`app_settings` `APP` scope with `suppressPush: true`), locale/validation, and Restore Safe Defaults.
- `lib/features/administration/backup_sync_page.dart`: Encrypted SQLCipher local backup creation, DB integrity check, retention selector, SHA-256 restore eligibility preview & encrypted copy export (keys never exported), BusinessSync queue/replica command/checkpoint diagnostics + ControllingEngine retry (`SyncChannel.outbox`, `SyncChannel.recovery`), SystemSync status, and sync conflict review.
- `lib/features/administration/system_maintenance_page.dart`: Installed app version & Hosting update/notice handling, DB integrity & storage diagnostics, safe KALLAH temp cache preview & cleanup, module catalog viewer with Owner change request, and searchable feature catalog with reason codes.
- `lib/features/administration/administration_page.dart` & `lib/app.dart`: Preserved UI Kit Template 04 (`UiSubModuleStyle.underlinedTabs`, `reorderable: false`, 7 fixed tabs) and wired optional `controller`, `notices`, `appVersion`, `onRequestRecovery`, and `onInstallUpdate` into `AdministrationPage`.
- `test/sqlite_system_sync_test.dart`: Added `AdministrationService` unit test (49 keys, Owner Device Management, dynamic quota enforcement, non-owner denial, branch vs device-local settings, redacted exports & secret redaction, encrypted backup + restore preview, safe temp cache cleanup) and `AdministrationPage` Template 04 widget navigation test.

**Cross-project dependencies (API `Publish` — NOT modified without approval):**
- Staging/validation/auditing of Owner Device Management and role/function policy requests (`ops_work_items` + `sys_audit_events`) works locally on POS, but end-to-end Device A -> Hosting -> Device B replication requires companion Hosting API endpoints on `App_api.kallah.in` (`Publish`):
  1. Publish explicit owner device designation (`security.owner_device_id`) in `GET /api/v1/devices/status` and `GET /api/v1/devices/system-sync`.
  2. Add POS Owner-authenticated endpoints: `POST /api/v1/devices/owner/enroll`, `POST /api/v1/devices/owner/<id>/assign`, `POST /api/v1/devices/owner/<id>/revoke`, `POST /api/v1/devices/owner/license-rotate`, and `POST /api/v1/devices/owner/permissions`.
  3. Enable Hosting Business Sync v2 adapters for `ops_branch_settings` and `ops_work_items` (currently `customer` only).

**Checks actually run:**
- `dart format` on all 8 Administration UI files: clean.
- `flutter analyze --no-fatal-infos` on all modified core, app, administration, and test files: **0 errors, 0 warnings**.
- `flutter test test/sqlite_system_sync_test.dart`: **15/15 passed** (including the 2 new Administration service & Template 04 UI tests).
- Note on pre-existing environment test behavior: `test/widget_test.dart` tests that call async `Directory.systemTemp.createTemp(...)` directly inside `testWidgets` (including untouched `SQLite menu label and disable state are reflected in the drawer` and `Administration uses Template 04 with seven fixed pages`) stall in FakeAsync on Windows; equivalent Template 04 navigation verification passed in `test/sqlite_system_sync_test.dart` using `createTempSync`/`deleteSync`.
- Physical Android/Windows device acceptance and Hosting deployment were not executed in this task.

## 2026-11-23 — Administration Phase 1: Live Hosting Integration, Business Sync v2 Adapters & Safe Encrypted Restore

**Problem / Goal:**
- Replace local-only staging in the POS Administration module with live Hosting API integration across all 7 submodules, add Business Sync v2 adapters for `branch_settings` and `work_items`, persist Hosting `owner_device_id` and `branch_settings` through SystemSync, and complete actual safe encrypted SQLCipher backup restore (with pre-restore safety backup, WAL checkpoint, integrity + FK verification, and automatic rollback).
- Strictly reuse existing files, tables, and canonical function keys (zero new files, zero new folders, zero new tables, zero new feature keys).

**What changed (existing POS files only):**
- `lib/core/database/app_database.dart`: Added `applySystemAdminSync({ownerDeviceId, branchSettings, transaction})` writing `security.owner_device_id` and allowlisted `admin.business.*` / `admin.security.session_policy` into `app_settings` (`BRANCH`, `SYNCED`) with outgoing PUSH suppressed.
- `lib/core/common/sync/system_sync/system_sync_engine.dart`: Parsed `owner_device_id` and `branch_settings` from `GET /api/v1/devices/system-sync` and persisted them atomically via `applySystemAdminSync`.
- `lib/core/common/controlling/controlling_engine.dart`: Enabled Business Sync v2 whenever `infrastructure.serverDomains.intersection(replica.domains).isNotEmpty`.
- `lib/core/common/sync/business_transaction/business_transaction_engine.dart`: Added `BranchSettingsDomainAdapter` and `WorkItemsDomainAdapter` and registered `branch_settings` + `work_items` in `HttpBusinessReplica.customerPilot` and `verifySnapshot`.
- `lib/activation/activation_service.dart`: Added reusable `authenticatedJson(method, path, {query, body, operation})` with bearer auth and 1x automatic refresh on HTTP 401.
- `lib/features/administration/data_import_service.dart`:
  - Wired optional `ActivationService? api` and `ControllingEngine? controller` into `AdministrationService`.
  - Connected live Hosting calls for `saveSessionSecurityPolicy`, `fetchHostingRolePermissions`, `submitRolePermissionPolicyRequest`, `requestPrepareStaffDevice`, `requestDeviceReassignment`, `requestDeviceRevocation`, `requestLicenseRotation`, `saveBusinessSettings`, `restoreBusinessSettingsDefaults`, `requestCatalogChange`, and `consumeLastOwnerApiResult()`.
  - Implemented `restoreEncryptedBackup(candidate, {allowWithPendingSync, backupDirOverride})` with SHA-256/scope/schema verification, automatic pre-restore safety backup, `PRAGMA wal_checkpoint(TRUNCATE)`, `database.close()`, WAL/SHM/journal cleanup, `.prerestore.bak` rollback protection, reopen + `PRAGMA integrity_check(1)` + `foreign_key_check`, and `RESTORE_ENCRYPTED_BACKUP` audit logging.
- `lib/app.dart`, `lib/features/administration/administration_page.dart`, `access_security_page.dart`, `license_devices_page.dart`, `business_settings_page.dart`, `backup_sync_page.dart`, `system_maintenance_page.dart`:
  - Passed `_activationService` (`api`) and `_controller` through `AdministrationPage` into all live Administration submodules.
  - Updated `AccessSecurityPage` permission dialog to fetch live Hosting role/feature permissions via `fetchHostingRolePermissions` (with offline local fallback) and refresh sync after apply.
  - Updated `LicenseDevicesPage` to display copyable one-time enrollment / rotated license key dialogs from `consumeLastOwnerApiResult()` (never persisted in plaintext) and refresh sync after Owner device actions.
  - Updated `BackupSyncPage` restore preview dialog with OS step-up auth (`authenticateStepUp`), explicit unsynced-work confirmation checkbox when pending local changes exist, and live `restoreEncryptedBackup(...)` execution.
- `test/sqlite_system_sync_test.dart`: Added tests verifying `SystemSyncEngine` persistence of `owner_device_id` + `branch_settings`, full round-trip `restoreEncryptedBackup(...)`, and `BranchSettingsDomainAdapter` + `WorkItemsDomainAdapter`.

**Cross-project dependency (API `Publish` — completed & pushed):**
- Companion API changes are committed and pushed in `dnatechy/App_api.kallah.in` (`Publish`) at commit `6337d6402c5a6706a1c2af99493877a63e133f11` (zero new SQL migrations; all tables already exist in Hosting schema).
- Admin `Dev_v01` was not modified.

**Phase 1 verification status:**
- `dart format` on modified Administration UI files: clean.
- `flutter analyze --no-fatal-infos` on all modified POS files: **0 errors, 0 warnings**.
- `flutter test test/sqlite_system_sync_test.dart`: **18/18 passed** (including `SystemSyncEngine` `owner_device_id` + `branch_settings` persistence, `AdministrationService.restoreEncryptedBackup` round-trip restore + safety backup + audit logging, and Business Sync v2 `BranchSettingsDomainAdapter` + `WorkItemsDomainAdapter`).
**Phase 2 live emulator & Windows verification (2026-11-23):**
- **Hosting API (`Publish` `6337d64`)** confirmed deployed and healthy (`GET /api/v1/health` -> `ok`, `GET /api/v1/sync/v2/capabilities` -> `AUTH_REQUIRED`).
- **Emulator identities verified (`adb install -r` preserving activated sessions):**
  - `emulator-5556`: `User 2071 (OWNER)` on `Device #2023` (`android`), Tenant `930102` (`Ponmalar Bakery`), Branch `2015` (`Ponmalar Bakery — Lingam Nagar (LN)`), Plan `Diamond` (`5 / 6` devices), Signed Write Lease `ed25519:332bd61f30f9684b` active. Hosting `owner_device_id` resolved to `Device #2019` (`windows`, earliest active Owner device), so `Device #2023` correctly enforced secondary-Owner fail-closed protection (`Another device is designated as the primary Owner device for this branch`) for Owner-device-only actions (`Prepare Staff Device`, `Request Policy Change`, `Reassign`, `Revoke`, `License Rotation`).
  - `emulator-5554`: `Senior Employee`, `Ponmalar Bakery`, `Administration` module hidden from navigation by Hosting role policy.
- **Fixes discovered & applied during live emulator UAT:**
  - `lib/features/administration/administration_page.dart` & `lib/features/administration/data_import_service.dart`: Matched canonical 3-part `admin.<submodule>.open` keys (and safe module-level fallback when Hosting enables `administration` without seeding explicit submodule-open rows) so all 7 Administration tabs render on Android instead of blank `SizedBox.shrink()`.
  - `lib/features/administration/data_import_service.dart`: Added `OWNER_WITHIN_PLAN_BRANCH`, `ROLE_GRANTED`, `MANAGER_GRANTED`, and `DEVICE_GRANTED` to `explainReasonCode()` so enabled features do not display `"Access denied..."`.
  - `lib/features/administration/backup_sync_page.dart`: Moved `Preview Restore` and `Export` buttons below the backup `ListTile` for reliable mobile touch targets.
- **Live workflows verified on `emulator-5556`:**
  - All 7 Administration submodules rendered and navigated cleanly.
  - `Business Settings` -> `Save Invoice Numbering` (`PUT /api/v1/devices/branch-settings`) succeeded live against `api.kallah.in` (`Invoice numbering saved and audited.`).
  - `Backup & Sync` -> `Create Encrypted Backup` (`1.50 MB`, SHA-256 `eeed71cf5ff9...`) and `Preview Restore` (`SHA-256 Verified: YES`, `Scope Binding Match: YES`, `Schema Compatible: YES`) succeeded; `Restore This Backup` enforced OS step-up auth (`local_auth` failed closed on emulator without OS lock screen).
- **Remaining Phase 2 limitation:** Because `Device #2019` (not `emulator-5556` `Device #2023`) is the designated primary Owner device on Hosting for Branch `2015`, live Owner-device-only mutations (enrolling/revoking a test staff device, rotating license key, and updating `SENIOR_EMPLOYEE` role permissions from `emulator-5556`) are blocked by design (`403 OWNER_DEVICE_REQUIRED`) until `Device #2023` is designated as `security.owner_device_id` on Hosting or executed from `Device #2019`. Also, `KALLAH_LEASE_PUBLIC_KEY_HEX` must be passed via `--dart-define` in release/pilot builds to enable Business Sync v2 writes at runtime.

## 2026-11-23 — Configurable Single/Multiple Owner Device Policy & Fail-Closed Canonical Write Permissions

**Problem / Goal:**
- Support Hosting-governed Single (default) and Multiple (Admin-approved) POS Owner Device Policy across System Sync, SQLite persistence, `AdministrationService`, `LicenseDevicesPage`, and `AccessSecurityPage`.
- Fix fail-open canonical write permission checks so missing or disabled canonical `admin.*` function grants never authorize protected writes.
- Auto-refresh `LicenseDevicesPage` and `AccessSecurityPage` on `AppDataProvider.shared.catalogChanges`.

**What changed (existing POS files only):**
- `lib/core/database/app_database.dart` & `lib/core/common/sync/system_sync/system_sync_engine.dart`: Parsed and persisted `owner_device_policy` (`device_id`, `mode`, `additional_owner_device_ids`, `authorized_owner_device_ids`, `config_version`, `updated_at_ms`) into `app_settings` (`BRANCH`, `security.owner_device_id`, `SYNCED`, PUSH suppressed).
- `lib/features/administration/data_import_service.dart`:
  - Extended `AdminActorContext` with `ownerPolicyMode`, `primaryOwnerDeviceId`, and `authorizedOwnerDeviceIds`.
  - Updated `loadPolicy()` to enforce Single mode (Primary Owner only) and Multiple mode (explicitly approved Owner devices only; Owner role alone is never sufficient).
  - Updated `AdminPolicySnapshot.denialReasonCode()` to fail closed (`ROLE_GRANT_REQUIRED`) for protected writes when canonical 3-part `admin.*` keys exist and the requested key is missing, and to block non-Owner writes from broad `admin.view` alone in legacy catalogs.
- `lib/features/administration/license_devices_page.dart` & `lib/features/administration/access_security_page.dart`: Subscribed to `AppDataProvider.shared.catalogChanges`, displayed effective Owner Policy mode, and protected all authorized Owner devices (`PRIMARY OWNER` / `AUTHORIZED OWNER`) from local revoke/reassign buttons.
- `test/sqlite_system_sync_test.dart`: Added tests verifying Single vs Multiple Owner Device Policy sync + enforcement and fail-closed canonical write permission checks.

**Cross-project dependencies:**
- Companion API changes in `dnatechy/App_api.kallah.in` (`Publish` commit `e36e2aabe62a43043da21f8881c11915f11e4b24`, deployed on `https://api.kallah.in`) and Admin Settings UI in `dnatechy/App_Kallah_Admin` (`Dev_v01` commit `18e1599b58b5e148dd8855d004b5986a1f6044d9`).

**Final Live Emulator End-to-End Verification (2026-11-23 — Multiple Owner Mode Live on Branch #2015):**
- **Additional POS fixes discovered and verified during live testing:**
  - `lib/core/common/sync/sync_policy.dart`: Set `defaultValue: 'ad7cc72aff5c543977612915f7d99b75944cf8a398439ec684dadd925fef8b59'` on `KALLAH_LEASE_PUBLIC_KEY_HEX` in `SignedEnvelopeVerifier` (matching Hosting key ID `ed25519:332bd61f30f9684b`), activating `WriteLeaseAuthority.pinned`, `HttpBusinessReplica.customerPilot`, and `HttpDeviceCommandChannel.pinned` by default.
  - `lib/features/administration/backup_sync_page.dart`: Fixed replica checkpoint display to read actual `syn_replica_checkpoints` columns `applied_seq` and `epoch`.
  - `lib/features/administration/access_security_page.dart`: Normalized Hosting `/api/v1/devices/owner/permissions` response fields (`feature_code` -> `feature_key`, `module_code` -> `module_key`, `allowed` -> `enabled`, `eligible` -> `ceiling_allowed`) in `loadRemoteMatrix()`.
  - `lib/features/administration/data_import_service.dart`: Kept `authenticateStepUp()` strictly fail-closed (never returning `true` when PIN/biometric is unconfigured or when `LocalAuthentication` throws); verified live on `emulator-5556` with Android screen-lock PIN `1234` configured via `locksettings set-pin 1234` during actual encrypted SQLCipher backup restore (`Preview Restore` -> `Restore This Backup` -> OS PIN prompt -> `seq 3` checkpoint).
- **Live Verification Evidence (`emulator-5556` Primary Owner `Device #2023` & `emulator-5554` Senior Employee `User 2074`):**
  1. **Multiple Owner Mode & Equal Authority:**
     - `emulator-5556` (`Access & Security` and `License & Devices`): Verified live System Sync output `"Owner Policy: Multiple Owner Devices · Verified Primary Owner device (Multiple Owner mode · Hosting policy)"` and `"Write Lease: Verified (ed25519:332bd61f30f9684b)"`.
     - `Device #2023 (This Device)` badged `PRIMARY OWNER` and `Device #2019 (windows)` badged `AUTHORIZED OWNER` (both protected from local `Reassign`/`Revoke`).
     - Equal Owner Administration capabilities for Primary (`#2023`) and Additional Authorized Owner (`#2019`) verified in both POS (`test/sqlite_system_sync_test.dart`, **21/21 PASS**) and API (`.ai/tests/test_operational_sync.py` `OwnerAdministrationAndSyncV2Tests`, **2/2 PASS**; `test_device_system_sync.py`, **22/22 PASS**). Note: Physical Windows `Device #2019` was not connected as a live target and was verified through API/integration tests and live Hosting policy sync on both Android emulators.
  2. **Business Sync v2 & Backup & Sync:**
     - On both `emulator-5556` and `emulator-5554`, `Backup & Sync` confirmed: `Hosting Readiness: READY · Contract: 2 · v2 Business Writes: Enabled · Enabled v2 Domains: branch_settings, customer, work_items` with active replica checkpoint `general: seq 1 (epoch 6b6ea292-8a0c-47b2-b0a8-5c47ee9626e2)`.
  3. **Live Staff Device Enrollment & Safe Test-Device Revocation (`emulator-5556` -> Hosting):**
     - Enrolled temporary staff device `CounterTest6` (`Device #2024`, `android`, `User 2073`) via `Prepare Staff Device` (`POST /api/v1/devices/owner/enroll` -> `devenroll:cd997bba79dc9a7745f50d3fd04ed7ca`), verified one-time install key dialog (`2RTU-5X7D-4Y48-G8CH`) and quota reaching `6 active + 0 pending / 6 max` (`Device limit reached for current plan (6/6)`).
     - Safely revoked **only** the newly created test device `Device #2024` (`POST /api/v1/devices/owner/2024/revoke` -> `devrevoke:6e68408e02ef0adce5f8f43c7bb431f3`), confirming quota returned to `5 active + 0 pending / 6 max` with all existing devices (`#2019`..`#2023`) untouched.
  4. **Live Role/Function Permission Update & Senior Employee Enforcement (`emulator-5556` -> Hosting -> `emulator-5554`):**
     - On `emulator-5556`, opened `Request Policy Change`, loaded live Hosting permissions for `SENIOR_EMPLOYEE`, toggled `admin.ai_voice_billing` off (`POST /api/v1/devices/owner/permissions` -> `polreq:0bd0fc87bf736a45d23468880d71b2f8`), synced `emulator-5554`, and verified `admin.ai_voice_billing` changed live on `emulator-5554` to `Access is explicitly denied for your assigned branch role. | ROLE_DENIED`.
     - Restored `admin.ai_voice_billing` on `emulator-5556` (`polreq:a00757d96f22631df4ee6502dbfab696`), synced `emulator-5554`, and verified `admin.ai_voice_billing` returned to `Allowed for your assigned branch role. | ROLE_GRANTED`.
     - Confirmed on `emulator-5554` (`User 2074 · SENIOR_EMPLOYEE`) that all Owner-only and unauthorized write actions (`Prepare Staff Device`, `Request License Rotation`, `Request Policy Change`, `Save Tax Defaults`, `Save Financial Period`) are strictly disabled (`enabled="false"`).
  5. **Live Business Settings Replication (`emulator-5556` -> Hosting -> `emulator-5554`):**
     - Updated `Rounding` from `Nearest Rupee` to `Exact Decimal` and tapped `Save Tax Defaults` on `emulator-5556`, then synced `emulator-5554` and confirmed `Business Settings` on `emulator-5554` updated live to `Rounding | Exact Decimal`.


## 2026-11-23 — Complete Inventory & Stock Module (All 37 Canonical Functions, Bi-Directional Business Sync v2 & Functional UI)

**Problem / Goal:**
- Implement 100% of all 37 canonical `inventory.<submodule>.<function>` capabilities defined in `.ai/Function Backend & Database Mapping.md`, strictly control-first (local SQLite device lock, branch/user/module/feature gating, dynamic plan limits, and Ed25519 write lease checks) and offline-first (immediate SQLCipher commit + `sys_audit_events` + `syn_replica_commands` with zero v1 `syn_queue` double-capture), paired with bi-directional Business Sync v2 adapters and functional UI across all 7 existing Inventory submodules.

**What changed (existing POS files only; zero new files, folders, tables, or migrations):**
- `lib/core/common/sync/sync_policy.dart`: Added `SyncPolicy.inventoryDomains` topological list (`inv_unit`, `inv_category`, `inv_product`, `inv_branch_item`, `inv_stock_movement`, `inv_unit_conversion`, `inv_stock_reservation`, `inv_stock_cost`).
- `lib/core/database/app_database.dart`: Added `'inventory.stock_policy'` to `applySystemAdminSync`'s `allowedSettings`.
- `lib/core/common/app_data_provider.dart`: Updated `readEnabledSubmodules` so canonical 3-part `module.submodule.<fn>` keys enable their parent submodule tab cleanly while still honoring explicit 2-part disables and failing closed when absent.
- `lib/core/common/controlling/controlling_engine.dart`: Exposed read-only `canCommitBusiness` and `replicaInstallationUid` getters.
- `lib/core/common/sync/business_transaction/business_transaction_engine.dart`:
  - Fixed `HttpBusinessReplica.domainsForPage` to strip the `'page:'` prefix sent by `ControllingEngine`.
  - Registered all 8 `inv_*` appliers and page stream dependencies (`inventory`, `sales`, `orders`, `purchase`, `returns`, `dashboard`) in `HttpBusinessReplica.customerPilot` and `CustomerDomainAdapter.verifySnapshot`.
  - Suppressed legacy v1 `syn_queue` double-capture inside `BusinessTransactionEngine.commit` during v2 `writeAggregateAndAudit`.
  - Added `'inventory.stock_policy'` to `BranchSettingsDomainAdapter.allowedKeys`.
  - Added `InventoryDomainAdapter` (all 8 inbound/snapshot SQLite appliers with FK/UID resolution and SQLite `inv_stock_movements` CHECK constraint preservation) and `InventoryBusinessCommand` (`LocalBusinessCommand`).
- `lib/features/inventory/inventory_service.dart`:
  - Added `InventoryFunctionKeys` (all 37 unique canonical keys), `InventoryStockPolicy`, `InventoryPolicySnapshot` (live SQLite checks for `org_branches`, `org_devices` lock, `org_users`/`org_user_branches`, `app_modules`, `app_features`, `app_settings` plan limits & stock policy, and `sys_policy_leases`), and enriched `InventorySnapshot`.
  - Implemented all 37 backend operations offline-first + v2-synced: Overview KPIs & cost-layer valuation; Product CRUD, canonical `lookupProducts`, barcode label preview, granular selling/cost price & reorder threshold, one-time `OPENING` stock + cost layer, soft activate/deactivate lifecycle; Nested Categories with cycle detection, Unit CRUD & precision validation (`validateQtyForUnit`), rational `mst_unit_conversions` CRUD & exact integer conversion (`convertQuantityMilli`), `lookupCategoriesAndUnits`; Stock Balance on-hand/reserved/sellable, `inv_stock_reservations` reserve/release/consume, `checkSaleAvailability`, `checkAvailableToTransfer`, `listNegativeStockAttention`; Physical Count & Adjustment with `expectedBalanceMilli` stale-count protection, `ops_work_items` supervisor approval staging/decision, and `saveStockPolicy`; Unified idempotent Stock Ledger contracts (`recordSalePost`, `recordPurchaseReceipt`, `recordSaleReturn`, `recordPurchaseReturn`, `recordTransferOut`, `recordTransferIn`, `postIdempotentMovement`), automatic `inv_stock_cost_entries` cost layers, paginated `loadLedgerPage`, and `loadMovementSourceDocument` drill-down; Reorder Alerts `buildReplenishmentHandoff` reading `sup_catalog_lines` + `mst_parties` + `ops_document_steps`/`ops_step_lines`.
- `lib/app.dart`, `lib/features/inventory/inventory_page.dart`, and all 7 submodule pages (`inventory_overview_page.dart`, `inventory_products_page.dart`, `inventory_categories_units_page.dart`, `inventory_stock_balance_page.dart`, `inventory_count_adjustment_page.dart`, `inventory_stock_ledger_page.dart`, `inventory_reorder_alerts_page.dart`):
  - Passed `_controller` into `InventoryPage`, added live `catalogChanges` reload & device-lock fail-closed banner, cross-tab handoffs, and basic functional UI wiring all 37 canonical Inventory functions with strict per-function permission gating.
- `test/inventory_module_test.dart`: Added real SQLCipher tests covering all 37 keys, device lock/expired lease/granular feature deny/plan quota fail-closed gates, full offline workflow across all 7 submodules, Device A -> Device B v2 sync round-trip with zero v1 `syn_queue` double-capture, and widget tests.

**Companion API dependency (`dnatechy/App_api.kallah.in` `Publish`):**
- All 8 `inv_*` Business Sync v2 Hosting adapters + `inventory.stock_policy` System Sync support implemented and verified (**35/35** API unit tests pass). Zero SQL migrations required.

**Verification executed:**
- `flutter analyze --no-fatal-infos` on all modified POS files: **0 errors, 0 warnings**.
- `flutter test test/inventory_module_test.dart test/sqlite_system_sync_test.dart test/device_data_request_engine_test.dart`: **28/28 PASS** (all 7 `inventory_module_test.dart` tests + 21 existing sync/admin/device-command tests).
- Hosting live deployment (`Publish` pull + Passenger restart) and live two-device emulator UAT remain operator-triggered next steps after push.

**Live Two-Emulator End-to-End Verification (2026-11-23 — Hosting `Publish` `01c782a` live on `https://api.kallah.in`):**
- **Live Hosting v2 capabilities confirmed on `emulator-5556` (`Backup & Sync`):** `Hosting Readiness: READY · Contract: 2 · v2 Business Writes: Enabled · Enabled v2 Domains: branch_settings, customer, inv_branch_item, inv_category, inv_product, inv_stock_cost, inv_stock_movement, inv_stock_reservation, inv_unit, inv_unit_conversion, work_items`.
- **Live UAT fixes discovered & verified on both emulators (`emulator-5556` Owner `Device #2023` & `emulator-5554` Senior Employee `User 2074`):**
  1. `lib/core/common/sync/business_transaction/business_transaction_engine.dart`: Set `HttpBusinessReplica.customerPilot` `byteLimit` to `1024 * 1024` (matching `BackendTransport.exchange`'s 1 MiB ceiling; previously `2 * 1024 * 1024` caused `StateError('Invalid authenticated exchange')`).
  2. `lib/features/inventory/inventory_page.dart` & `inventory_service.dart`: Used `InventoryPolicySnapshot.enabledTabIds()` directly and checked for >= 10 canonical 37-key matches before locking out legacy `org_features` catalogs so all 7 Inventory tabs (`Overview`, `Products`, `Categories & Units`, `Stock Balance`, `Count & Adjust`, `Stock Ledger`, `Reorder & Alerts`) render on both Owner and Senior Employee devices even before Hosting's `org_features` table is migrated.
  3. `lib/core/common/controlling/controlling_engine.dart` & `lib/features/administration/backup_sync_page.dart`: Logged and surfaced `Sync Hold` diagnostics in `Backup & Sync`.
- **Live Bi-Directional Sync Proven:** Created Unit `PCS` (`Pieces · up to 3 decimals`) offline-first on `emulator-5556` (Device A), synced to live Hosting `https://api.kallah.in` via Business Sync v2, synced `emulator-5554` (Device B), and verified `Pieces (PCS · up to 3 decimals)` appeared live in `Categories & Units` on `emulator-5554`.

## 2026-11-24 — Shared output engines and focused implementation review

The owner requested review against the two mapping documents and common engines for images, printing, sharing, scanning and code creation. Baseline was POS fd6ed4b8 on v1.0.1 with a clean checkout. This update covers the shared foundation and selected module entry points. The 460 mapped functions require further domain review before a full-product completion claim.

Implemented common paths

- lib/core/common/print/print_engine.dart generates bounded table PDFs, uses native Flutter shaping for Tamil and other non-ASCII text, opens PDF preview, saves through the file picker, and invokes the OS print dialog. The owner supplies a permission callback checked again at output.
- lib/core/common/barcode/barcode_engine.dart generates actual Code 128, checked EAN-13 and QR labels with bounded copies. It rejects linear codes whose bars are too narrow for the selected paper.
- lib/core/common/scan/scan_engine.dart provides Android camera decoding and manual/USB/Bluetooth keyboard input. Leading zeroes survive, embedded control characters and oversized payloads are rejected, and scans return a string for module-owned lookup. Camera work follows lifecycle transitions. Windows uses keyboard scanners.
- lib/core/common/document_share/document_share_engine.dart reuses existing WhatsApp/Instagram Android adapters and system sharing. Windows uses the OS share fallback. Receipt images require a single-page PDF. Multi-page invoices use the complete PDF. Composer opening supplies no delivery confirmation.
- lib/core/common/image_process/image_process_engine.dart validates images before publishing, bounds bytes/pixels, disposes image resources, serializes writes per entity, publishes complete generations through a manifest and prunes obsolete generated files. New UID encoding prevents colon/underscore collisions. Existing image folders remain readable. Draft promotion completes the destination before clearing its source.

Correctness corrections

- ModuleFoundation used nonexistent v7 outbox columns (operation_uid, function_code, body_sha256, created_at_ms) and omitted local_seq. Its local-only path now commits the business change, audit and a valid hashed HELD command atomically while suppressing duplicate legacy row events. Held records require an authorized reconciliation path before transmission. A live controller with missing write authority rejects protected writes.
- Missing device/module, inactive or missing actor assignment, and disabled parent gates deny access. Explicit child grants cannot override disabled submodules. Lease lookup is actor-scoped and write functions require exact lease membership. Policy is re-read inside the SQLite transaction.
- Decimal parsing uses integer arithmetic. CSV exports quote carriage returns, sanitize file prefixes and neutralize formula-like text.
- Sales, Orders, Assets and Reports constants now reference existing catalog keys. Reports reloads data/permissions for export and limits visible/exported metrics by granted report functions. Sales less purchases and expenses is labelled accordingly.
- Additional unapproved runtime constants in other services are listed below. Mapping a read permission to a financial write requires domain review.

Module connections

- Sales billing uses exact scan resolution and rejects ambiguous matches. Posted invoice output reloads the protected branch invoice before PDF, print, WhatsApp, system sharing or Instagram receipt output.
- Inventory replaces decorative pipe characters with a real barcode/QR PDF, adds camera/hardware lookup and product image sharing. Label/image output uses inventory.products.product_lifecycle. Lookup uses inventory.products.product_lookup.
- Assets reuses the composer under assets.asset_register.qr_label with QR initially selected.
- Orders prints a current kitchen order copy under orders.kitchen.generate_kot. Immutable versioned KOT dispatch history requires further domain work.
- Reports offers PDF preview/print/share under reports.report_studio.export_pdf. Definition editing uses reports.report_studio.pivot_table.

Dependencies and platform scope

- Added mobile_scanner 7.5.0 and printing 5.14.3. Printing stays below 5.15 because the existing Excel importer requires XML 6 while printing 5.15 requires PDF/XML 7.
- Android declares camera permission and an optional camera feature. Camera access begins when the user chooses it.
- Updated generated Windows printing registration.
- API Publish, Admin Dev_v01 and Hosting were outside the edit scope. This update supplies POS-local output services and introduces no server endpoint or physical table.
- Physical printer/camera acceptance, Instagram/WhatsApp composer behavior and native language-font rendering remain device checks. Transport-specific Bluetooth/ESC-POS/ZPL drivers require reviewed implementation. The implemented OS print path uses installed print services/drivers.

Basic verification

Formatting, targeted analysis and essential common-engine tests are recorded in the delivery commit. The old Sales widget-test file contains constructor contracts predating current Antigravity widgets and needs fixture maintenance before it can serve as a regression gate.

Remaining runtime function-key reconciliation (updated after three-module correction)

95 identifiers remain across six modules.

- lib/features/branches/branches_service.dart — branches.branch_configuration.view, branches.branch_management.list, branches.branch_performance.summary, branches.overview.open, branches.staff_allocation.list, branches.stock_transfer.create, branches.stock_transfer.list
- lib/features/cash/cash_service.dart — cash.audit.export, cash.audit.list, cash.overview.balance, cash.overview.kpis, cash.overview.quick_actions, cash.payments.confirm_upi, cash.payments.filter, cash.payments.list, cash.payments.record, cash.reconciliation.approve, cash.reconciliation.count, cash.reconciliation.variance, cash.register.cash_in, cash.register.cash_out, cash.register.close, cash.register.status, cash.shifts.handover, cash.shifts.list, cash.shifts.summary, cash.transfers.bank_deposit, cash.transfers.list, cash.transfers.safe_drop
- lib/features/employees/employees_service.dart — employees.attendance_shifts.list, employees.attendance_shifts.punch, employees.documents_history.list, employees.incentives_performance.list, employees.leave_management.apply, employees.leave_management.decide, employees.leave_management.list, employees.overview.open, employees.salary_payroll.list, employees.salary_payroll.post, employees.staff_directory.list, employees.staff_directory.profile
- lib/features/purchase/purchase_service.dart — purchase.history.detail, purchase.history.export, purchase.history.list, purchase.invoices.list, purchase.invoices.payable, purchase.invoices.post, purchase.orders.cancel, purchase.orders.create, purchase.orders.edit, purchase.orders.list, purchase.overview.kpis, purchase.overview.pending, purchase.overview.quick_actions, purchase.planning.approve, purchase.planning.draft, purchase.planning.suggestions, purchase.receipts.cost_layer, purchase.receipts.list, purchase.receipts.post
- lib/features/returns/returns_service.dart — returns.approvals_disputes.decide, returns.approvals_disputes.dispute, returns.approvals_disputes.list, returns.damaged_items.list, returns.damaged_items.log, returns.damaged_items.quarantine, returns.damaged_items.write_off, returns.exchanges.create, returns.exchanges.list, returns.history.audit, returns.history.detail, returns.history.export, returns.history.list, returns.overview.kpis, returns.overview.quick_actions, returns.overview.recent, returns.refunds.credit_note, returns.refunds.history, returns.refunds.process, returns.sales_returns.create, returns.sales_returns.list, returns.sales_returns.restock
- lib/features/credit_dues/credit_dues_service.dart — credit.accounts.create, credit.accounts.limit, credit.accounts.list, credit.collections.list, credit.collections.record, credit.due_management.overdue, credit.follow_up.log, credit.overview.aging, credit.overview.kpis, credit.settlements.list, credit.settlements.post, credit.supplier_dues.list, credit.supplier_dues.pay


Final basic-check results for this checkpoint

- Dependency resolution passed with exactly three added packages (mobile_scanner, printing and its pdf_widget_wrapper dependency). Existing PDF/Excel versions were retained.
- Dart formatting passed on the modified source and focused test file.
- Targeted Dart analysis passed with zero errors and zero warnings. Six informational style findings remain in existing Sales/Inventory expressions.
- flutter test --no-pub --reporter expanded test/common_engines_test.dart passed all 3 focused tests. Coverage includes EAN checksum/label PDF, mixed Tamil text PDF construction, scanner normalization, exact decimal conversion, invalid image replacement, media UID separation, transactional business/audit/held outbox, rollback and parent/actor denial.
- The PDF library emits its general Helvetica Unicode diagnostic while constructing default themes. Non-ASCII document content is rendered through the bounded local Flutter text path. Native glyph/print acceptance remains a device check.
- git diff --check passed at delivery.
- Native Android/Windows builds, printer output, camera hardware and external composer delivery require separate acceptance. This task ran basic source and focused local checks.

## 2026-11-24 — Three-module runtime reconciliation: Customers, Suppliers, Expenses

Owner request: complete three of the nine services identified in the preceding
runtime-key review. Selected the existing Customers, Suppliers and Expenses
flows. This checkpoint reconciles their runtime registries and repairs the
reachable local flows. A registry of 27/25/25 approved identifiers is not proof
that all 77 mapped capabilities have shipped.

Implemented and corrected

- CustomersFunctionKeys now contains exactly the 27 existing catalog identifiers.
  Supplier and Expense registries each contain their exact 25 identifiers.
  Removed 63 invented identifiers (27 Customer, 24 Supplier, 12 Expense).
  UI tabs, buttons, KPIs and services use the relevant owner action.
- ModuleFoundation reuses one branch-party lifecycle. Normalize local Indian
  phones to +91, validate supplied GSTIN, flag branch phone/GSTIN duplicates,
  preserve BOTH identity, require the shown row_version for edits, and preserve
  historical references through soft activation/deactivation. Only a master
  physically owned by this branch can be edited here. A tenant-wide NULL-branch
  party is readable only through an explicit active, effective branch/side term.
- Legacy mst_parties/fin_expenses use last_updated and row_version. The old
  Antigravity writers used nonexistent modified_at_ms, so both profile saves
  and expense saves failed on the real v7 schema. No schema change was needed.
  Extension tables retain their actual modified_at_ms/record_version dialect.
- Party writes and expense command writes use the existing outbox transaction,
  audit and APPLYING capture guard. Their legacy sync_status flag excludes
  command-owned records from legacy reopen backfill. This flag is legacy
  routing metadata; HELD/PENDING command state remains the delivery authority.
  A normal controller refuses to move a profile or expense with an earlier
  unacknowledged legacy event into command sync. Existing queued events are kept.
- Each selected service reads policy and its permitted data in one transaction.
  Missing/disabled reads return no protected rows. UI no longer keeps prior
  sensitive results after an access/load failure. Overview measures have their
  own gates. Forms avoid the tenant-wide autocomplete query for these masters.
- Customer directory and group creation now save successfully. Groups reject
  duplicate names and unsupported kinds. Feedback checks branch customer and
  1–5 rating. Engagement records a local NOTE and supplies actor_uid in both
  command and SQLite row; it makes no delivery claim.
- Arbitrary positive points are no longer passed off as an eligible-sale award.
  The current Points action is a supervisor-only, reasoned manager correction
  under the approved redeem_points function. It writes ADJUSTMENT, uses a
  stable request identity, rejects duplicates and overdraw, and refuses an
  unallocated debit against expiring awards. It does not redeem a checkout bill.
- Customer/Supplier linked credit requires both consuming and exact Credit
  owner permission in the same snapshot. Outstanding equals original liability
  less accepted APPLY allocations plus REVERSE allocations, excluding inactive
  obligation states. Pending payment claims do not reduce the projection.
- Supplier offers validate branch-eligible supplier and assigned Inventory
  product, positive whole-pack MOQ, price, lead days and date range. Required
  valid_from_ms is now supplied. Stable offer_ref replaces the five-digit clock
  fragment. Composite price/MOQ/link/eligibility permissions are checked inside
  the write, including price/MOQ write-lease membership with a live controller.
  Current comparison lists active effective base-unit offers by product.
- Expenses now saves DRAFT plus an independent review request atomically.
  A different authorized supervisor approves/rejects at the expected request
  version and exact amount. recognize_cost posts an approved draft once.
  Neither step inserts fin_payments or fin_cash_entries. The UI shows review
  state, pending reviews and an explicit Recognize cost action. Payment mode
  is an intended route only. Wrong-domain costs route to their owner module.
- Category budgets use calendar-month defaults, validate amounts/periods and
  reject overlapping active budgets. Actuals use POSTED expense rows for the
  same branch/category and half-open period; drafts are excluded.
- Stable dialog UIDs associate new party/expense images with the saved record.
  The existing image picker accepts an optional authorization callback checked
  before selection, after selection and before removal. Expense receipt controls
  use attach_receipt. This remains the existing local image storage workflow.
- The Customer pilot pull preserves BOTH identity, checks tenant and branch,
  increments local row_version and does not reclassify supplier-only masters.
  Scoped replica handling for supplier, supplier_catalog, crm_group,
  crm_engagement and expense_entry validates domain/table/column/UID bindings,
  resolves branch parents, rejects transported local IDs and cross-branch
  master overwrite, uses v7 metadata, avoids REPLACE, and protects posted
  expense/reward facts from silent overwrite/deletion. Other module adapters
  are outside this three-module reconciliation.

Files and purpose

- lib/core/common/module_foundation/module_foundation.dart — shared lifecycle,
  scope/duplicate/revision validation, linked Credit query and actor consistency.
- lib/core/common/image_process/image_process_engine.dart — optional picker gate.
- lib/core/common/sync/business_transaction/business_transaction_engine.dart —
  selected-domain replica validation and Customer pilot scope/identity repair.
- lib/features/customers/customers_service.dart and customers_page.dart —
  canonical keys, scoped service reads/writes and corrected existing UI actions.
- lib/features/suppliers/suppliers_service.dart and suppliers_page.dart —
  canonical keys, valid supplier offers, protected current comparison/payables.
- lib/features/expenses/expenses_service.dart and expenses_page.dart — canonical
  keys, draft/review/recognition, payment separation and period budgets.
- test/common_engines_test.dart — retained three common tests and added five
  essential catalog/domain/replica checks using temporary encrypted databases.
- This context, Function Backend & Database Mapping.md and Database Sync &
  Control Architecture.md — delivery evidence, remaining scope and external
  approval handoff. No new path, dependency, physical table or migration.

Basic verification

- Flutter focused test/common_engines_test.dart passes all 8 checks after
  repairing the real-schema failures found by the first run. Tests cover
  canonical sets, profile save, BOTH/stale/duplicate handling, branch and
  parent denial, group/reward/feedback rules, offer save, assigned products,
  composite gates, Credit allocation projection, independent expense review,
  one-time recognition, budget actuals, audit rollback, encrypted reopen without
  duplicate legacy expense capture, and scoped replica apply.
- Final targeted Dart analysis passed with zero errors and zero warnings.
  Four pre-existing informational style findings remain in the shared business
  transaction engine (initializing formals and one old braces suggestion).
  dart format --output=none --set-exit-if-changed checked 10 Dart files with
  zero changes. git diff --check passed.
  SQLCipher foreign_key_check is clean in the three domain fixtures and replica
  fixture. Only temporary local test databases were used.
- No full regression, Android/Windows native build or connected-device install
  was run. Existing Helvetica PDF-theme diagnostics remain in the common test.

Remaining work and approval boundaries

- The remaining runtime registry reconciliation is 95 identifiers across six
  modules: Branches 7, Cash 22, Employees 12, Purchase 19, Returns 22, Credit 13.
- The selected modules still have mapped capabilities beyond their current
  reachable flows: reviewed profile merge, group membership/classification UI,
  versioned loyalty programs, sale-bound earning/return reversal/checkout
  allocation, consent/templates and outbound consented sharing, RFQ/PO
  coordination, B2B/performance, recurring generation, reimbursement workflows,
  bill-register/payment handoffs, budget revision and compensating corrections.
  These were not present merely because the old registry comments said “all”.
  This correction does not claim full implementation of those capabilities.
- API Publish must separately approve canonical catalog/lease associations and
  selected-domain codecs, source/revision/idempotency validation, atomic expense
  draft+review replication, review/recognize commands, immutable ledger receipts
  and held/legacy reconciliation. Existing customer pilot fields are retained.
- Admin Dev_v01 must separately approve effective canonical grants and approval
  policy/threshold controls. POS does not seed new live grants or bypass a
  missing signed write lease. Independent expense review needs a second
  authorized branch reviewer. Advanced policy thresholds remain an integration
  dependency; this checkpoint does not define a new central approval policy.
- Protected media replication, evidence retention and PDF-receipt handling need
  their approved owner workflow. Local image files alone are not synchronized
  evidence. Live server compatibility and multi-device acceptance remain
  unverified. API/Admin repositories, Hosting SQL and deployment were untouched.

## 2026-11-24 — Six-module runtime reconciliation: Branches, Cash, Employees, Purchase, Returns, Credit & Dues

Owner request: complete the remaining six modules (95 runtime key mismatches)
left after the three-module reconciliation (`668142f3`), preserving existing
folder structure, v7 SQLite schema and unrelated `pubspec.lock` / Windows
generated plugin files.

Implemented and corrected

- **All 95 remaining non-canonical keys reconciled (0 remaining across all 9 modules):**
  - `BranchesFunctionKeys`: exact 18 catalog keys (7 mismatches fixed).
  - `CashFunctionKeys`: exact 38 catalog keys (22 mismatches fixed).
  - `EmployeesFunctionKeys`: exact 34 catalog keys (12 mismatches fixed).
  - `PurchaseFunctionKeys`: exact 20 catalog keys (19 mismatches fixed).
  - `ReturnsFunctionKeys`: exact 23 catalog keys (22 mismatches fixed).
  - `CreditDuesFunctionKeys`: exact 37 catalog keys (13 mismatches fixed).
- **Branches (`branches_service.dart`, `branches_page.dart`):** Enforced
  approved current-branch read-only scope (`org_branches` filtered by active
  `branch_id` + `tenant_uid`, `ops_document_steps` `step_kind='TRANSFER'`,
  cross-module staff count requires `employees.overview.branch_staff_count`).
  Direct unaddressed `createTransferRequest` rejects with `UnsupportedError`.
- **Cash (`cash_service.dart`, `cash_page.dart`):** Session-bound expected
  balance, duplicate-open session guard, available-cash check before cash-out,
  sealed denomination close count (`ops_work_items` `source_kind='CASH_SESSION'`,
  `action_code='CLOSE_COUNT'`) that freezes drawer movements on variance until
  an independent supervisor approves via `approveVariance`.
- **Employees (`employees_service.dart`, `employees_page.dart`):** Branch-scoped
  roster using real `user_uid`, duplicate clock-in/clock-out interval guards,
  leave request overlap validation + `Request Leave` UI dialog, protected
  payroll drafts (`DRAFT`) requiring an independent supervisor to finalize
  (`finalizeSalaryLine`), and fixed Staff tab ID (`case 'staff':`).
- **Purchase (`purchase_service.dart`, `purchase_page.dart`, `inventory_service.dart`):**
  Separated PO draft, GRN draft, independent physical GRN inspection
  (`approveReceipt` -> atomic stock-in + cost layer via Inventory owner
  `recordPurchaseReceiptInTransaction`), supplier invoice capture
  (`captureInvoice`), and independent invoice posting (`approveInvoice` ->
  creates one `crd_obligations` PAYABLE via Credit owner
  `originatePurchaseInTransaction` without double-adding stock).
- **Returns (`returns_service.dart`, `returns_page.dart`):** Quotes remaining
  unreserved quantities and line valuations against posted original invoice
  lines (`quoteSaleReturn`), submits return request without premature payment
  confirmation or stock addition, requires independent supervisor approval
  (`reviewReturn`) and separate physical inspection (`inspectReturn` ->
  `SELLABLE` restocks via Inventory owner; `DAMAGED`/`EXPIRED` quarantines).
- **Credit & Dues (`credit_dues_service.dart`, `credit_dues_page.dart`):**
  Captures posted Sales receivables (`createObligation`), separates customer
  collection request (`settleObligation` -> `ops_work_items` reservation, no
  fake payment) from confirmed payment allocation (`allocateConfirmedPayment`
  -> append-only `crd_allocations` preserving original `principal_paise` and
  validating remaining due & receipt balance). UI shows `outstanding_paise` /
  `principal_paise` with Collect & Allocate actions.
- **Scoped v7 Replica Replay (`business_transaction_engine.dart`):** Extended
  `ModuleDomainAdapter` with `_applyOperational` for `branch_ops`,
  `cash_register`, `staff_hr`, `purchase_document`, `return_document` and
  `credit_obligation` enforcing branch/tenant scope, real v7 legacy vs
  extension column dialects, stable UID resolution (rejecting transported local
  integer PKs/FKs), per-domain `ops_work_items`/`ops_document_steps` ownership,
  and immutability of posted/closed/confirmed/append-only ledger rows.

Files modified in this checkpoint

- `lib/core/common/module_foundation/module_foundation.dart`
- `lib/core/common/sync/business_transaction/business_transaction_engine.dart`
- `lib/features/inventory/inventory_service.dart`
- `lib/features/branches/branches_service.dart`, `branches_page.dart`
- `lib/features/cash/cash_service.dart`, `cash_page.dart`
- `lib/features/employees/employees_service.dart`, `employees_page.dart`
- `lib/features/purchase/purchase_service.dart`, `purchase_page.dart`
- `lib/features/returns/returns_service.dart`, `returns_page.dart`
- `lib/features/credit_dues/credit_dues_service.dart`, `credit_dues_page.dart`
- `test/common_engines_test.dart`
- `.ai/PROJECT_CONTEXT.md`, `.ai/Function Backend & Database Mapping.md`,
  `.ai/Database Sync & Control Architecture.md`

Verification & boundaries

- Focused test suite (`test/common_engines_test.dart`, 14 tests) plus existing
  `inventory_module_test.dart`, `sqlite_system_sync_test.dart` and
  `device_data_request_engine_test.dart` executed against encrypted SQLite v7
  with clean `PRAGMA foreign_key_check`.
- Targeted `flutter analyze --no-fatal-infos` on all modified files: 0 errors,
  0 warnings. Pre-existing `pubspec.lock` and Windows generated plugin files
  were left untouched/unstaged.
- API Publish, Admin Dev_v01, Hosting SQL and physical device builds were
  outside this checkpoint's scope.


## Common Notification Engine — Phase 1 (2026-12-02)
Approved local-first engine under `lib/core/common/notification/` (engine, models, test view). V8 adds `sys_notifications` and `sys_notification_receipts`, registered as installation-only infrastructure with no transport or business capture. Preferences reuse user-local `app_settings`. Engine uses activated tenant/branch/device/user and verified local role/plan/feature scope. Existing SystemSyncEngine remains authoritative for update and license notices. Native OS delivery, app-closed scheduling and cross-device sync require separate approval. Tests added; Flutter SDK execution not available in this environment.


## Notification Engine — Phase 2A (2026-12-02)
Native adapter uses flutter_local_notifications 21.0.0 and UTC instants via timezone. Schema V9 adds local receipt native IDs, opaque click tokens, dispatch state and settings. Android permission requests are user initiated; exact alarm access is optional, with inexact fallback. Android OS scheduling may continue after normal app close; force-stop, battery restrictions and permissions can delay/prevent delivery. Generic OS title/body only. Native taps are checked against current scoped, due, unexpired entries before opening the existing drawer; registered business actions are never executed from an OS payload. Windows retains Inno Setup EXE, with immediate toast and in-app timer only, no guaranteed closed-app delivery/history cancellation. No API/Admin/hosting or business feature changes. Flutter SDK/package resolution unavailable in this environment: run flutter pub get to regenerate lockfile and generated plugin registration, then analyze/test/build and review generated changes before release.

## 2026-12-02 — Connected-device customer recovery and business-sync release audit

Request: reproduce missing customer names on the connected phone, repair the
common cause and check the other modules before publishing. Baseline POS HEAD:
4e004f5, branch v1.0.1; working tree initially clean.

Observed evidence

- Connected RMX3360 Android debug app: version 1.1.0+4, SQLite v9, Employee
  session in DEV. Manual Sync initially reported failure; local mst_parties
  contained zero rows. General checkpoint was 50; Dashboard checkpoint was 65.
- Authenticated scoped API reads returned compatible contract 2, schema 7..9,
  and a signed branch snapshot at sequence 217 containing four customer masters.
  Schema mismatch was not the current device's blocking cause.
- Runtime inspection caught the real batch failure: INSERT OR REPLACE into
  pos_sales with nonexistent modified_at_ms. That old generic adapter also
  omitted branch_id and accepted incomplete invoice header payloads. Rolling
  back the page prevented later customer records from being stored.
- A separate notification query joined app_modules.branch_id, which does not
  exist. An intermittent phone DNS failure for api.kallah.in was also observed;
  network failures and malformed local projections are different conditions.
- The live generic module handler in Publish echoes action/fields into the
  replica log; it is not proof that a complete domain transaction was stored.
  Older sales payloads contain labels/status/timestamps without invoice totals
  or lines. They cannot safely reconstruct an invoice on another device.

POS changes

- business_transaction_engine.dart: recover from a verified snapshot on first
  use and on older checkpoints without a snapshot marker; validate content
  digest against signed claims and bind all manifest metadata. Route registered
  module snapshots through the same scoped codecs as incremental changes.
- Recover each independently addressed valid aggregate transactionally, with
  capture suppression and an identity revision. Retry dependent records in at
  most eight passes. Preserve unresolved local work. Keep valid masters readable
  while retaining a hold for incomplete projections. Never ACK or advance a
  snapshot checkpoint with gaps. Re-evaluate revisions across epoch changes.
- Removed the permissive fallback that silently ignored unknown shapes, used
  REPLACE and assigned extension metadata to legacy tables. Sales/Orders/
  Assets/Report projections now enter the existing scoped allowlists. Old
  incomplete invoice headers explicitly hold instead of becoming zero-value
  bills. This does not invent missing financial legs.
- controlling_engine.dart: isolate recovery/outbox/page failures, negotiate the
  allowed domain intersection, retain per-stream holds, and make manual refresh
  report incomplete when there are holds or unresolved commands. Network/server
  failures retain bounded retry. Failed work does not stamp a successful sync time.
- infrastructure_engine.dart: explicit schema-range diagnostics, strict replica
  capability identifiers, stale negotiation reset and unresolved-command count.
- notification_engine.dart: resolve the active branch independently of module
  rows, preserving the actual branch/global feature precedence.
- app.dart and backup_sync_page.dart: display the hold/compatibility reason.
- test/sqlite_system_sync_test.dart: four focused regression tests for partial
  recovery and epoch change, signature/content integrity, real-schema notification
  access, and capability negotiation.

Verification actually performed

- Focused SQLite system-sync selection: 5/5 pass, including the existing
  durable replay and independent checkpoint regression.
- Existing selected/operational replica tests: 3/3 pass.
- Targeted Dart analysis: zero errors; one existing app.dart warning for
  DashboardPage.testing outside its test library, plus informational lints.
- Connected phone debug hot restart and authenticated sync: local customers
  changed from 0 to 4; all four names were visible in Customer Directory.
  PRAGMA foreign_key_check returned no violations. General/page checkpoints
  stayed at 50/65 while incomplete financial projections remained held.
- No data reset, uninstall, live Hosting SQL, API/Admin edits or deployment.
  Emulator was inventoried, not subjected to full transaction acceptance.
  Debug hot restart is not a release APK build or an installed release update.

Release boundary

Customer master recovery is verified on this phone. Complete all-module
multi-device replication is NOT verified or production-ready. DEV recovery
identified outstanding projections in asset_ops, cash_register,
credit_obligation, crm_engagement, crm_group, order_document, sales_document
and staff_hr. Purchase, Supplier, Expense, Branch and Report domains were not
all advertised for this Employee scope, so absence of errors is not acceptance.
See the dated audit in Database Sync & Control Architecture.md for the
module matrix and the separately required Publish source changes. Preserve
the previous instruction requiring separate approval for API Publish edits.

## 2026-12-02 — Update button fails before starting the download

Request: inspect the newly connected Motorola phone and fix its unresponsive
Update button in POS source. Baseline: 527247f on v1.0.1; clean working tree.

- Reproduced on Motorola ZD2232WCSL, installed 1.0.0/build 3, with the R2 notice
  advertising 1.1/build 4. Logcat captured an unhandled "No ScaffoldMessenger
  widget found" exception in _KallahAppState._triggerAppUpdate before the
  installUpdate call. This was a UI context failure, not a failed APK download.
- lib/app.dart: KallahApp owns MaterialApp, so its State.context is above the
  app's messenger/navigator. Reuse _scaffoldMessengerKey for asynchronous error
  feedback and _navigatorKey.currentContext for Windows confirmation, with a
  missing-context guard. Existing controller, downloader, checksum verification,
  native installer, database, activation and version contracts remain in use.
- Device verification: Flutter attach/hot restart with the patched source;
  update flow reached Android's Open with chooser and Package installer. The
  phone then requested its normal unknown-source installation permission.
  Subsequently package inspection showed 1.1.0/build 4, the update notice was
  absent, and the existing Ponmalar Bakery workspace remained accessible.
- Focused checks: existing R2 updater selection in sqlite_system_sync_test.dart
  passed 3/3 (Android download/handoff, Windows integrity/handoff, update button).
  Existing system-notice widget test passed 1/1. The edited method passed a
  scoped dart format check; git diff --check passed. Whole-file format dry run
  reports pre-existing formatting differences; unrelated lines were preserved.
- Targeted flutter analyze --no-pub --no-fatal-infos lib/app.dart: no errors;
  existing DashboardPage.testing warning and two existing informational lints
  (unnecessary import and unrelated async context use). Windows native execution
  was not tested. No new test hooks, dependency/schema changes, API/Admin edits,
  Hosting SQL, R2 publication or deployment.
- Local flutter build apk --debug --no-pub succeeded. Installed that patched
  1.1.0/build 4 APK on ZD2232WCSL using adb install -r: Success. This preserves
  the fix across process restarts without uninstalling or clearing app data.
  This is a local debug APK, not a new published R2 release. Other devices on
  affected older builds still need a separately distributed corrected build;
  a source commit cannot repair their already-installed update callback.

## 2026-12-03 — Windows notification plugin MSVC STL1011 build fix

- User's Windows release failed in flutter_local_notifications_windows 3.0.0
  on MSVC 14.52/Visual Studio 2026: experimental/coroutine now raises STL1011.
  windows/CMakeLists.txt already silenced this error for local_auth_windows,
  but the notification FFI target was missing the same compatibility setting.
- Extend the existing target-private definition to both native targets after
  generated plugin inclusion, guarded by MSVC and target existence. No package
  upgrade, generated-file/cache edit, language-standard change or global
  warning suppression. This supports the current dependency versions; it does
  not migrate their legacy coroutine implementation to the modern standard.
- Verified the generated notification vcxproj includes the definition, then
  flutter build windows --release --no-pub succeeded in the existing clean
  Windows build worktree C:/WindowApp_Building/Windows - App_Kallah_POS.
  Output: build/windows/x64/runner/Release/KALLAH_POS.exe (170 seconds).
  Source baseline: 5f61924. The pending catalog changes were preserved in the
  main workspace; that first Windows validation contained only the CMake fix.
- Final Windows worktree was fast-forwarded to c223fe8, including both the
  Windows and catalog fixes. A second build of that final committed runtime
  source passed in 152.6 seconds with the same release EXE output path.
- No R2 publication, installer execution, version bump, Hosting SQL or API/Admin
  changes. The package update notices and Nuget cache message were not the
  reported fatal error.

## 2026-12-03 — Hosting owns exact module/feature catalog membership

Owner requirement: Hosting's complete catalog is authoritative on every POS
installation. Enable/disable changes affect access, not membership or row count.
Observed Owner emulator before this fix: Diamond active; 926 active feature
rows (460 current functions + 104 current parents + 362 disabled legacy keys).

- Root cause: applySystemCatalog disabled missing server-managed rows instead
  of removing them and ignored absent non-system seed rows. An unchanged cached
  catalog revision also prevented older installations requesting a fresh image.
- app_database.dart: reconcile a complete snapshot in one existing control
  transaction. Prune absent branch/global feature cache rows, old seeds,
  tombstones and duplicates; remove unreferenced obsolete modules. Preserve
  existing module/feature IDs, adopt legacy matching rows, support re-parenting,
  clear stale tombstones, and retain every server row including disabled ones.
  Counts are derived from the snapshot, never hardcoded to 564. Empty validated
  catalogs are supported. Other branch-scoped controls remain isolated; a module
  still referenced by another branch's cache is preserved until that scope is
  reconciled. Ordinary activated installations have a single catalog branch.
- database_tables.dart: refresh only the two catalog no-delete guards when
  installing existing activation-bound triggers. Hard delete requires the
  app_modules PULL/APPLYING marker, with branch matching for feature rows.
  Business-table protections remain unconditional. Schema version stays 9;
  no table/column migration or Hosting compatibility bump is required.
- system_sync_engine.dart: use the versioned exact-catalog revision cache so
  older devices request a full authenticated catalog once. Save that revision
  only after successful control snapshot commit. No outgoing catalog commands.
- sqlite_system_sync_test.dart: focused regressions cover 926-to-564 membership
  reconciliation, preserved disabled flags/IDs, adoption of a tombstoned local
  row, legacy global removal, duplicate re-parenting, other-branch and business
  delete guards, old-v9 guard refresh on reopen, idempotency, empty snapshots,
  atomic rollback and revision-cache retry/restart behavior.
- Basic verification: five focused catalog/rollback tests passed, including
  the existing metadata compatibility test; targeted analysis had zero errors
  and warnings, with pre-existing informational lints. Edited regions were
  formatted and git diff --check passed. No full regression suite was run.
- Device verification is outstanding: ADB has no connected devices at final
  verification. No direct SQL cleanup, data reset, API/Admin edit, Hosting SQL
  or deployment was performed. Already-installed older apps need this corrected
  build and an online System Sync before their cached catalog is reconciled.

## 2026-12-03 — Compact justified text-only submodule navigation

Owner request: replace the oversized icon tabs across every business module
with a compact YouTube-like text strip, theme-colored moving selection, and
justified use of available width. Owner confirmed one horizontally swipeable
row when labels cannot all fit; do not truncate full titles into ellipses.

- ui_kit/core/ui_styles.dart: append compactPills/sub_compact_pills as template
  18, preserving all 17 existing style IDs and the separate picker templates.
  The existing developer template gallery discovers it through enum.values.
- ui_kit/sub_module_navigation.dart: reuse the existing stable-ID selection,
  PageController, Overview pinning, permissions, reorder callbacks and idle
  visibility behavior. New strip is 44 logical pixels at normal text size;
  text-only tabs have no icons, outlines or per-item accent colors. Distribute
  spare width across the tabs. Measure full labels with inherited typography
  and system text scaling; enlarge height only when needed for accessibility.
  A title wider than the viewport can wrap within its single pill rather than
  lose words. Use exact measured content width for scrolling so selected long
  titles become fully visible. One primaryContainer/onPrimaryContainer pill
  follows the real PageView fraction during taps and swipes. Bounded pages fill
  the remaining space rather than retain the old 56-pixel strip reservation.
- Switch the existing *_page.dart entry points in all 16 feature folders:
  administration, assets, branches, cash, credit_dues, customers, dashboard,
  employees, expenses, inventory, orders, purchase, reports, returns, sales,
  suppliers. Existing content, routes and feature/role/branch gates are reused.
- test/sub_module_navigation_test.dart: add five focused checks for justified
  geometry/height/no icons and screen-reader activation, long labels at normal
  and 1.8 text scale, moving
  selection during animation/swipe, and light/dark theme colors. Register 18
  stable styles. test/widget_test.dart and sqlite_system_sync_test.dart update
  the existing Administration expectations; real temporary-directory creation
  and database cleanup in the widget fixture now run outside fake async.

Basic verification and limits

- New compact checks: 5/5 pass. Administration integration selection: 2/2 pass.
- Existing focused navigation file: 44 pass, 5 fail. All five failures were also
  reproduced against committed baseline copies in a temporary harness: old
  Template 04 distant-title scrolling; horizontal, vertical and accordion drag
  reordering tests; developer Test-page gallery selection. No assertions were
  weakened or disabled. This change does not claim those legacy tests pass.
- Targeted analysis of the component, style registry, tests and 16 module pages:
  zero errors/warnings; existing informational lints remain. Changed regions
  formatted; git diff --check passed. No exhaustive business regression suite.
- Connected Owner emulator: debug hot restart, Inventory overview and Categories
  selection visually inspected; content swipe moved the active text pill to
  Categories & Units. Shared source is applied to all modules; not every module
  workflow was manually exercised. Debug preview is not a newly installed APK
  or a Windows release build. No database/schema, API/Admin or Hosting changes,
  dependency additions, R2 publication or deployment were part of this UI task.


## 2026-12-03 - Session rotation race, authenticated sync and smaller tab highlights

Owner request: reduce the remaining vertical highlight space, investigate
Windows/Android returning to Activation during use, inspect the emulator sync
error, and inspect the connected phone that lost yesterday's login.
Baseline db4967a on v1.0.1; both POS worktrees were clean.

Observed evidence and cause

- Connected RMX3360 (9ed1c707), debug 1.1.0+4, displayed "Session is inactive
  or invalid". License expiry was 2027-02-20, cached offline lease expiry
  2026-12-04, and saved access token expiry 2026-12-03. This was not evidence
  of an expired product license. A read-only status request returned HTTP 401
  INVALID_TOKEN. No Hosting SQL, server session repair or revocation bypass
  was performed. The server's generic refresh rejection does not reveal which
  server-side eligibility/revocation check failed on this historical session.
- Reproduced a concrete client credential-loss race before the fix. While
  device-status validation awaited its response, background sync rotated the
  refresh token. Validation then saved its older credential snapshot over the
  latest token. The new regression failed with refresh-1 instead of refresh-2.
  Publish auth/service.py refresh_session revokes a session when an already
  consumed refresh token is reused. The app shell also wrote the returned
  validation snapshot a second time, reopening the same race after validation.
- The copied local encrypted phone DB had no pending replica commands or
  legacy queue rows and no FK violations. Its general/dashboard/inventory
  checkpoints were 50/65/217. No device data was cleared or directly repaired.
- Long replica batches reused their starting bearer across requests, and the
  System Sync HTTP request omitted X-Kallah-Env. Network ClientException was
  incorrectly classified as local_apply_failed without normal bounded retry.

Existing-file implementation

- lib/activation/activation_service.dart serializes credential operations,
  including validation, refresh and authenticated management requests. Sync
  readers load the last saved rotation after preceding operations. Late 401
  recovery reuses newer credentials, verifies the original user/device/branch/
  tenant/key, and rotates only when still necessary. Errors retain HTTP status
  and distinguish transient refresh/protocol failures from required activation.
  HTML 5xx/408/429 outages can use an existing unexpired cached offline lease;
  explicit 401/403 and expired leases remain denied. A completed refresh stays
  current even if the following status request fails offline.
- lib/app.dart removes all three redundant credential saves after validation,
  uses the existing service for BackendTransport token resolution/recovery,
  and keeps local/database failures from being labelled invalid activation.
  Real activation/session rejection still stops the worker and closes the DB.
- lib/core/common/sync/infrastructure/infrastructure_engine.dart resolves a
  current session for each authenticated exchange, checks its identity, and
  retries one rejected 401 after recovery. The operation/body remains stable,
  installation proof is regenerated, and redirect/body/timeout limits remain.
  403 and repeated 401 responses are not retried indefinitely.
- lib/core/common/sync/system_sync/system_sync_engine.dart sends the selected
  environment header and routes credential-provider rejection to the existing
  activation validator. Transient sync failure remains a failed sync.
- lib/core/common/controlling/controlling_engine.dart distinguishes actual
  authentication rejection, refresh unavailability, HTTP failures, network
  ClientException/SocketException/HttpException/TLS and malformed projections.
  Network failures use bounded retry; real session rejection invokes the
  existing validator. No checkpoint, financial hold or command is discarded.
- lib/ui_kit/sub_module_navigation.dart measures the text height plus 6 pixels
  for the visible pill (about 22 instead of 36 at default scale), within a
  32-pixel strip. Font scaling, full labels, justification, theme colors and
  the existing moving indicator remain shared across all 16 modules.
- test/secret_recovery_test.dart adds six focused auth regressions while
  preserving the six existing recovery/reactivation cases.
- test/sqlite_system_sync_test.dart covers current token use, one 401 retry,
  unchanged command body, renewed proof, 403/repeated-401 bounds and changed
  scope rejection. Existing catalog retry fixture now verifies TST headers
  and real versus transient credential rejection callbacks.
- test/sub_module_navigation_test.dart verifies the smaller visual pill and
  strip in the existing five compact layout/label/theme/animation checks.

Basic checks and remaining verification

- Essential selected tests: 21/21 pass, including the existing incomplete
  invoice recovery test. No full regression or exhaustive QA was run.
- Targeted analysis: zero errors. Existing DashboardPage.testing warning in
  app.dart and existing informational lints remain. Changed regions formatted;
  git diff --check passes. No new dependency, table, migration or source file.
- Final Android ARM64 debug APK build passed (55.2 seconds), then adb install
  -r succeeded on RMX3360, preserving local app data. It is a local 1.1.0+4
  debug update, not an R2 release. Windows build verification follows below.
- Started the existing Medium_Phone_API_37.0 emulator without wiping it. It is
  waiting on its Android PIN before app data/runtime inspection is possible.
  User was asked to unlock it. Do not claim its current Sync error reproduced.
- Already-invalid server sessions require one normal fresh activation. Source
  fixes cannot restore revoked tokens. Fresh-login plus prolonged runtime
  acceptance is still required on the affected Windows/Android sessions.

Separate API scope remains pending

- Read-only Publish source inspection still finds _v2_apply_module_domain in
  app/modules/sync/service.py advancing replica identity and echoing action/
  fields without constructing complete canonical business graphs. The earlier
  dated audit in Database Sync & Control Architecture.md remains applicable.
  Incomplete sales/order/asset/cash/credit/CRM/staff projections must stay held.
- API approval would be needed for app/modules/sync/service.py, its existing
  .ai/tests/test_operational_sync.py and .ai/ChatGPTHandBook.md to implement
  validated domain writes and complete recoverable projections. Historical
  thin financial rows require authoritative recovery, not invented totals.
- A refresh reply lost after server rotation is an additional protocol limit.
  Safe refresh replay/idempotency or a bounded server grace mechanism requires
  a separately reviewed auth/service.py change; the POS does not weaken the
  server's replay protection or pretend a revoked session is still active.
- API Publish/Admin, Hosting SQL, R2 publication and deployment were untouched.


### Session fix final build verification - 2026-12-03

- Runtime source commit 425d31a was pushed to origin/v1.0.1. The existing clean
  Windows checkout C:/WindowApp_Building/Windows - App_Kallah_POS was then
  fast-forwarded to that commit.
- flutter build windows --release --no-pub with the existing pinned public-key
  define succeeded in 60.5 seconds. Output is
  build/windows/x64/runner/Release/KALLAH_POS.exe in that Windows checkout.
  The installer was not executed and the release was not uploaded to R2.
- Android final source APK build and in-place RMX3360 installation succeeded.
  Subsequent read-only UI inspection still shows Activation with the historical
  server rejection. The user was asked to perform normal login on the patched
  phone; credentials were not recovered or entered by the agent.
- Existing emulator remains RUNNING_LOCKED at its Android PIN. No data wipe,
  PIN reset, application reinstall or revocation bypass was performed on it.
- Final targeted analysis has zero errors, one existing app.dart warning and
  existing informational findings. The one newly introduced unnecessary test
  assertion was removed. git diff --check passes. The 21 focused tests passed.
- Fresh-login, prolonged session runtime and current emulator Sync acceptance
  remain pending user unlock/login. No claim of complete live sync acceptance
  or resolution of the separately documented API projection gaps is made.

### Connected phone and unlocked emulator sync diagnosis - 2026-12-03

The user confirmed the existing emulator was unlocked and the physical phone
completed normal fresh login. Read-only runtime inspection and encrypted local
database snapshots then established the following (no credentials or business
payloads are recorded here):

- RMX3360 is activated, with no activation error, zero legacy PUSH rows, zero
  command outbox rows and a clean foreign-key check. A normal access-token
  refresh succeeded; the returned token expiry matched the securely saved
  expiry. The earlier rejected session was not restored or bypassed.
- Phone capability negotiation succeeds. Manual Sync remains incomplete because
  the server snapshot includes unsupported/incomplete asset, cash, credit, CRM,
  order, sales and staff projections. General/dashboard checkpoints remain
  held; the inventory checkpoint is 217. Successful control sync does not mean
  all business domains converged.
- The unlocked Medium_Phone emulator contains 54 legacy PUSH/PENDING rows:
  resources 4, payments 4, stock movements 8, categories 4, items 4, units 3,
  sale lines 18 and sale headers 9. All belong to its current device/branch.
  These are pending work, not retained SYNCED history.
- Its v2 command outbox contains 162 APPLIED, 36 CONFLICT and 10 PENDING.
  Every conflict has an earlier APPLIED command for the same aggregate and
  base revision. The ten PENDING commands have unresolved predecessors.
  This is not resolved by retrying the conflicting immutable operation UID.
- Emulator Manual Sync reproducibly fails before the API request completes:
  HandshakeException / CERTIFICATE_VERIFY_FAILED, unable to get local issuer.
  A normally verified host TLS connection reports Norton Web/Mail Shield Root
  as the API certificate issuer. This is consistent with local HTTPS inspection
  not trusted by the Android emulator. No trust-all callback, insecure HTTP,
  embedded antivirus CA, device data reset or security-setting change was made.
  The user subsequently added the API Safe Web exclusion using the supplied
  official instructions. A normally verified host connection now reports
  Let's Encrypt YR2 instead of Norton. Emulator transport acceptance follows
  after its Android system recovers and its PIN is unlocked.

POS changes in existing files:

- business_transaction_engine.dart adds one shared nextCommandRevision reader.
  It considers applied identities, acknowledged local commands and ordered
  same-installation pending predecessors. The existing writers previously used
  only the last pulled identity, so repeated edits reused an old base revision
  whenever pull/snapshot recovery was held. Conflict/rejected/held commands,
  other-installation pending work and broken predecessor chains now require
  reconciliation. The writer rechecks the proposed revision inside its SQLite
  transaction before business effects. Existing idempotent operation replays
  still return without modifying their body/hash. Pull identity/checkpoints
  are never advanced from an upload receipt or speculative local revision.
- module_foundation.dart and inventory_service.dart reuse that calculation;
  the duplicate inventory revision reader is removed. Inventory's existing
  verified local fallback uses the same rule. No stored command is rebased,
  deleted, changed to APPLIED or resent with a different immutable body.
- infrastructure_engine.dart counts every unresolved branch legacy PUSH row,
  separately retaining the current-device PENDING/oldest counters. SYNCED
  history and inbound apply markers are excluded.
- controlling_engine.dart reads local counts before network access, exposes
  the actual system failure, and refuses manual-sync success while legacy or
  command work remains unresolved. Existing server authorization/revocation,
  signed leases, scope checks, retry bounds and recovery holds remain enforced.
- system_sync_engine.dart retains a safe failure category for TLS, network,
  timeout and actual HTTP/auth failures. A TLS error does not become an
  activation rejection. No transport security or certificate check is weakened.
- test/sqlite_system_sync_test.dart extends the existing focused tests for
  repeated offline revisions with an already-pulled identity, unchanged pull
  checkpoints, pending predecessors, conflict/installation holds, retained
  legacy history and TLS failure without activation rejection.

Basic verification: five selected tests passed (new causal revision, TLS and
legacy count checks plus existing durable replay/scoped checkpoints and
incomplete-invoice recovery). Targeted analysis of seven changed Dart files
reports zero errors, zero warnings and 38 pre-existing informational findings.
Changed regions formatted; git diff --check passes. Device APK build/install
verification is recorded separately after completion; do not infer successful
emulator convergence from passing unit tests.

Required API work for separate approval (not implemented or deployed):

1. Publish/app/modules/sync/service.py: replace the generic module-domain
   echo/identity-only handler with validated, transactional canonical graph
   persistence and complete recoverable projections for the affected domains.
   Preserve v1 routes, branch/actor authorization and immutable operation
   receipts. Provide receipt/revision inspection and an authorized conflict
   reconciliation workflow before creating replacement operations; an existing
   CONFLICT receipt must not silently become APPLIED on replay.
2. The same service needs a reviewed legacy reconciliation/compatibility path
   for the 54 queued historical records, including sale children, payments,
   stock effects and stable parent identities. The current POS v1 envelope
   and published v1 contract differ. Never bulk-ACK the legacy queue, guess
   invoice totals or overwrite newer authoritative server data.
3. Publish/.ai/tests/test_operational_sync.py: focused canonical graph,
   receipt/replay, same-record revision conflict and legacy reconciliation
   checks. Publish/.ai/ChatGPTHandBook.md: record the negotiated contracts and
   deployment prerequisites. These files/repository remain untouched.

The user previously prohibited API/Admin edits, live Hosting SQL and deployment.
Those boundaries still apply. Full business sync and historical reconciliation
remain blocked by the above API work and emulator transport prerequisite.

Final APK/device verification for this update:

- Android debug APK (ARM64 and x86_64) compiled; final incremental Gradle build
  reported success in 59.8 seconds. The shell wrapper returned exit code 1
  despite the successful build output; the produced APK was independently
  inspected for both ABIs and final source markers, then installed in place
  successfully on both devices. SHA-256:
  2b83177000249c077e2545c79a735c1b28e132a68ebb74745c7b70c9cda4df7f.
- Updated RMX3360 runtime confirms the new unresolved-legacy counter is present,
  activation survives the update and Manual Sync reports the real incomplete
  server snapshot hold with zero local legacy/command outbox records.
- During emulator recheck its Android system_server/Activity service was absent
  and the screen was black. Normal reboot did not complete. Cold-started the
  same existing AVD without loading/saving a snapshot, without wiping userdata;
  system_server returned. Updated APK in-place installation succeeded. Android
  is RUNNING_LOCKED and the user has been asked to unlock the PIN again before
  final queue/transport inspection. Do not claim emulator queue convergence.
- No Windows build or full regression suite was run for this follow-up; no
  R2 upload, release deployment, Hosting SQL or other repository edit occurred.

Subsequent unlock / API approval checkpoint:

- User unlocked the cold-booted emulator. Its updated app remains activated;
  TLS now succeeds and v2 capabilities are compatible. Manual Sync truthfully
  reports snapshot_blocked_by_local_work, legacy_reconciliation_required:54
  and unresolved_commands. Database counts remain 54 legacy PENDING and
  162 APPLIED / 36 CONFLICT / 10 PENDING commands; foreign-key check is clean.
  Transport repair is verified; historical business reconciliation is not done.
- User separately approved exactly three existing Publish files:
  app/modules/sync/service.py, .ai/tests/test_operational_sync.py and
  .ai/ChatGPTHandBook.md. API implementation continues under that scope. No
  Hosting SQL, deployment, schema change or Admin modification was authorized.
  Read the Publish handbook for incremental API progress; do not infer that
  earlier proposed API work is finished or that pushed source is live.

### Proposed next POS producer scope for complete business graphs

The approved API phase alone cannot reconstruct fields omitted by the POS.
For example sales_service.dart currently queues only sale UID/number/status/
timestamps while writing totals, lines, stock and payment effects locally.
Several other modules similarly queue action parameters without their complete
post-transaction source graph. Historical missing facts must not be invented.

Proposed MODIFICATIONS to existing files only, requiring approval for the
additional feature-service paths below (no new file/folder/schema/dependency):

- lib/core/common/module_foundation/module_foundation.dart and
  lib/core/common/sync/business_transaction/business_transaction_engine.dart:
  capture a bounded canonical owner graph inside the same SQLite transaction
  after the domain writer succeeds; hash/persist the exact immutable envelope.
  Preserve intent/body binding for operation replay and reject changed content.
  Apply complete incoming graph rows atomically using the existing registered
  owner codecs, stable references and protected posted-ledger invariants.
- lib/features/sales/sales_service.dart
- lib/features/orders/orders_service.dart
- lib/features/purchase/purchase_service.dart
- lib/features/returns/returns_service.dart
- lib/features/cash/cash_service.dart
- lib/features/credit_dues/credit_dues_service.dart
- lib/features/employees/employees_service.dart
- lib/features/expenses/expenses_service.dart
- lib/features/assets/assets_service.dart
- lib/features/branches/branches_service.dart
- lib/features/customers/customers_service.dart
- lib/features/suppliers/suppliers_service.dart
- lib/features/reports/reports_service.dart

Each producer supplies its real saved parent/child, approval and source records,
with local integer IDs converted to stable UIDs. Financial source graphs include
actual totals, lines, payment evidence and inventory/cash/credit legs where the
action owns them; configuration never masquerades as a financial posting.
Reuse existing domain writers and source readers instead of duplicating logic.
Do not transport credentials, device-local paths, printer bindings or unrelated
staff/customer records. Independent Inventory typed contracts and derived
Dashboard behavior remain in their existing owners.

Verification scope: extend existing test/sqlite_system_sync_test.dart and
essential existing module tests for immutable capture/replay, failed-write
rollback, atomic graph apply, portable parent references and one bounded
transaction per owner family. Formatting and targeted static analysis only;
no exhaustive suite, live Hosting SQL or deployment. The three already-approved
API files implement matching validation, canonical persistence and recovery.
Device historical reconciliation still needs authoritative source comparison;
an old CONFLICT/APPLIED receipt is never relabelled to empty the queue.

### Approved canonical graph producer phase - 2026-12-03

The user explicitly approved every POS path listed above. No further approval
is required to implement those existing services/shared engines/tests. API edits
remain limited to the three separately approved Publish paths. No new file,
folder, dependency, schema version, Hosting SQL or deployment is authorized.

Implemented in this source phase:

- ModuleFoundation.commitEnvelope accepts an optional captureLocal callback.
  It reads the actual saved graph after the domain write under the same SQLite
  writer transaction. Business data, audit, exact command body and SHA-256 commit
  or roll back together. Local-only callers retain HELD, unverified commands.
- InventoryBusinessCommand freezes the captured body. Replaying an existing
  operation binds the saved body/hash to its original intent hash and command
  metadata; it does not recapture today's rows. Existing non-graph Inventory
  commands retain their original format and replay behavior.
- Wire shape: action plus canonical_graph {version:1,intent_hash,rows}. Each row
  is a registered table/uid_col/uid_val/full portable row envelope, in dependency
  order. Original intent fields are not sent, avoiding local integer IDs and
  redundant private action parameters. Bounds: 512 rows and 512 KiB per command.
- ModuleDomainAdapter.captureRows reads only explicit domain-owned selectors,
  checks branch/tenant/child-parent scope, strips local scope/PKs, converts known
  FK IDs to stable UIDs and fails on unknown numeric local references. Incoming
  graphs validate registered owners/unique identities/bounds and apply inside
  the existing page/snapshot transaction. Missing children/parents fail the
  whole graph. Posted document lines and immutable stock/cash/allocation facts
  cannot be overwritten; an actual DRAFT/OPEN-to-post transition is preserved.
- Incoming graphs also detect unresolved legacy/root/child proposals from
  another pending graph. This cannot overwrite a local proposal merely because
  its operation has a different aggregate UID. Existing receipts are untouched.
- Sales service now captures hold/post/void, payment collect/confirm/cancel,
  quotations, recurring schedules, payment reconciliation and historical import.
  Complete bill graphs include saved totals, all lines/tombstones, payments,
  stock source legs and receivable/allocation facts. Newly created shared-party
  terms are included. Reconciliation/import get real saved source records.
- Historical import now uses the same policy/audit/outbox transaction, rechecks
  current Administration import grants and supervisor role, retains its no-stock
  behavior and does not attach historical cash to today's active drawer.
- Before uploading any graph, HttpBusinessReplica requires scope-checked
  canonical_graph_version=1 from capabilities (supported result cached 30 seconds
  per installation/scope/epoch). An older API cannot turn a new shape into a
  terminal REJECTED receipt. The saved command remains pending for rollout.

Basic checks actually run: three focused SQLite graph tests passed (negotiation
blocks POST to old API; saved-fact/hash/replay/rollback; atomic cash parent apply,
ledger immutability, cross-branch source rejection and pending-child hold).
The existing focused Sales checkout test passed, extended to inspect full
portable financial graphs and historical import with unchanged stock/drawer.
Changed code/new test regions formatted; targeted analysis of five Dart files
has zero errors/warnings and 30 informational findings. git diff --check passes.

This is not full multi-module/device sync acceptance. Other approved module
producers and API canonical graph writers/recovery/reconciliation remain in
progress. API graph version recognition currently means safe repairable holds
for sources whose writer is unfinished, not blanket business persistence.
No new APK/Windows build/install was performed for this graph source phase.
The last installed devices still have POS runtime 136f122; their preserved
54 legacy / 36 CONFLICT / 10 PENDING emulator records have not been resolved.

### Approved Owner import and v3 inventory onboarding - 2026-12-03

The user approved the preceding exact-path proposal and asked for autonomous
completion without waiting for chat replies. Emulator phone is the Owner;
Pixel Tablet is a different device. Scope is the proposed v3 inventory phase,
not an authorization to invent mappings for every workbook sheet or deploy API.

Root causes and implementation:
- DataImportService required the legacy security.import_device_users setting
  even after AdministrationService had verified the actor using the current
  roster/session/lease policy. It now reuses that verified Owner/Manager actor
  and keeps active branch/device, module, feature and confirmation checks.
  No Owner bypass, fabricated cache, new grant or revoked-session recovery.
- The old importer rejected all 13 numbered sheets in both supplied workbooks.
  Numbered v3 parsing now supports 03_CATEGORIES_UNITS and 04_PRODUCTS_PRICING.
  Instruction formulas are ignored; DEMO rows are skipped. Any UPSERT in an
  unmapped dataset, populated unmapped product field, active-row formula,
  duplicate identity/name/barcode, invalid amount or missing reference blocks
  the whole import. Legacy eight-sheet XLSX and CSV remain supported.
- v3 product identity uses tenant + SKU in a bounded deterministic UID; explicit
  existing_product_code resolves an existing product. Ambiguous name-only
  product merges are refused. Master name lookup is scoped/ambiguity checked.
  Existing Inventory sequential code allocation is reused inside the writer
  transaction. Unit symbol maps to the existing unit code; there is no new SKU,
  symbol, HSN, GST, MRP or track_stock column. Populated unmapped fields fail.
- InventoryService.forImport binds its existing saveUnit/saveCategory/
  saveProduct/saveBranchPricing writers to the owning transaction. The shared
  BusinessTransactionEngine.commitInTransaction retains signature, current
  lease/function/scope, causal revision, immutable hash/body and replay checks.
  Inventory facts, per-record audit and typed v2 outbox commands commit or
  roll back together. Legacy v1 capture is suppressed only by the existing
  shared v2 writer. No nested transaction or duplicate importer write logic.
- AdministrationPage -> DataManagementPage -> DataImportPage passes the existing
  controller. Preview runs the real writer with forced rollback, so references,
  permissions, quotas and conflicts are checked without persistent changes or
  waking uploads. UI displays new/update/DEMO counts, product samples and an
  explicit workbook-to-activated-branch confirmation. Only that branch receives
  prices; no branch is created or switched. Save rechecks current authorization.
- Blank costs/reorder/barcodes/descriptions preserve existing values. No opening
  stock, tax, financial transactions, DEMO people or login accounts are invented.
  The saved summary reports pending sync, not Hosting acceptance. The mapping
  status screen no longer claims all onboarding has a verified live v1/v2 path.

Modified existing files in this phase:
lib/features/administration/administration_page.dart
lib/features/administration/data_management_page.dart
lib/features/administration/data_import_page.dart
lib/features/administration/data_import_service.dart
lib/features/inventory/inventory_service.dart
lib/core/common/controlling/controlling_engine.dart
lib/core/common/sync/business_transaction/business_transaction_engine.dart
test/administration_module_test.dart
.ai/PROJECT_CONTEXT.md

Basic checks actually run:
- Three focused import checks pass: Owner without legacy cache; disabled device,
  employee and disabled feature denial; real preview rollback/atomic failure/
  typed outbox/reimport; supplied 121-product workbook round trip in a disposable
  SQLCipher-compatible SQLite fixture. Actual input has 142 UPSERT rows and 15
  DEMO rows. Initial save creates 5 units, 16 categories, 121 items and 121 branch
  prices, with 263 immutable typed commands, no stock movements and clean FKs.
  Repeat import updates the same records, creates no duplicate products and
  retains populated cost/reorder values when workbook fields are blank.
  Run the optional real-file test with KALLAH_ONBOARDING_TEST_FILE set to its
  local absolute path; the file is not committed or rewritten.
- Two existing Administration lifecycle/employee tests, two existing Inventory
  quota/code-generation tests and three existing canonical sync writer tests
  pass (10 focused checks total). No exhaustive regression suite was run.
- Changed regions formatted; targeted analysis of eight Dart files reports
  zero errors/warnings, 44 informational style findings. git diff --check passes.
- Native build/device acceptance is recorded in the follow-up below. Initial
  Windows build in D: fails at the known cross-drive plugin symlink limitation,
  before compilation. Use the existing clean C: Windows build checkout.
- Computer Use selection of the Owner emulator window timed out awaiting app
  approval. No UI screen acceptance or device import is claimed from that call.
  Android build/CLI diagnostics continue without resetting either device.

No new source files/folders/dependencies/schema, Hosting SQL, deployment, R2
publication, API Publish or Admin changes. Other v3 datasets remain explicitly
unmapped, not silently imported. Existing historical business sync holds from
previous phases remain separate; this phase does not ACK or clear those queues.

### Native/device verification and authoritative quota blocker - 2026-12-04

Implementation source f099495 was pushed to origin/v1.0.1. Basic verification
continued autonomously as requested; no live Hosting SQL/deployment was done.

- Android default multi-ABI debug APK compiled successfully (Gradle 576.3s),
  SHA256 eca21d3a69b2f0ab35cc13d7690cd306569ab052dad59c4145a6a5c9c0d74ddf.
  adb install -r -t succeeded on emulator-5554 (phone) and emulator-5556
  (Pixel Tablet). Existing app data and activation were preserved; no wipe.
- Clean C:/WindowApp_Building/Windows - App_Kallah_POS, branch v1.0.1, was
  fast-forwarded to f099495. Local Windows release build passed in 243.1s:
  build/windows/x64/runner/Release/KALLAH_POS.exe. D: cross-drive symlink failure
  was a build-location limitation, not a Dart import failure. No installer or
  R2 release was executed/published and the installed Windows app was not
  silently replaced. Final message/isolate follow-up build is recorded below.
- Read-only Flutter VM diagnostics confirmed phone is activated, database open,
  role OWNER and DataImportService.accessError() returns null. Tablet is
  activated, role EMPLOYEE and returns Administration module disabled, matching
  its effective permissions. The Owner legacy-cache restriction is repaired;
  the Employee tablet was not promoted or given import permission.
- Phone cached plan.import_limits is SYNCED but contains only {devices:12}.
  Tablet has the same limit snapshot. At observation, phone had 6 active
  products / 46 unresolved commands; tablet had 6 / 0. Existing historical
  commands were not ACKed, deleted, rebased or relabelled by this import work.
- Read-only Publish/app/modules/devices/system_sync.py _current_plan confirms
  the server intentionally exposes only org_plans.device_limit. Its contract
  explicitly says absent employee/product quotas are unknown, NOT zero and NOT
  unlimited. No authoritative units/categories/products import limits exist
  in this runtime snapshot. This is an external control-policy blocker to
  adding the dummy catalogue. Do not invent limits or weaken checks to claim
  a successful live import; the server policy/schema/contract needs a separate
  approved decision and rollout. That file/repository was not modified.
- The supplied dummy workbook was copied to Owner emulator Downloads for later
  authorized selection. No device import commit was invoked. Attempts to use
  debugger-evaluated asynchronous workbook preview were inconclusive when the
  attach compilation service detached; they are not live import acceptance.
  Full file validation/save/reimport is proven only in the disposable fixture.
  Computer Use window approval timed out; no visual UI acceptance is claimed.

Follow-up in the same approved files:
- data_import_service.dart distinguishes missing authoritative import quotas
  from an exhausted quota and names missing datasets plus System Sync/Hosting
  action. It keeps unknown quotas fail-closed and writes nothing on that error.
  Pure XLSX/CSV parsing runs in Isolate.run, capturing only filename/bytes/type;
  SQLCipher, role checks and writes stay on the existing owning connection.
  Public synchronous inspect remains compatible for existing callers.
- administration_module_test.dart adds the actual devices-only Hosting snapshot
  case: Owner access succeeds but onboarding preview is held and no inventory
  records or commands persist. Four focused import checks plus the existing
  Administration lifecycle pass after background parsing (5 in the final run;
  11 distinct focused checks across this task). No exhaustive QA/regression.

The proposed POS inventory onboarding phase is implemented. Remaining blockers:
Hosting must supply explicit authoritative import quotas before the live Owner
can add new units/categories/products. Other v3 UPSERT datasets remain unmapped
and are clearly rejected; existing eight-sheet imports remain supported.
Prior multi-module canonical graph and historical sync reconciliation phases
are still separate unfinished work; no blanket full-sync completion claim.

Final native verification for runtime follow-up 1a56b61 - 2026-12-04:
- Default multi-ABI Android debug build passed (Gradle 164.7s). Final APK SHA256:
  483ac83c6306c0359af30471bf1c5167b40d10c36434720ab59a58a47691bdb0.
  Both adb install -r -t updates succeeded; MainActivity started on each.
  Final read-only VM object inspection confirms phone activated/OWNER and
  tablet activated/EMPLOYEE, both database open and loading=false. No credential,
  role, device permission or database reset was used.
- C: Windows checkout was fast-forwarded to 1a56b61 and final release build
  passed in 210.8s. The complete Release directory contains the runnable local
  KALLAH_POS.exe and updated Dart/native assets. No installer/R2 publication or
  installed Windows application replacement was performed.
- Final targeted analysis of the two follow-up Dart files has zero errors and
  warnings, 14 informational style findings; diff check passes. Earlier full
  changed-file analysis and all 11 distinct focused checks are recorded above.
- Live catalogue commit remains NOT PERFORMED because authoritative Hosting
  import quotas are unknown. This is an explicit remaining policy blocker, not
  a successful sync or an instruction to guess quotas. Owner access and tablet
  denial are verified; full workbook import/reimport is verified in the fixture.

### Upload isolate capture regression and direct emulator retry - 2026-12-04

User uploaded the workbook on the Owner phone and asked to inspect the screen.
Computer Use captured the actual error: Illegal argument in isolate message,
object is unsendable, with _Future -> ControllingEngine -> DataImportService ->
closure -> _RemoteRunner. The background parser change in 1a56b61 was faulty:
although the closure called a static parser, it was created in an async instance
method and retained that method's wider context. Earlier fixture dependencies
were transferable and did not exercise this live native-resource case.

Approved existing files only:
- data_import_service.dart adds a private payload-only _ImportParseRequest in
  the same file. Its method tear-off, rather than a service-method closure, is
  passed to Isolate.run. Fields are only filename, Uint8List and ImportType;
  database, controller, native futures and transaction callbacks cannot be
  captured through this request. Worker debug name: kallah-import-parse.
- administration_module_test.dart gives the existing onboarding fixture a real
  ReceivePort retained by its command-writer callback. Before the fix the
  focused import test failed with the same unsendable service-context chain.
  After the fix all four selected checks pass, including actual 121-product
  file validation/save/reimport, typed transaction rollback, missing quota hold,
  and legacy Administration import. No dependency or new file was added.
- PROJECT_CONTEXT.md records the corrected root cause and direct UI evidence.

Direct runtime verification:
- Attached the Flutter debugger with interactive stdin and hot-reloaded one
  changed library into the existing Owner phone screen, preserving app data.
- Retried Upload & Validate. Downloads showed the supplied ~60.96 KB customer
  workbook; user interaction completed file selection during the retry.
- Fresh Computer Use screenshot confirms the native isolate error is gone.
  The real upload now reaches the existing Hosting quota guard and displays:
  Hosting has not supplied the units import limit; missing categories, products,
  units; no rows have been saved. This is separate from the repaired code bug.
- No import confirmation, quota override, permission change, Hosting SQL or
  deployment occurred. Live inventory import still awaits authoritative quotas.
- Targeted two-file analysis: zero errors/warnings, 14 informational findings.
  Diff check passes. Permanent native rebuild/install verification follows.

### Final installed-app status check - 2026-12-04

The user reported they still could not complete workbook upload and requested
an honest completion status. Fresh Computer Use inspection again showed the
Owner phone Import page with the authoritative-quota error, not the previous
unsendable-isolate exception. No import/export job had been recorded.

- The Owner phone installed base.apk SHA256 exactly matches the final local
  debug APK: 11fa37466aebd0d2590276f291e8f8d120200b5458de7ff7bd47e11b1cf0757f.
  Its package update time is after source fix f291e77. The app was force-stopped
  and relaunched without clearing data; it returned to the Owner dashboard,
  rather than Activation. A further post-restart workbook retry is recorded
  below only if actually completed; do not infer success from package identity.
- The same APK was installed in place on Employee tablet emulator-5556 using
  adb install -r -t (Success), then MainActivity was started. No role promotion,
  data reset or quota override occurred.
- Windows source checkout is at f291e77. A fresh release build rerun completed
  successfully (exit 0, 52.7 seconds) and produced the existing Release folder's
  KALLAH_POS.exe and assets. No installer, R2 publish or deployment was run.
- End-to-end LIVE IMPORT IS NOT COMPLETE. Owner access and the parser crash are
  fixed, but Hosting still must provide explicit units/categories/products
  limits. The workbook's 121 products have not been saved on the live emulator.
  Disposable-fixture import/reimport passing is not live-device acceptance.
- Post-restart retry also reached validation: while the user interacted with
  the Owner emulator, a fresh capture showed the upload busy indicator, then
  another capture showed the same missing Hosting quotas message with no rows
  saved. No isolate exception appeared. File picker selection itself was not
  observed in this retry, so this is a validation-result observation, not a
  claim that an unattended picker/save workflow completed.

### Offline-first import quota correction - 2026-12-04

The user explicitly corrected the earlier import policy: importing must validate
against the existing local SQLite tables and save offline; an absent Hosting
row-cap field must not be a prerequisite. This supersedes the earlier missing
quota blocker recorded above. No quota value is fabricated or cached as a grant.

Approved existing POS paths:
- data_import_service.dart: optional locally cached row caps; one shared helper
  for legacy and v3 imports checks explicit caps (including zero) against SQLite
  counts within the transaction. Missing row caps/snapshot do not block import.
  Malformed cached caps still fail. Role/branch/feature and signed write-lease
  checks, duplicate resolution, atomic preview rollback and typed queue capture
  remain in place. No network request is introduced.
- administration_module_test.dart: devices-only and absent-cap offline commits,
  duplicate reimport, explicit zero/batch-boundary rollback, legacy CSV caps, and
  the real 121-product fixture using the devices-only response.
- PROJECT_CONTEXT.md: this correction and actual verification/device results.

API inspection: org_plans currently has only device_limit. Existing system-sync
response {devices:N} is valid and requires no new field/schema or deployment for
this POS fix. The user authorized relevant API edits; existing system_sync.py
comments and API handbook clarify omitted row caps do not block offline import.
Existing API device-system-sync mocked tests: 22 passed. No Hosting SQL/deploy,
Admin change, fake plan limits, new dependency/file or schema change.

First focused test run exposed two fixture hard-delete attempts rejected by the
existing SQLite guard. Fixtures now soft-delete their cached cap rows instead;
the protection was preserved. Final focused checks/device acceptance follow.
Focused final checks before native acceptance:
- 8 selected POS tests passed (44s): verified Owner denial boundaries, devices-
  only/absent-cap offline save/reimport, explicit zero and multi-row cap rollback,
  legacy CSV optional caps, typed atomic lifecycle, supplied 121-product file
  with devices-only limits, and Administration full lifecycle.
- Targeted analysis: zero errors/warnings, 14 existing informational style
  findings. Changed regions formatted; unrelated formatter churn was removed.
- API existing mocked device-system-sync tests: 22 passed; diff checks pass.
- Android/native runtime acceptance is still pending at this source checkpoint.

Latest workbook follow-up - 2026-12-04:
- User explicitly requested replacing the emulator's old workbook with the
  latest Downloads copy. Source modified at 07:15:43, 60,963 bytes, SHA256
  459784bf262a6b0a00d6b7e9f765f7552785471a24f0ac758fddbab05219617e.
  adb push replaced the same emulator Downloads filename; device SHA256 matches.
- Latest workbook marks Piece/pcs row 18 as SKIP. The parser previously accepted
  only UPSERT/DEMO, so the first latest-file focused test correctly exposed that
  unsupported action. The workbook itself was not edited by Codex.
- Existing data_import_service.dart now accepts SKIP, retaining skipped unit
  references only for read-only existing-code resolution. Products reuse that
  SQLite unit without creating or renaming it. Missing/ambiguous references
  still fail atomically. UPSERT unit lookup also matches its supplied symbol
  against existing unit_code to avoid creating duplicate PCS when labels differ.
- Existing data_import_page.dart labels skipped DEMO/SKIP rows accurately.
- Existing administration_module_test.dart covers UPSERT code reuse, SKIP unit
  preservation, missing-reference rollback, and this latest exact workbook with
  a pre-existing PCS under a different display name. All 10 selected import
  checks pass (33s). Real-file fixture: 141 UPSERT rows, 16 skipped, 4 new units,
  16 categories, 121 products and 121 branch prices = 262 typed commands; existing
  PCS is retained. Reimport adds no duplicates and foreign keys are clean.

Native checkpoint before this workbook follow-up:
- Offline-only source 0c0b936 Android debug build passed (744.8s) and was installed
  in place on both emulators; Owner dashboard retained after restart. APK SHA256
  92ed949e55c3c3d65263471e615d06e0b48cfda782439ffe4525ffa9e67b1932.
- Windows release for 0c0b936 passed (381.3s). No installer/R2/Hosting deploy.
- API contract clarification a09799b pushed on Publish after clean rebase onto
  concurrent remote 5fd7f3b; those unrelated Admin-auth changes were preserved.
  API response behavior unchanged; no API deploy needed for local import.
- Latest SKIP/PCS follow-up final native build and live save verification follow.

Existing local product identity follow-up - 2026-12-04:
- Final d124799 Android APK build passed (171.3s), SHA256
  65008db005f27539844ece71cb4b9fb3b07a34ffb45c925b92b947ecd537da70;
  both emulator in-place installs and MainActivity launches passed. Windows
  release for the same source passed (153.3s). Owner activation was retained.
- User-assisted real-device upload progressed beyond missing quotas and PCS
  matching, then a fresh screenshot showed Product row 42: name already exists
  with another identity; supply existing_product_code. No import job was saved.
  This exposed a remaining mixed-catalogue gap that an empty product fixture
  did not cover, rather than a successful live save.
- Existing data_import_service.dart now reuses one unique tenant-local exact
  trimmed/case-insensitive product-name match when neither explicit code nor
  SKU-derived UID resolves. Keeps original item_id/item_uid/item_code. Explicit
  identities remain authoritative, conflicting/ambiguous names and incompatible
  item types remain rejected. Multiple workbook rows cannot bind one product.
- Existing administration_module_test.dart now verifies stable identity across
  changed workbook SKU and atomic ambiguous-name rejection. The actual workbook
  fixture seeds both existing PCS and a manually created product under another
  UID/code: 261 new plus 1 updated business records, 262 commands, 121 products,
  safe reimport and clean FKs. Both focused checks pass (11s). Targeted two-file
  analysis: zero errors/warnings, same 14 informational findings. Changed regions
  formatted; diff check passes. No workbook/schema/API behavior change.
- Native rebuild and real-device save for this product-identity correction are
  pending at this checkpoint and must not be inferred from prior builds.
Final 3899fbd native builds - 2026-12-04:
- Android default multi-ABI debug build passed (222.8s), APK SHA256
  105bfed6e00ae50150658563be7096b45a06d87f4e6c949779ae55e9ce5627cf.
- Windows release build passed (156.5s) in the existing clean C: checkout.
- User saved the source workbook again at 07:39:56, now 60,973 bytes, SHA256
  e9d66e3c5ad32d4034953251e7cf16503b114624b76e02dc392d64413149e7b0.
  Cell values compared against the earlier emulator copy are unchanged; latest
  bytes were pushed over the same Downloads filename and device SHA256 matches.
  The latest exact-file focused test passed again (20s), with existing identities.
- No workbook content was edited by Codex. Preserve explicit existing codes
  when renaming manually created products; the no-code fallback matches one
  unique current name, not a durable alias for every future SKU/name change.
- Final 3899fbd APK was installed with adb install -r -t on Owner phone and
  Employee tablet; both returned Success and MainActivity launches succeeded.
  No reset, credential/role change or quota override was performed.
- During final UI reconnection, Computer Use reported that the user pressed
  physical Escape and stopped Computer Use. No further UI input/capture was
  issued. Therefore final live upload preview/Confirm & Save after 3899fbd is
  NOT VERIFIED. Do not claim the 121 products have been imported on-device.
  Last directly observed validation (d124799) failed atomically at the existing
  product name collision; 3899fbd repairs that case and focused fixtures pass.
- Resume only when the user requests further device work. Latest workbook is
  already in Owner emulator Downloads and final source/native APK are ready;
  final manual/observed import acceptance is the remaining step, not Hosting
  quota provisioning or an API deployment.


## 2026-12-04 - Onboarding-format local Excel export

User explicitly requested a separate Dart export engine and Export screen that
exports SQLite content into the same onboarding workbook pages/columns, with
complete-workbook and individual-page download. Existing autonomous completion
and commit/push authorization applies. No new folders, dependencies or schema.

Implementation:
- NEW lib/features/administration/data_export_service.dart: DataExportService
  reads a consistent local SQLite transaction after Administration export
  feature/Owner-or-Manager authorization. Exports 00_START_HERE plus all 12 data
  sheets, or 00 plus one selected sheet. Exact data-sheet names, column order and
  required-field markers match .ai/KALLAH_Customer_Onboarding_v3.xlsx. Existing
  import sheet/master/product column constants are reused (metadata exposure
  was committed concurrently as 384cfbb; preserve that commit).
- MODIFY lib/features/administration/data_management_page.dart: replaces the
  eight legacy dataset/CSV selectors with full-workbook or numbered-sheet XLSX
  selection, existing cross-platform FilePicker.saveFile and job history.
  Old AdministrationService.exportDataset remains available for compatibility.
- MODIFY test/administration_module_test.dart: two focused actual-SQLite tests
  cover template headers, complete/single sheet, native numeric values,
  leading-zero identities/phones/barcodes, formula-like text preservation,
  tenant/branch isolation, denied export roles/features, stock and credit
  allocation balances, legacy supplier terms, resources/assets, no business
  outbox writes, redacted PREPARED history, clean foreign keys, and compatibility
  with the existing onboarding parser after reviewing supported sheet actions.
- Workbook ZIP/XML encoding runs in an isolate using a plain snapshot payload;
  the database and widgets never cross the isolate boundary. Asset joins are
  batched. No artificial row cap or silent truncation; Excel capacity failures
  are explicit. Credentials/login names/security settings/raw JSON are excluded.

Coverage and meaning (do not overclaim full database backup or import support):
- 01 branch/contact/allowlisted settings; 02 branch roster/staff profiles;
  03 tenant categories/global units; 04 branch-linked item master/prices;
  05 CURRENT stock balance; 06 customers/groups/contacts/credit limits;
  07 suppliers/terms/contacts; 08 CURRENT outstanding obligations net of
  APPLY/REVERSE allocations; 09 tables; 10 cash session openings, posted
  expenses and recurring schedules as separately labelled record types;
  12 assets/equipment, purchase cost, supplier, custodian, warranty/AMC and
  scheduled service date where stored. Non-deleted inactive records are kept.
- 11_DISCOUNTS_OFFERS intentionally has headers only: there is no persistent
  offer/promo master in the current SQLite schema. Applied invoice discounts
  must not be invented as offers. Fields with no approved stored equivalent
  remain blank. Financial year start is the configured month, documented in
  the row notes. Original external SKU is not retained independently; exported
  SKU and existing_product_code use the actual stored local item code.
- All exported data rows start SKIP, so a snapshot cannot accidentally post
  stock/credit/payroll entries. 00 explains that only 03/04 currently support
  UPSERT import after review; other sheet mappings were not expanded here.
  Current stock/dues are explicitly dated/labelled, not historical openings.
- EXPORT audit records mean PREPARED, not proof that the user saved the picker
  destination; cancellation remains correctly reported by the UI.

Basic verification actually run:
- Focused Flutter test --no-pub test/administration_module_test.dart
  --plain-name 'Onboarding export': 2 passed.
- Targeted Dart analyze on new service, export screen, existing import service
  and administration test: 0 errors, 0 warnings; 14 pre-existing curly-brace
  informational findings only. New service/screen have no analysis findings.
- New service/screen and newly added test region formatted; legacy fixture/test
  formatting preserved. git diff --check passed.
- Native Android/Windows rebuilds and live save-picker/device downloads have
  NOT been performed for this export change. Existing installed APKs from
  3899fbd do not contain it; rebuild/restart the app before manual acceptance.
- No API/Admin repository edits, live Hosting SQL, deployment or R2 publish.


## 2026-12-05 — DEV/TST signed write-lease public keys

- `SignedEnvelopeVerifier.forEnvironment` now has the supplied DEV and TST
  Ed25519 public verification keys as source-pinned defaults.
- Existing `--dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX_DEV=...` and
  `--dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX_TST=...` overrides remain supported.
- Only public verification keys are embedded in POS. Matching private signing
  keys remain in the API Hosting environment and must never enter the app.
- The legacy/PRD fallback is unchanged; no PRD key was supplied or modified.
- Rebuild and reinstall POS after this source change for the defaults to take
  effect. Targeted verifier tests added to sqlite_system_sync_test.dart.

## 2026-12-05 — Excel inventory import and manual DEV sync

- `controlling_engine.dart` drains runnable outbox batches before snapshot
  recovery and pulls, including when System Sync reports a recoverable hold.
- `inventory_service.dart` and `business_transaction_engine.dart` convert
  eligible inventory rows saved by older imports into stable v2 commands.
  They use a verified branch write lease and preserve the original queue
  events until a matching APPLIED receipt. The migration leaves unresolved
  rows and terminal conflicts visible for reconciliation.
- `data_import_service.dart` gives new onboarding products and categories
  stable branch-specific catalog codes. Existing records keep their codes.
  DEV API v2 accepts the snapshot's starting revision for older inventory
  records when they receive their first command.
- Dart analysis passed for the modified Dart files. The focused SQLite tests
  and a local two-device Flask integration passed with the actual 121-product
  workbook, 263 uploaded commands and matching inventory on Device B. The
  legacy import also replicated its opening stock exactly once. The broader
  Flutter run had 53 passes and three failures reproduced at the original
  branch head in the policy inventory, migration and Credit catalog tests.
- Physical-device and live DEV testing remain pending. The broader module
  graph proposal still requires canonical writers and read projections.

## 2026-12-05 - Onboarding duplicate master-name resolution (Moto)

User approved changes to existing data_import_service.dart,
test/administration_module_test.dart and this context file, plus an in-place
Moto APK update and upload verification. No new source file, dependency,
SQLite schema, API/Publish/PRD change or Hosting data reset is authorized.

Moto ZD2232WCSL (com.dnatechy.kallahpos 1.2.0+5) reproduced
"Ambiguous Units: Cup. Specify an existing code." using a read-only snapshot
of the user's Updated KALLAH_Customer_Onboarding_121_Products.xlsx. Its exported
unit catalogue contains Cup/CUP and Cup/U41. _productUnit previously searched
by name before honoring the skipped workbook unit's code, so it rejected the
duplicate name before considering the supplied CUP symbol.

The importer now resolves a SKIP unit's existing_code (preferred) or unit_symbol
first. A known display name must include that resolved unit among its live
matches; legacy workbook aliases with no local name match remain supported.
No-code name lookups still reject ambiguity. Missing/unknown codes, multiple
aliases, unrelated named units and inactive unit references remain rejected.
Existing units, product identities, signed write authorization and atomic
preview/commit/outbox behavior are preserved.

The first in-place APK update removed the Cup error and exposed the next
ambiguous product reference: Ice Cream exists as CAT016 and CAT021. The user
then explicitly selected CAT016 and approved category reference support in
the same three files. SKIP category rows with an explicit existing_code now
supply read-only product references through the shared master resolver, scoped
to the activated tenant. SKIP without a code and DEMO rows are not category
references and never become writes; unresolved product ambiguity still fails.
The workbook's parent_category_name value 47 is not treated as a database ID
or category code. It is not validated/applied on a skipped master.

Original Downloads workbook was not edited. A temporary/device review copy,
Updated_KALLAH_CAT016_Review.xlsx, changes only 03_CATEGORIES_UNITS!H17 to CAT016.
All other ZIP entries and worksheet cell XML were compared and are unchanged.
Artifact workbook tooling is unavailable in this session; the single-cell
review-copy adjustment used .NET ZIP/XML. No formulas were recalculated or
unrelated fields changed. Source snapshot SHA256:
c9b9627b6d2cbd3f9182cf9cb543ad09944b0daacc7ccd9e2dc78f3354ac7d53.

Verification:
- New duplicate-Cup regression failed against the original importer with the
  same observed Moto error before the fix.
- All 24 selected Onboarding tests pass, including both code sources,
  existing-code precedence, unchanged units, repeat import, preview rollback,
  six invalid-reference cases, legacy display aliases and prior import/export
  cases. The first post-fix run exposed missing expectedBranchUid in new test
  commits; fixtures were corrected without changing the branch safety gate.
  Six further cases cover CAT016 selection without category mutation/commands,
  code-less SKIP, ignored DEMO, unknown/wrong-name codes and inactive categories.
- Targeted Dart analysis: zero errors/warnings, 14 existing informational lints.
- First Android ARM64 debug build passed (109.1s), install -r -t succeeded on
  Moto, and the existing activated KPS Bakery/Mangal Nagar session survived.
  Final category-capable ARM64 debug rebuild passed (27.8s), with SHA256
  7455229cecd92032d68d670905325fd104d571fe095b75ce2747bfdd252fea0c.
  Second install -r -t succeeded and the existing activated session survived.
- Fresh Moto Upload & Validate selected Updated_KALLAH_CAT016_Review.xlsx and
  displayed "File format is valid", Rows: 5, Errors: 0, Skipped: 153, and
  Business records: 10 new / 0 updates (5 products plus 5 branch prices).
  All five expected products and prices were visible in the native preview.
  Workbook Main Branch -> activated Mangal Nagar (B46) mapping remains unchecked.
  Confirm & Save was not pressed. No import commit, Hosting upload acceptance
  or multi-device convergence is claimed. Original workbook still needs H17
  set to CAT016 for this disambiguation, or use the review copy in Moto Downloads.
- Final changed regions formatted; git diff --check passes. Source push is
  separate from the local Moto debug update. No Windows build or R2 release.

The reviewed workbook currently has 122 product rows: 117 SKIP and 5 UPSERT
(BADAM MILK, BOOST, HORLICKS, VARA SUKKU, ICE CREAM - 50 Rs). Its filename's
121 is not its current row count. Upload validation is not Hosting acceptance;
the five UPSERT rows must still be reviewed before any live save/sync.

## 2026-12-06 - Persistent activation and durable multi-device sync repair

Owner preapproved investigating and implementing the sync/activation defects,
testing both emulators, and continuing without waiting for further permission.
Reuse existing files; preserve every encrypted database and queued command.
POS work stays on v1.0.1. API changes belong only to the clean DEV checkout at
D:/My Project/WebApp/api.kallah.in/dev, branch Dev_v01. Publish/PRD, TST, Admin,
R2 releases and schema/migrations were not changed.

Observed and fixed:
- A fresh signed write lease was rejected when server time was only about
  785 ms ahead of the device. sync_policy.dart now tolerates at most five
  minutes of positive clock drift, retaining signature, scope, actor, function,
  device, installation and expiry checks. Tablet network time was corrected;
  it had drifted by hours, which this tolerance deliberately does not accept.
- controlling_engine.dart polls the selected page every two seconds, schedules
  committed outbox work immediately, clears stale page holds on navigation,
  and does not let original-image synchronization block business work. A
  five-second network check detects interface changes and probes the pinned
  environment's public health endpoint during retries when the LAN IP stays
  unchanged. Health only triggers authenticated negotiation, never permission
  grants or queue acknowledgement. Media remains throttled independently.
- business_transaction_engine.dart explicitly marks saved v2 source rows dirty
  because the v2 PULL marker suppresses legacy dirty triggers. Typed commands
  carry hash-bound local receipt metadata; graph commands freeze the stamped
  saved graph. Only an authentic matching APPLIED receipt can mark unchanged
  rows SYNCED. Later edits, other pending/shared-child commands and unresolved
  legacy events retain dirty state. Linked legacy import events settle before
  their row ACK. Persisted command bodies remain immutable on retry.
- Itemized snapshot recovery can hydrate independent records while an unrelated
  offline command remains pending. Related proposals and incomplete financial
  projections still hold their checkpoint. Bulk snapshots retain the broader
  local-work guard; no missing financial data is acknowledged.
- app.dart shows pending/server-support messages separately from real review
  cases. Unsupported domains remain queued; no fake APPLIED/SYNCED state.
- activation_service.dart and secure_device_store.dart persist a refresh
  request UUID before sending, reuse it after timeout/restart, and sign that
  request with proofs derived from existing device/license keys. Raw keys and
  passwords are not added to refresh requests. Successful rotation clears the
  pending request in the same secure session record. An outdated cached license
  date no longer discards registration before checking current server renewal;
  offline use still requires the existing valid cached lease/license.

DEV API dependency: auth/service.py, auth/routes.py and devices/service.py add
registered-device refresh protocol 2. The same pending request returns the same
successor after a lost reply; invalid/stale tokens cannot revoke another login.
An expired 7/30-day auth-session window may renew only after checking the current
installation, key proofs, active device/license/tenant/branch/user grants and
finite license expiry. Explicit session revocation is never overridden. Identical
activation retries also reuse their initial session rather than revoking it.
Deploy this DEV API change for the complete retry/long-lived login guarantee.
Old servers ignore the new optional refresh fields and retain old behavior.

Verification actually performed:
- 84 affected Flutter tests passed: 43 sqlite_system_sync tests in the final
  rerun, plus 41 passing billing/inventory/media/secret-recovery tests from the
  preceding combined run. Restored all preexisting Credit assertions, changing
  only its obsolete expectation that an absent module remains disabled; current
  catalog membership removes it. Updated stale schema/table-count assertions
  to the already-existing v10/48-business-table contract; no schema change.
  Coverage includes clock drift, replay/lost receipts, edit-in-flight ACKs,
  pending/conflict preservation, itemized recovery, two-second polling, page
  switch during retry, same-LAN reconnect, independent media, refresh across
  restart, proof contract vectors and online renewal of an expired cache.
- Final targeted analysis: zero errors, one preexisting DashboardPage.testing
  warning, 46 informational findings. git diff --check passed.
- DEV API's 64 related disposable-database/mocked tests passed, including 14
  activation/registered-refresh tests with actual fixture SQL. A separate
  synthetic contract check exercised all eight inventory handlers with the
  added receipt metadata. These are local tests, not Hosting acceptance.
- Android arm64/x64 debug build passed. APK SHA256:
  302acecefc9d530a2e8872997b47fd12f3b82c4ed5904c6d661306245efb3fb7.
  In-place install -r -t succeeded on emulator-5554 and emulator-5556. Both
  reopened KPS Bakery/Mangal Nagar Dashboard using their retained registration,
  without entering activation credentials. Their files/kallah.db remain present
  (1949696 and 1933312 bytes at installation verification). Moto disconnected
  before this final build and has not received it. No Windows build/R2 release.
- Runtime read-only inspection: 5554 is OWNER user 2076/device 2027; 5556 is
  EMPLOYEE user 2079/device 2028, not Owner. Both are DEV tenant
  5886507036009367961/branch 2016. Current API capabilities advertised only 11
  supported domains; sales_document was absent. No role escalation was done.
- Real UI checkout saved one BADAM MILK service cash bill for Rs25 per emulator:
  tablet online, phone with Wi-Fi/mobile data disabled and Android reporting
  no active default network. Each SQLite bill is POSTED/NOT_SYNCED, with one
  immutable sales_document PENDING command. Test bills are retained, not deleted.
  Tablet manual refresh correctly reported waiting for server support/access.
- Phone was force-stopped and reopened with no active default network and
  reached Dashboard using its cached signed offline authorization. Wi-Fi and
  mobile data were restored to their original enabled state afterward; runtime
  capability negotiation then recovered automatically to compatible/ready.
  Post-restart runtime counts retained one pending Sales command and reported
  three unresolved legacy events on the phone; these were not deleted or
  reconciled and still need source-event inspection. No all-clear is claimed.

Remaining work / important limitation:
The 15 broader module domains in DEV API sync/service.py, including
sales_document, are intentionally not advertised: their complete canonical
writers/read projections are unfinished. Graph bodies currently receive a
repairable canonical-projection-required hold. This task's auth deployment does
not implement those writers. Sales transfer between Moto and emulators and
all-table convergence therefore remain incomplete; NEVER claim they passed or
mark pending bills SYNCED to hide the gap. Inspect current DEV canonical schema
and extend the reviewed source adapters before negotiating these domains.
Existing ops_documents/ops_document_items/fin_payments use a different contract
from local pos_sales/pos_sale_lines; copying graphs or replaying partial headers
would lose or duplicate financial/stock facts.

Live DEV hosting deployment is not performed: no SSH config/profile or hosting
connector was available, and the supplied DB configuration is hosting-local.
The original exact reason both old processes showed INVALID_SESSION is not
proven without server logs/session metadata. Source-level refresh failure paths
are reproduced and fixed. Already explicitly revoked sessions must not be
silently revived; use the normal authorized reauthentication/recovery flow if
needed. No key rotation, grant changes, queue reset or database deletion occurred.
DEV API source was committed and pushed as d139c88 on Dev_v01; this is separate
from hosting deployment. Its handbook contains one guarded DEV deployment block.


## 2026-12-06 — Approved financial graph implementation handover

Owner requested pushing current work before the context limit. This is an
incomplete live-sync task; do NOT claim recovered bills or real device convergence.

POS changes on v1.0.1:
- Existing InventoryBusinessCommand captures actual cash/credit inserts/updates
  under the same transaction, bounds graph size, rejects untracked SQL writes,
  freezes saved source facts and preserves exact hash-bound retries.
- Register cash/credit step and credit term sources in the existing adapters.
- Sales graph includes referenced cash session parents for another device's FK
  resolution. Customer price tombstones preserve verified identity/history and
  tolerate already-newer or absent local tombstones.
- No schema bump, activation reset, data deletion or dependency change in POS.

Completed verification: 61 targeted POS tests pass; arm64/x64 debug APK built
and installed in place on both emulators. SHA256:
455e96ee6d7b640b38161e0e4b8d343565cc26760c3194640e3973fc3265584e.
The new writer in API Dev_v01 has 75 passing targeted tests and an unexecuted
DEV-only migration. See the API .ai/ChatGPTHandBook.md dated handover for exact
schema, deployment restrictions and required remaining financial mappings.

Actual post-install: 5554 owner device2027 and5556 employee device2028 retained
active DEV sessions/dashboard. Pending command counts phone1/tablet3; unresolved
legacy counts phone3/tablet4. Last controller hold system_sync_unavailable.
Fresh runtime SQL evaluation is unavailable (VM compile error113); Flutter attach
HTTP connection retries despite native WebSocket inspection. No queue was reset.

Next: review/deploy Dev_v01 via existing shared gateway mechanism, apply only
DEV migration, check stable product UID identity, diagnose current system-sync
failure, automatically recover original immutable pending commands and inspect
legacy source events. Verify actual matching hosting receipts, both directions,
offline reconnect, auth recovery and all three channels before marking complete.
Some advanced credit/supplier/evidence writer paths intentionally remain held;
they are not complete. Moto disconnected. Hosting/TST/PRD/Publish/.env/keys untouched.

## 2026-12-06 — Billing top-bar Printer Setup, Auto-Print on Save & Business-Branded Receipts

- Added a device-local bill printer icon (`ValueKey('bill-printer-config')`) to the top workspace strip of `lib/features/sales/sales_new_bill_page.dart` with an active green indicator when auto-print is enabled.
- Tapping the printer icon opens `_BillPrinterSetupPage` featuring an **Auto-print bill on Save** toggle (`ValueKey('bill-auto-print-toggle')`) directly above the existing `PrintTestView` printer configuration console (Bluetooth, USB OTG, Network ESC/POS, OS Queue, System Dialog, 58mm/80mm/102mm/A4/A5 layouts, Auto Cut, Preview, Test Print).
- Created `lib/core/common/print/bill_printer_config.dart` to persist device-local auto-print toggle, active paper layout, and per-layout printer profiles in `SharedPreferences` (and overlay/sync with `AdministrationService` `device.printer.layouts` when available so both Owner and Employee devices work seamlessly).
- When Auto-print is ON, posting a bill via **Cash**, **UPI**, or **Credit** (never on Hold) automatically renders and submits the bill PDF to the configured printer immediately after SQLite commit; printer errors are caught non-fatally so the saved bill is never lost.
- Removed hardcoded `"KALLAH"` / `"KALLAH POS"` branding from customer bills and test receipts in `lib/core/common/print/print_engine.dart`, `lib/core/common/print/printer_layout_renderer.dart`, `lib/core/common/print/print_test_view.dart`, `lib/features/administration/printer_setup_page.dart`, and `lib/features/sales/sales_history_page.dart`; receipts now print the actual tenant business name (`database.readSystemBusinessName()` with `org_branches.branch_name` fallback) plus branch subtitle and configured receipt footer.
- Verification: `flutter analyze` (0 errors, 0 warnings) and `flutter test test/print_engine_test.dart test/sales_billing_test.dart test/sales_redesign_test.dart` passed (including new `BillPrinterConfig` persistence and business-branded PDF assertion with zero `KALLAH` text). Physical thermal/Bluetooth printer acceptance on device remains to be verified manually by the owner.

## 2026-12-06 — Default Track Inventory Stock OFF for New & Bulk-Imported Products

- Changed `lib/features/inventory/inventory_product_detail_page.dart` so newly created products (`_isNew == true`) default `Track Inventory Stock` (`_trackInventory`) to **OFF** (`item_type = 'SERVICE'`), while existing products retain their saved `item_type` and can be toggled ON/OFF anytime.
- Updated `lib/features/administration/data_import_service.dart` (`_inspectOnboarding` & `_commitOnboarding`) so Excel bulk onboarding import (`04_PRODUCTS_PRICING`):
  - Defaults new imported products to `SERVICE` (`track_stock = 0` / Track Inventory Stock OFF) when `track_stock` is blank, `NO`, `FALSE`, `0`, or `OFF`.
  - Allows explicitly enabling tracking per row via `track_stock = YES` (`TRUE`/`1`/`ON`), and preserves an existing product's `item_type` on repeat Excel imports when `track_stock` is left blank.
  - Accepts both `PRODUCT` and `SERVICE` in `mst_items.item_type` during repeat onboarding imports.
- Verification: `flutter analyze` (0 errors, 0 warnings) and `flutter test test/administration_module_test.dart test/inventory_module_test.dart` (38/38 passed). Rebuild/install APK for device verification.

## 2026-12-06 — Multi-Device Prefixed Document & Bill Codes (`BA0001`, `BB0001`, `BC0001`, ...)

- Added deterministic device-letter helpers (`deviceIndexLetter`, `deviceLetter`, `parseDeviceTaggedCode`, `formatDeviceShortCode`, `nextDeviceUniqueNumber`, and `nextCode(..., includeDeviceLetter: true, padWidth: 4)`) to `lib/core/common/module_foundation/module_foundation.dart`.
- Branch devices in `org_devices` are ordered by `device_id ASC` (1st = `A`, 2nd = `B`, 3rd = `C`, ...), so every synced terminal in the branch computes the same letter for each device even when offline.
- Applied device-letter prefixes across all applicable document flows while preserving unique technical IDs and legacy fallback:
  - Bills & Held Drafts (`lib/features/sales/sales_service.dart`): `POS-A0001-<uid6>` -> `BA0001` / `HA0001`, `POS-B0001-<uid6>` -> `BB0001` / `HB0001`.
  - Quotations & Proforma (`lib/features/sales/sales_service.dart`): `QA0001` / `QB0001`, `PA0001` / `PB0001`.
  - Orders (`lib/features/orders/orders_service.dart`): `ORD-A0001-<uid6>` -> `OA0001`, `OB0001`.
  - Returns (`lib/features/returns/returns_service.dart`): `RET-A0001` -> `RA0001`, `RB0001`.
  - Purchases (`lib/features/purchase/purchase_service.dart`): `PUR-A0001`, `PUR-B0001`.
  - Cash Shifts (`lib/features/cash/cash_service.dart`): `cs-A0001-<uid6>` -> `SA0001`, `SB0001`.
- Verification: `flutter analyze` (0 errors, 0 warnings) and `flutter test test/sales_redesign_test.dart test/sales_billing_test.dart test/orders_redesign_test.dart test/returns_module_test.dart test/cash_module_test.dart` (25/25 passed). Rebuild/install POS APK on devices for multi-device testing.

## 2026-12-06 — Non-Blocking Billing Checkout Confirmation Banner Above Payment Buttons

- Removed the bottom slide-up `SnackBar` (`_notice(summary)`) on bill checkout in `lib/features/sales/sales_new_bill_page.dart` so Hold / Cash / UPI / Credit buttons are never covered during fast consecutive billing.
- Moved `_StatusSuccessBanner` directly above `_BillActionsBar` (right above the customer selector & Hold / Cash / UPI / Credit buttons), auto-dismissing after 4 seconds or via its close button.
- Verification: `flutter analyze` on `lib/features/sales/sales_new_bill_page.dart` (0 errors, 0 warnings) and `flutter test test/sales_billing_test.dart test/sales_redesign_test.dart` (16/16 passed). Rebuild/install POS APK for device verification.

## 2026-12-07 — Pin PRD Ed25519 Lease Public Key for Dynamic DEV/TST/PRD Builds

- **Problem:** When a POS APK built without `--dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX` (e.g., DEV/TST or default release build) was activated against **PRD** (`https://api.kallah.in/prd`), `SignedEnvelopeVerifier.forEnvironment('prd')` returned an unconfigured verifier (`configured == false`). As a result, `lib/app.dart` set `writeLeases = null` and `replica = null`, System Sync silently skipped caching `signed_write_lease`, and bulk Excel import failed with `Bad state: A current signed Inventory write lease is required for onboarding. Run System Sync.` (even though TST worked because `tstDefaultPublicKeyHex` was already pinned).
- **Fix:**
  - Added `SignedEnvelopeVerifier.prdDefaultPublicKeyHex = 'e41be8a909e0f223a5abf5e88d3369127b7776fb8b5c3c591da5b8102b2aaa57'` (public verification key derived from Hosting PRD `KALLAH_LEASE_PRIVATE_KEY_HEX_PRD`; private key stays exclusively on Hosting) in `lib/core/common/sync/sync_policy.dart`, preserving `--dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX_PRD` / `KALLAH_LEASE_PUBLIC_KEY_HEX` overrides.
  - Updated `.ai/Scripts/Build_Android_R2.ps1` and `.ai/Scripts/Build_Windows_R2.ps1` so PRD builds also fall back to the pinned PRD public key when `KALLAH_LEASE_PUBLIC_KEY_HEX` is not explicitly set in the shell environment.
  - Extended `test/sqlite_system_sync_test.dart` (`DEV, TST and PRD lease verifiers use their pinned public-key defaults`) to verify PRD pinning alongside DEV and TST.
- **Verification:** `dart analyze lib/core/common/sync/sync_policy.dart test/sqlite_system_sync_test.dart` (0 issues in `sync_policy.dart`), `flutter test test/sqlite_system_sync_test.dart --plain-name "pinned public-key defaults"` (passed), ARM64 release APK built (`build/app/outputs/flutter-apk/app-release.apk`) and installed in-place (`adb install -r -d`) on `ZD2232WCSL`. Live PRD Excel upload acceptance on `ZD2232WCSL` after System Sync refresh pending user confirmation.
- **Follow-up fix (same day):** Windows R2 build `1.3.5+11` still embedded the DEV public key (`ad7cc72a...`) for PRD because the developer machine's User env var `KALLAH_LEASE_PUBLIC_KEY_HEX` held the DEV key and `Build_Windows_R2.ps1`/`Build_Android_R2.ps1` defaulted `-LeasePublicKeyHex` to `$env:KALLAH_LEASE_PUBLIC_KEY_HEX`. Fixed `sync_policy.dart`, `Build_Android_R2.ps1`, and `Build_Windows_R2.ps1` to prefer `KALLAH_LEASE_PUBLIC_KEY_HEX_PRD`, ignore legacy generic `KALLAH_LEASE_PUBLIC_KEY_HEX` values matching DEV/TST keys, and pass all three scoped `KALLAH_LEASE_PUBLIC_KEY_HEX_{PRD,DEV,TST}` defines on every build. Verified with `dart analyze lib/core/common/sync/sync_policy.dart` (0 issues) and `flutter test test/sqlite_system_sync_test.dart --plain-name "pinned public-key defaults" --dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX=ad7cc72aff5c543977612915f7d99b75944cf8a398439ec684dadd925fef8b59` (passed). Republish Windows (`windows-publish.bat` -> PRD) and install the new build to verify PRD Excel upload on Windows.

## 2026-12-07 — Commit Pending Local Scripts, Version Bump & LAN Printer Scanner Helpers

- Committed previously excluded local workspace files at owner request:
  - `pubspec.yaml` (`1.3.5+11` version bump from R2 Windows publish).
  - `.ai/Scripts/KALLAH_R2_Connect_All_v2.bat` and `KALLAH_Stable_Backup.bat` (local R2 mount and snapshot backup scripts; verified no embedded secrets).
  - `lib/core/common/print/printer_models.dart` and `lib/core/common/print/printer_device_discovery.dart` (Wi-Fi/LAN ESC/POS printer discovery models and subnet scanner helpers; UI picker wiring in `print_test_view.dart` remains optional follow-up).
- Verification: `dart analyze lib/core/common/print/printer_models.dart lib/core/common/print/printer_device_discovery.dart` (0 issues) and `flutter test test/print_engine_test.dart` (15/15 passed).

## 2026-12-07 — Crisp Option B 1:1 203 DPI Thermal Raster & `AMOUNT (₹)` Receipt Layout (`Dev_v01`)

- **Problem:** Thermal Bluetooth/Wi-Fi receipts on 203 DPI ESC/POS printers (verified on Shreyans KP-307 80mm) appeared fuzzy/uneven due to: (1) non-integer 300 DPI → 203 DPI downscaling + halo-bloating `minGray * 65% < 200` threshold in `PrinterEscPosAdapter`, and (2) per-line `₹` symbols forcing PNG rasterization on money lines while non-`₹` lines used vector Helvetica.
- **Changes (`Dev_v01` only; `Tst_v01` and `Prd_v01` untouched):**
  - `lib/core/common/print/printer_escpos_adapter.dart`: Added `targetDpiForDots(dots)` so 58mm (384 dots), 80mm (576 dots), and 102mm (832 dots) PDFs rasterize 1:1 directly onto the printer's native thermal dot grid (zero fractional resampling), with a crisp binary threshold (`155` direct / `160` area-average fallback) that preserves Tamil, English, and numeric edges without halo bloat.
  - `lib/core/common/print/print_engine.dart`: Added `detectCurrencySymbol` and `stripCurrencySymbol` so `receiptPdf` displays `AMOUNT (₹)` once in the table header and prints clean, uniform, right-aligned numeric values on item, subtotal, discount, tax, and total rows (eliminating mixed Helvetica/PNG fonts on numeric lines while keeping full Tamil + English + image support; bumped non-ASCII body weight to `w600` for solid Tamil loops at 203 DPI).
  - `test/print_engine_test.dart`: Added unit tests for 1:1 DPI mapping, light-halo rejection, currency symbol stripping, and mixed Tamil/English/numeric thermal receipt generation.
- **Verification:** `dart analyze lib/core/common/print/printer_escpos_adapter.dart lib/core/common/print/print_engine.dart test/print_engine_test.dart` (0 issues) and `flutter test test/print_engine_test.dart` (17/17 passed). Physical Bluetooth/Wi-Fi receipt sharpness acceptance on Shreyans KP-307 after DEV APK/Windows rebuild remains pending owner verification.


## 2026-12-08 - DEV branch receipt designs and shared branding

- DEV POS `Dev_v01` only. Administration > Printer Setup now has a separate Printer Connection & Test button, with a back arrow on the existing console, plus four receipt image choices: Classic Clean, Cafe Curve, Minimal Ribbon and Chef Frame.
- Branch owners/managers with receipt-setting permission can set a print name, subtitle, versioned logo and thank-you footer. Previews use the actual bill PDF renderer. Device printer endpoints, paper selection and auto-print stay local.
- Reuses `admin.business.receipt_template` and the existing `branch_settings` v2 domain. The local setting, audit and immutable outbox command commit atomically; offline commands remain pending. The older Business Settings editor preserves nested branding fields.
- Logo references reuse the existing branch media pipeline. UIDs include an environment/tenant/branch scope hash; original SHA-256 is verified. Devices keep their previous complete design while replacement media is unavailable. No image bytes, device paths or printer endpoints enter the branch setting.
- Common header/footer rendering is used by sales auto-print/reprint/share, purchase invoices, KOT, returns, cash, expenses and reports. Purchase output reads scoped stored invoice lines with current history permission and shows additional charges separately.
- Validation: 103 regression tests across print_engine_test, administration_module_test, purchase_module_test and sqlite_system_sync_test passed on the final source (103/103). Covers picker/save/back navigation, atomic offline queueing, permission failures, branch replica round trips, logo hash/pending fallback and narrow-paper purchase output. Generated 40 sales/purchase PDFs across all four designs and five paper layouts; inspected representative rendered layouts. Headless tests use test fonts; physical Tamil/currency print acceptance is still required.
- No API/schema, hosting, TST, PRD, Publish, shared environment file, activation key or financial-data changes.
- Live branch sync and physical printer acceptance require activated DEV devices; the two available emulators initially had only the legacy package, not an activated DEV package. DEV APK build/device verification results are recorded below.

- Final analyzer: zero errors and zero warnings (18 informational style notices). Final release APK build passed for ARM64/x64, version `1.3.7+13`, application ID `com.dnatechy.kallahpos.dev`, label `KALLAH POS DEV`; SHA-256 `04b57d0e5a007463e1c3a3948d8e5b03128c4ee0921abee8480c17c6b4e358b4`.
- Phone emulator: DEV APK installation succeeded. Android user 0 remained `RUNNING_LOCKED` after cold boot, so PackageManager filtered launcher activities; the expected activity is present in the APK and package resolver table. Launch verification remained blocked after a second cold boot with software graphics. No credentials, user storage or app data were reset. Tablet verification: DEV APK installed and launched successfully after a software-graphics cold boot; Android user was RUNNING_UNLOCKED, process stayed alive, no Flutter/AndroidRuntime errors, first-run LD activation form verified. No DEV credentials were entered.

- Remaining acceptance: unlock/recover the existing phone emulator OS, activate the fresh DEV packages with authorized DEV credentials, then verify receipt settings/logo delivery across live branch devices and physical printer output. This change does not claim those live checks passed.

## 2026-12-08 - Transparent PNG logos in dark receipt headers

- Moto showed a white rectangle behind the uploaded transparent chef PNG in Cafe Curve and Minimal Ribbon. The common PDF header added an opaque white container around every uploaded logo.
- `print_engine.dart` now keeps that padding transparent. Dark headers add a thin white contour using the logo's alpha silhouette, while retaining the original logo colors, transparent holes and aspect ratio. Light headers use the original image bytes. Processing affects rendered output only; stored media and branch settings are unchanged.
- Reuses the common header for receipt previews and document printing. No new files, packages, database, API or environment changes.
- Validation: 22 print tests passed, including alpha/contour pixel checks, wide/tall logo proportions, light-header preservation and sales/purchase PDF generation across all four designs and five layouts. Targeted Dart analysis: no issues.
- DEV ARM64/x64 release APK build passed (`1.3.7+13`, `com.dnatechy.kallahpos.dev`), SHA-256 `26a8bb175a9c010045f8dc73259dedc0c636083533bed51a5a23275f70622746`. Installed with `adb install -r` on connected Moto `ZD2232WCSL`; existing account opened without reactivation. The existing chef PNG, KPS Bakery name, Mangal Nagar subtitle and footer loaded from saved settings. Visually verified Cafe Curve and Minimal Ribbon previews: no white rectangle, thin white contour visible. Selected Chef Frame was retained; no receipt settings were saved during verification. Recent process logs contained no fatal/Flutter rendering errors. Physical printer output remains unverified.

## 2026-12-08 - Device-local printer dot-width control; font choices pending

- Owner requested four English fonts, two Tamil/regional fonts, a separate custom-font import/download screen and an editable printer dots parameter with its default shown below.
- Completed the independent dots changes in the existing print files: the shared dot-width input shows each layout's default (58mm: 384; 80mm: 576; 102mm: 832). Direct Bluetooth, USB and LAN output and saved profiles use the edited value; invalid widths cannot replace the saved profile. Width remains device-local, independent of branch branding.
- Direct ESC/POS rasterization now derives its DPI from the selected paper width and dots, preserving a 1:1 pixel grid for custom values as well as the existing defaults. Ink thresholds remain unchanged.
- Validation: 24 print tests passed, including Bluetooth edit/save and invalid-width rejection, profile round trips for all three direct transports and custom-width raster dimensions. Targeted analysis found zero errors/warnings and one pre-existing informational style notice in print_test_view.dart.
- DEV ARM64/x64 release APK build passed (`1.3.7+13`, `com.dnatechy.kallahpos.dev`), SHA-256 `38985efd10e10b57456c8bf0d70049bcdbd11b232095698a59fea4f19ac36f5d`. Updated connected Moto with `adb install -r`; existing account and branding loaded without activation. Opened Printer Connection & Test and visually verified the editable width field and `Default: 576 dots for Thermal 80mm` helper. No printer profile was saved or changed during device verification; no physical print was sent. Recent app-process logs contained no fatal/Flutter errors.
- Font implementation is still pending explicit approval for `assets/receipt_fonts/` (six font files plus their license text) under AGENT_RULES.md rule 1.4. Proposed English choices: Roboto, Open Sans, Lato, Montserrat; Tamil choices: Noto Sans Tamil, Noto Serif Tamil. Official Google Fonts source/license metadata was verified; combined font size is approximately 3.2 MB before APK compression. No new project files or assets were created.
- A second pending owner decision is whether imported custom font files must sync to every branch device (requiring proper DEV font-file transfer support) or stay on the importing device. Do not put large base64 font binaries into the branch settings outbox or assume the image-only media pipeline already accepts TTF/OTF.


## 2026-12-08 - Approved offline receipt fonts and branch custom-font media

- Owner explicitly approved `assets/receipt_fonts/` (six fonts and license text) and DEV API support so imported fonts reach every device in the branch. This resolves both pending decisions in the previous entry. Work is on POS `Dev_v01`; no production promotion is authorized.
- Printer Setup offers Roboto, Open Sans, Lato and Montserrat for English, Noto Sans Tamil and Noto Serif Tamil for regional text, plus a third custom-font option. The separate screen has back navigation, a Google Fonts download link, downloaded TTF/OTF selection, actual glyph preview and confirmation. Branch Save uses the existing atomic branch-setting/outbox/audit path. Printer endpoints, paper and dots remain device-local.
- `printer_models.dart` owns small font IDs/references and bounded Unicode SFNT validation. `print_engine.dart` registers local fonts and shapes selected English/Tamil text natively; a per-document Zone prevents concurrent prints from mixing fonts. `printer_layout_renderer.dart` applies the same selection to purchase and other shared document output. Old templates without typography retain their previous rendering until explicitly saved. `pubspec.yaml` bundles the approved assets and advances the DEV APK to 1.3.8+14; no dependencies were added.
- `data_import_service.dart` checks receipt permission before file selection/import and rejects branch changes. Custom fonts must be standalone Unicode Tamil TTF/OTF, at most 5 MB. Each revision has an environment/tenant/branch-scoped UID and SHA-256. `bill_printer_config.dart` retains the last complete design until both logo and verified font originals are available; binary font data and local paths never enter branch settings.
- `image_process_engine.dart` reuses original/history/pending metadata for receipt_font; font thumbnails are generated locally and never uploaded. Newly introduced font directories use hashed, short paths to avoid Windows MAX_PATH errors; existing image cache paths are unchanged. `media_sync_service.dart` opts into font manifests, validates pending font hashes and skips another branch's font references. Offline files remain pending across restart; a corrupt font cannot block unrelated photo uploads.
- DEV API companion changes are in `app/modules/media_sync/service.py` and `routes.py` of the current API Dev_v01 checkout. They add the receipt_font kind, correct MIME/size limits, owner/manager writes, branch-scoped object checks and original-byte/hash/Unicode validation before manifest publication. Legacy clients do not receive fonts without `include_receipt_fonts=1`. No SQL/schema, shared .env, gateway, TST, PRD or Publish changes are needed. Deploy through the existing `bash Scripts/hosting/deploy.sh --dev` mechanism before live custom-font use.
- Validation: 122/122 tests passed across print_engine_test, media_sync_engine_test, administration_module_test, purchase_module_test and sqlite_system_sync_test. Uses the real bundled fonts for distinct native glyph pixels, bold/normal output, 24 English/Tamil/paper combinations, concurrent renderer isolation, independent A/B media stores in both directions, offline retry/restart, wrong-hash/branch/permission rejection, previous-design fallback and branch-setting round trips. API test_app_updates.py: 31/31 passed, with fake R2 and route contract tests. The first combined run exposed a test-only native-font future created under a widget fake clock; setUpAll now completes shared font loading before widget tests. No timeout/assertion was relaxed.
- Targeted analyzer: zero errors/warnings; remaining informational notices are existing style issues. Release build, Moto UI and actual live branch font delivery status are recorded below after verification. Automated A/B uses fake HTTP/R2 and does not establish hosting deployment or physical printer output.

- Final DEV ARM64/x64 release APK built successfully: version `1.3.8+14`, package `com.dnatechy.kallahpos.dev`, SHA-256 `a788e754929922fb30fc0c894fe58d5eaa4953289b20d5c89ff5215a591abe5c`. APK identity was checked before attempting in-place install. Moto ZD2232WCSL was connected for the pre-update screenshot but disappeared from ADB before installation; `adb install -r` returned device not found. New font UI installation/acceptance is not yet verified on Moto. No device reset/uninstall or branch setting change was performed. Reconnect the Moto, install this DEV APK in place and verify the font picker/import/back controls and real print output.
- API source pushed on Dev_v01 as `bece9cb4fe136b7025754868a548338e1d9cb79c`. Owner must deploy through the existing DEV mechanism, then verify actual branch-setting plus font delivery from Device A to B and back. Until that is observed, only the automated isolated A/B file-sync checks are complete.


## 2026-12-08 - Moto receipt-font UI acceptance after reconnect

- Supersedes the earlier disconnected-device limitation: verified DEV APK identity and installed 1.3.8+14 in place with `adb install -r` on Moto ZD2232WCSL. Installation succeeded; KPS Bakery / Mangal Nagar opened without reactivation. A subsequent force-stop/relaunch also retained the existing active account. No uninstall, app-data reset, key rotation or data deletion was used.
- Visually verified all four English choices, selected Montserrat and saw the actual English sample/receipt preview change. Both Noto Sans Tamil and Noto Serif Tamil rendered the Tamil sample; the separate third custom-font option opened its own screen. Verified Android file-picker open/cancel, Download fonts opening fonts.google.com, browser return and the custom screen's top-left AppBar Back action. No font file was selected/imported/uploaded during device acceptance.
- After restarting and reopening Printer Setup, the stored Montserrat / Noto Sans Tamil selection loaded; the temporary Noto Serif Tamil preview selection was discarded. Existing business name, subtitle, chef PNG and footer continued to load. The Printer Connection & Test screen showed the editable 576-dot value and its Thermal 80mm default helper; no printer profile was saved or physical output sent.
- Native Android package diagnostics confirm versionName 1.3.8/versionCode 14. Recent app-process logs contained zero fatal, Flutter-error or layout-overflow signatures. The System & Maintenance screen also reported database integrity OK and zero FK violations after the in-place update.
- Current remaining acceptance is DEV hosting deployment of API bece9cb using the previously supplied consolidated command, then actual branch custom-font original delivery in both directions and physical printer output. Existing 122 POS / 31 API automated test results remain valid; this follow-up changes documentation only and does not claim live media transfer succeeded.


## 2026-12-08 - Common regional names, DEV-only owner testing candidate

- Owner's latest correction: complete POS/API Dev_v01 first; deliver a DEV build for owner testing. The earlier TST implementation was uncommitted and was backed up, selectively copied onto the existing DEV receipt/font baseline, and restored from both TST checkouts. No TST commit/push, hosting SQL/deployment, device installation or R2 publication occurred. Protected branches and shared .env remain unchanged.
- New lib/core/common/regional_name_service.dart contains one common contract/editor for PRODUCT, CUSTOMER, CATEGORY and SUPPLIER: entity type/UID, name field, original name, regional name and language. Administration > Business Settings > Names & regional language opens the editor; existing product editor has a Regional name entry. Branch settings choose Tamil, Hindi, Malayalam, Telugu, Kannada, Marathi or Bengali, and English/bilingual/regional-only names. Manual names are authoritative; keyless MyMemory suggestions are explicit, cached per environment/tenant/branch/language/source, bounded and optional offline. A failed suggestion never overwrites manual typing or blocks billing.
- SQLite version 11 creates mst_regional_names, branch/UID and logical-name uniqueness, source hash, soft deletion, actor/version metadata and ordinary NOT_SYNCED tracking. Writes reuse ModuleFoundation exact module permissions, leases, audit and immutable v2 commands. Four permission-filtered transport domains share this single table so inventory-only devices cannot read customer translations. ACK stamping reuses the existing version/hash-bound local receipt mechanism. Server identities resolve existing canonical customer/product/category/supplier IDs; no physical local IDs or unscoped name matching cross environments.
- Branch language and print mode reuse the receipt template setting. Changing language selects its correct built-in script font and clears incompatible custom-font references; changing only print mode preserves them. Existing template/media settings and device-local printer dots remain scoped as before. Added five Noto script assets and OFL licenses in the already approved receipt_fonts folder; existing English/Tamil choices remain. Custom-font validation checks selected script locally; DEV API accepts supported Unicode regional scripts.
- Sales and purchase lines capture all saved regional names within their transaction. Posted sales auto-print and reprint use saved lines. Regional-only and bilingual rendering apply to saved names; missing translations fall back to the original English name. Immutable graph audit images retain the optional display metadata for server changes/cold snapshots; API bounds and validates it. No network translation happens during printing and old pending command bodies are not rewritten.
- Existing CSV and onboarding XLSX import accept optional regional_name/regional_language columns, retain DEMO/SKIP behavior and use the same typed durable writer in the enclosing import transaction. Preview rollback includes names and commands. Onboarding export appends optional columns, keeps original column positions, and exports the selected branch language and matching source name. No spreadsheet template binary or dependency was added.
- Companion API Dev_v01 migration: .ai/database/migrations/20261208_regional_names.sql. Existing hosted DEV is dnatechy_kallah per app/core/config.py; never create dnatechy_kallah_dev based on an assumed name. Schema max is 11, schema min remains 7. New clients opt in with X-Kallah-Regional-Names: 1 on v2 transport; older clients keep their previous domain set. Apply the migration and deploy the API through the existing --dev gateway mechanism before updating devices. No live hosting or real-device bidirectional name synchronization has been verified yet.


DEV validation and handoff:
- Final eight-suite run exercised 150 tests: 149 passed; the export header test failed because optional columns had initially shifted customer/supplier column positions. The columns were moved to the end (preserving every existing position); that exact test then passed in a fresh isolated rerun. All schema11 compatibility/polling, migration, actual seven-script rendering, billing, purchase, font/media, generic storage, offline cache and import-preview rollback tests passed. Targeted analyzer reported zero errors and zero warnings; existing informational style notices remain.
- API test_operational_sync: 35/35 passed (disposable SQLite and actual route handlers). API test_app_updates: 31/31 passed in a separate process (fake R2). The injected error/retry fixtures deliberately emit an API error log; the unittest runner reports OK. No live hosting acceptance is implied.
- Built DEV APK v1.3.9+15 at build/app/outputs/flutter-apk/app-release.apk. aapt confirms com.dnatechy.kallahpos.dev / KALLAH POS DEV / versionCode15; SHA256 8fd173486b2d42b41e46dd1ef1be07fe507c1934c8f64ce5dd4d09a8815022c8. Moto still reports the existing DEV v1.3.8+14; this task has not installed or reset either environment's app. Deploy the DEV API and apply verified DEV SQL before installing schema11.
- Windows build was attempted from the same DEV source. NuGet's CMake TLS download failed; a normal-TLS download was verified against the plugin's pinned SHA256 and put only in generated build cache. Retry progressed to the printing plugin but its PDFium dependency download failed. No Windows executable or installer for this feature is claimed built. No TLS verification was disabled and no plugin, system trust store or unrelated Windows project was edited.
- Remaining owner acceptance: execute DEV deployment/migration, install the DEV APK, test Administration > Business Settings > Names & regional language, select language/type/source and save a regional name, verify regional-only/bilingual bill output, A -> hosting -> B and reverse names/settings/font delivery, offline retry and real printer output. No TST promotion is authorized.

## 2026-12-09 - Deployment Tracker

Added branch-local [Deployment Tracker](<../Deployment Tracker.md>) and linked it from AGENT_RULES.md. Owner requested this documentation in all three POS/API environment branches. Future migrations require a pinned source/target comparison, Tamil/Tanglish per-file impact approval, one promotion commit per repo and actual owner command-output confirmation before the next layer. No features or hosting/database/device changes are performed by this documentation setup. The tracker records the verified DEV hosting handoff and still-unverified device/Windows acceptance separately; read its current ledger before proceeding.


## 2026-12-09 - Windows build cache recovery (DEV)

- Owner reported Windows debug build MSB3073 at INSTALL.vcxproj. The native executable had compiled, but CMakeCache.txt retained `CMAKE_INSTALL_PREFIX:PATH=C:/Program Files/app_kallah_pos`; generated install rules consequently targeted Program Files instead of the per-configuration runner directory. An earlier interrupted configuration can retain this default before the existing installation guard executes.
- Reconfigured the existing DEV build with `cmake -S windows -B build/windows/x64 -U CMAKE_INSTALL_PREFIX`. Trace confirmed the existing windows/CMakeLists.txt guard reset it to `$<TARGET_FILE_DIR:KALLAH_POS>`. No source, dependencies, system permissions or other environment configuration was changed. Initial sandbox-only MSBuild FileTracker access denial was resolved by rerunning the build outside the sandbox; it is separate from the owner's cached install-path problem.
- Actual `flutter build windows --debug --no-pub` passed (33.5s); `flutter build windows --release --no-pub` passed (162.9s). Both bundles contain the executable, Flutter/PDFium/SQLCipher DLLs and data/assets; all 53 release install manifest entries exist inside the DEV Release directory. Release PE resources confirm KALLAH POS DEV / 1.3.9+15. Previous PDFium dependency-download blockage did not recur with the current dependency cache.
- Build source: Dev_v01@7aee4b9ed130746a18d8f179725b2e254e1fe20b (application implementation remains 89664f7; later commits are documentation). Release: `build/windows/x64/runner/Release/KALLAH_POS.exe`, SHA256 `fe87c2565d1763babeaad99934f811d1c518e6565d4a410de28e907ff36d5ee1`. Debug SHA256 `b808852664563f4860027933a91b6e59106cf5f271813c84889faef6b1348a3c`.
- Use the complete Release folder with its DLLs/data. These are actual local build/bundle checks, not GUI, printer or current bidirectional live-sync acceptance. Overall device G5/G6 remain pending. No installer was generated, app launched, SQLite data changed, or hosting operation performed.

Recovery if the same stale-prefix error recurs (PowerShell; no flutter clean or dependency upgrades needed):

```powershell
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath 'D:\My Project\Flutter\App_Kallah_POS\Dev'
if ((git branch --show-current) -ne 'Dev_v01') { throw 'Expected DEV checkout' }
$cmakePath = ((Get-Content 'build/windows/x64/CMakeCache.txt' | Where-Object { $_ -match '^CMAKE_COMMAND:INTERNAL=' }) -split '=', 2)[1]
if (-not $cmakePath -or -not (Test-Path -LiteralPath $cmakePath)) { throw 'CMake executable missing from existing build cache' }
& $cmakePath -S windows -B build/windows/x64 -U CMAKE_INSTALL_PREFIX
if ($LASTEXITCODE -ne 0) { throw 'CMake configure failed; stop here and inspect output' }
& 'C:\Users\mani1\develop\flutter\bin\flutter.bat' build windows --release --no-pub
if ($LASTEXITCODE -ne 0) { throw 'Windows build failed; inspect the first actual error' }
```


## 2026-12-09 - Compact customer and supplier overview cards (DEV)

- Owner screenshots showed the desktop Customer/Supplier overview KPI cards around 600px tall. Both pages used a fixed two-column GridView with childAspectRatio 1.48, so widening the window increased card height and pushed the remaining metrics below the viewport.
- Updated only the overview sections of lib/features/customers/customers_page.dart and lib/features/suppliers/suppliers_page.dart. Reused the existing Inventory overview LayoutBuilder + fixed-main-axis grid pattern. Available widths >=1400/1100/780/320 use 5/4/3/2 columns; narrower views use one. Normal card height is 148 logical pixels, independent of window width; accessibility text scaling increases height and reduces columns. Existing page scroll, permission checks, KPI data and card navigation callbacks are retained. Metric values now use headlineSmall for readability.
- Verification: targeted Flutter analysis on both pages reported No issues found; existing customers_module_test.dart and suppliers_module_test.dart passed 6/6 lifecycle/permission/redaction regression cases using disposable in-memory databases. Diff review confirms code outside overview/tile sections is unchanged. No new tests or project files were added.
- Actual Windows Release build passed in 89.4s with --no-pub. All 54 install-manifest entries exist inside the DEV Release bundle. Updated application code is in data/app.so (SHA256 5150a0e2a8f225bfe72c879176ed98608b6c5284f803ec44062b5c6f2c05b8aa); the native EXE may retain its earlier hash because this fix changes Dart UI only. Use the complete build/windows/x64/runner/Release folder.
- The running Windows Debug instance was left open and still contains its previous code; close/relaunch the updated Release app or hot-reload the IDE session to see the fix. Actual post-fix GUI viewport checks have not been performed in this tool session. Responsive behavior was reviewed from constraints/breakpoints; the six service tests are not visual layout tests. No API, SQL, activation, printer, hosting, TST/PRD/Publish or business-data changes are needed for this UI fix.


## 2026-12-09 - Windows menu starts expanded (DEV)

- Owner requested Windows-only expanded navigation by default, with manual collapse available. lib/app.dart now initializes _desktopSidebarExpanded to !kIsWeb && Platform.isWindows. Native Windows starts at 300 logical pixels; the existing close/hamburger toggle still switches between 300 and 76 pixels and retains the user's choice within the running session. No persisted preference was added; every fresh Windows app instance starts expanded. Mobile/web/other desktop startup defaults remain unchanged.
- The existing sidebar widget test initially exposed RenderFlex overflow during expansion: full menu content was laid out at the animation's transient narrow width. The same sidebar method now clips to the animated container and gives menu content its target width through OverflowBox, accounting for the one-pixel border. Existing menu actions, visual style, animation duration, routing and footer are retained.
- Updated the existing test/widget_test.dart sidebar case to assert Windows starts expanded, manually collapse it, then run the existing expansion/theme/close/narrow-window checks. Targeted test passed 1/1 after the animation fix; rendered viewports were 1152x768 and 600x768. No new project/test files were created.
- Targeted analyzer on lib/app.dart and test/widget_test.dart found zero errors, one existing invalid_use_of_visible_for_testing_member warning (DashboardPage.testing) and two existing infos (unnecessary_import, use_build_context_synchronously). These reported source locations were outside this change and remain unchanged; analyzer exit was 1 because the pre-existing warning is fatal by default. No unrelated lint cleanup was performed.
- Actual Windows Release build --no-pub passed in 109.0 seconds. All 54 release install-manifest entries exist within the DEV Release folder. data/app.so SHA256: 0110f21b6805ff13859ecb5c409704fbb9401481f1d43ce6a7bf4d87ee088ec8. This bundle contains both the previous overview fix and the Windows menu update. No native Windows GUI launch was performed by the agent; default/toggles were verified in the existing widget test.
- Restart the application or use Flutter hot restart to observe the new initial state; hot reload alone retains the existing State field. No API/SQL/hosting/activation/data, dependencies, TST/PRD/Publish or environment changes are required.


## 2026-12-09 - Readable business screens, compact overviews and pinned Windows submodules (DEV)

- Owner requested readable references on Windows and Android, compact Expense/Credit & Dues overviews plus matching problems elsewhere, and always-visible submodules only on Windows. Reused existing files and helpers; scope is POS Dev_v01.
- Added UiOverviewGrid to existing lib/ui_kit/ui_kit.dart and used it in Expenses, Credit & Dues, Employees, Branches, Assets, Customers and Suppliers. Cards use 148 logical pixels scaled for accessibility, 1-5 columns from available local width, and the existing page scroll/permission-filtered cards/callbacks. Audited other GridView definitions: Cash, Inventory, Sales and Dashboard already have bounded metric heights; product/image grids remain intentional.
- lib/ui_kit/sub_module_navigation.dart disables the idle-hide timer on native Windows and always renders its strip/divider there. Android retains its existing five-second idle hide, activity/scroll/swipe reveal and expanding content behavior. Windows tests cover compact and vertical navigation while idle and while scrolling.
- ModuleFoundation.displayReference/documentLabel reuse existing device-tagged short-code formatting, preserve business/bank references and suppress opaque UUID/hash/system identities in presentation. CashService and the existing credit/outstanding queries compute document labels from branch-bound sale/purchase/return records. These are SELECT aliases only: no columns, migrations, sync payload or financial-total changes.
- Normal Cash, Credit, Customer, Supplier, Expense, Branch, Employee, Asset, Purchase, Inventory and scheduled-report screens now use readable document/name labels instead of unresolved identity fallbacks; inventory details no longer dump raw maps/table/layer/audit identifiers. Existing user-entered notes and activation/diagnostic workflows are retained. Credit Capture Due displays the short invoice number but submits the selected original sale UID; manually entered references retain existing validation.
- Verification: 92 focused tests passed across sub_module_navigation_test.dart, cash_module_test.dart, credit_dues_module_test.dart, expenses_module_test.dart, assets_module_test.dart, branches_module_test.dart, employees_module_test.dart, customers_module_test.dart, suppliers_module_test.dart, purchase_module_test.dart and inventory_module_test.dart. Added checks cover opaque reference suppression, readable cash detail rendering, cross-branch document-label isolation, canonical credit capture, Windows pinned navigation and overview widths 1920/1024/390 with text scales 1.0/1.8. Test databases are disposable; existing device databases were not opened or changed.
- Known test limitation: five existing navigation/gallery cases also fail against isolated HEAD 8a37066d66c0e49be1376a1e36a6ce5b055c4c30 UI-kit sources copied into TEMP (without replacing working files): Template 04 narrow last-title scroll, horizontal reorder, vertical reorder, accordion reorder, and common Test gallery preview switching. The same five were excluded from the 92-test run using --name '^(?!Template 04 scrolls|horizontal reorder preserves|vertical reorder|accordion navigation|common Test page).*'. They remain unresolved baseline issues; do not report the full unfiltered navigation suite as passing.
- Analyzer on all 27 changed Dart files: zero errors, zero warnings, 24 existing style infos; --no-pub --no-fatal-infos exited 0. git diff --check passed with CRLF-aware whitespace settings.
- Windows Release build --no-pub passed (Flutter build 188.0s; total command 190.5s). All 54 install-manifest files exist inside build/windows/x64/runner/Release. data/app.so SHA256: 8e6d0f6e0b374bf6398e82d6e6b76203c7a67fc7c64743098e49d69d6ebb8ef9. Use the whole Release folder; restart the older running app to see the new code.
- Actual native Windows/Android device visual acceptance was not performed in this session. No R2 publication, app install, hosting/API/SQL operation, environment/activation change, dependency update, new project file/folder, or TST/PRD/Publish change is required or performed for this UI fix.
- Android Release build --no-pub passed (Gradle 738.5s; total command 746.6s). APK: build/app/outputs/flutter-apk/app-release.apk; package com.dnatechy.kallahpos.dev, version 1.3.9+15 verified with aapt. APK bytes: 202226096; SHA256: 705325b259f9dbcd19c67d4b253d87baca7331bcc89ea4131df9a480372cde04. Existing Java native-access/SDK XML tooling warnings did not fail the build; toolchain/configuration were not changed. No Android install or device visual acceptance was performed.


## 2026-12-09 - Preserved deployment testing checklist

Added [Testing Check list](<../Testing Check list.md>) in this DEV/Dev_v01 checkout, linked from Deployment Tracker and AGENT_RULES. Owner requested documentation in all three POS environment branches. Stable Test-ID revisions preserve old definitions/results; updated/new cases append at the end, unchanged regressions run first per layer, and every deployment gets fresh evidence/results. The starter catalogue indexes all 35 existing test suites plus live API/DB/session/System/Business/Infrastructure Sync, bidirectional/offline/pending/idempotency/isolation/media/device checks. Documentation setup is NOT_STARTED for runtime testing; no environment inherits another environment PASS. This change is four documentation files only; existing histories and application code are preserved. Tracker-ID: DOC-QA-20261209-POS-DEV.


## 2026-12-09 - Short checklist, exact-source gates and reusable 40-case design

Owner requested this documentation/data update in DEV/Dev_v01 and both other POS branches. Testing Check list.md now has quick rules at top and preserved/appended history below. Deployment Testing/ holds prior full checklist, first-level 40-case Markdown + machine-readable PLANNED definitions and runner design (reuse existing 35 suites; A/B/W preflight, bounded 2s polling, same-run resume, offline-last/manual OFF/ON fallback). Deployment Tracker now requires exact source DEV acceptance before TST and exact TST acceptance before PRD; PRD prepublication tests must bind identical tested artifacts before a future R2 gate can enable. Current BATs are not blocked by docs; runner/adapters/report generator and R2 enforcement remain NOT_IMPLEMENTED. Existing auto version-bump/rebuild publish behavior requires a future prepare/test/publish-tested-artifact flow. No app/API/script change, test run, device operation, migration, deployment or R2 publication performed. Prior definitions/results preserved; Tracker-ID: DOC-QA-V2-20261209-POS-DEV.


## 2026-12-09 - DEV acceptance runner and regression repair (in progress)

- Owner requested current DEV A/B emulators plus Windows acceptance before later DEV -> TST promotion. No promotion/publication/other environment/API/data reset is authorized or performed.
- Deployment Testing/run.py + run.ps1 reuse all 35 catalogue suites, robustly parse Flutter machine events, retain immutable sanitized attempts and fail closed for incomplete/failed/skipped/unknown evidence. Local PASS always leaves promotion BLOCKED. Six parser safeguards passed. vm_probe.dart uses existing vm_service/crypto dependencies for DEV-only identity, existing controller refresh, sales readback and app navigation; VM capability URLs/credentials remain private in TEMP. All 40 live cases are not yet automated.
- lib/app.dart uses Flutter target platform for UI layout tests (native runtime behavior preserved), and keeps sync active during Windows inactive/focus loss. Hidden/paused/detached still pause; Android inactive still pauses; dashboard financial privacy still locks on focus loss. Added all-platform lifecycle policy regression.
- lib/ui_kit/sub_module_navigation.dart uses exact horizontal item extents and reschedules selected-tab positioning when scroll metrics change; last long label stays visible after lazy layout. lib/ui_kit/scrolling/vertical_scroll.dart sizes icon-top cards for supplied copy/text scaling.
- Existing tests repaired without weakening production guards: async preferences mock, verified tenant/branch/device SQLite fixtures, real event-loop I/O in widget tests, visible scrolling targets, incremental touch drags, identical-image retained history, unsupported replica domain/table rejection and existing 10-tap secret trigger / reserved sync-line height contracts.
- Full unfiltered 35-suite run DEV-20261209-140828 passed 379 tests, zero fail/skip. Earlier attempts fail/incomplete and are retained. This pins the recorded worktree runtime/test diff; later source binding must match it. No live acceptance is inferred from these local tests.
- Actual initial runtime observations: emulator-5554, emulator-5556, Windows DEV share hashed tenant/branch scope with distinct devices. B app restart retained activation. Initial Android compatibility HTTP 500/timeout cleared after existing refreshAll; both now contract 2 compatible with zero pending/unresolved counts. Windows original app pauses on focus loss; new fix needs rebuilt runtime verification. A DEV cash test bill POS-B0002-b5c6cb, 2500 paise, posted once through UI; preserve it and verify peer/hosting graph, never repeat save blindly. Live sync, offline, hosting identity/schema and physical print acceptance remain in progress.

## 2026-12-10 — Sales Credit Inline Customer Fix, Bill Soft-Delete, Print Categories Counter Slips & Filterable Sales Overview (`Dev_v01`)

- **1. Inline New Customer + Credit Checkout Fix (`lib/features/sales/sales_new_bill_page.dart`):**
  - `_CustomerSearchDialog` now returns `(id, name, newlyCreated)` and defers `AppDataProvider.shared.notifyCatalogChanged()` until after Credit checkout completes. `_submitCheckout('CREDIT')` passes `newlyCreated: picked.$3` to `_selectCustomer`, preventing the `customerPrices` / `didUpdateWidget` race that silently aborted inline Credit checkout.
- **2. Soft-Delete Posted Bills (`lib/features/sales/sales_service.dart`, `sales_history_page.dart`, `sales_page.dart`):**
  - Added `SalesService.voidPostedBill(saleId)` (sets `pos_sales.status = 'VOID'` and `deleted_at_ms`, soft-deletes linked payments, stock movements, and credit obligations/allocations, preserves the row in SQLite, and syncs via `_captureSaleGraph` v2 outbox).
  - Added per-row Delete (`Icons.delete_outline`) button + confirmation dialog in `SalesHistoryPage` wired to `SalesPage._refresh`.
- **3 & 5. Extensible Common JSON Store + Per-Product Print Categories (`lib/core/common/feature_json_store.dart`, `inventory_product_detail_page.dart`, `bill_printer_config.dart`, `sales_new_bill_page.dart`, API `Dev_v01@5dd0bca`):**
  - Added `FeatureJsonStore` & `PrintCategoryStore` reusing `app_settings` (`BRANCH` scope) ↔ `ops_branch_settings` (`REPLICABLE_BRANCH_SETTING_KEYS`: `inventory.print_categories`, `inventory.product_print_rules`, `ext.feature_config` on DEV API `5dd0bca`) with zero new schema tables.
  - Added **Auto-Print Counter Slip on Bill** switch (default OFF) + **Print Category** dropdown + **+ Add** category dialog in `InventoryProductDetailPage`.
  - Added `BillPrinterConfig.printCategorySlips(...)` triggered on posted Cash/UPI/Credit bills (independently of full-bill auto-print) to group ONLY `autoPrint = true` items by Print Category and print + auto-cut one separate counter slip per category.
- **4. Reusable Multi-Dimension Filter & Filterable Sales Overview (`lib/ui_kit/analytics_filter.dart`, `lib/ui_kit/ui_kit.dart`, `sales_service.dart`, `sales_overview_page.dart`):**
  - Created reusable `AnalyticsFilterPage` (date presets: Today, Yesterday, Last 7 Days, Last 1 Month, Last 1 Year, All Time + searchable multi-select dimension groups) and `AnalyticsBarChartCard` in `lib/ui_kit/` for reuse across modules.
  - Added `SalesService.queryOverviewAnalytics(...)` and upgraded `SalesOverviewPage` with dynamic KPIs (Sales Amount, Bill Count, Avg Bill, Quantity Sold, Collected, Due), Sales Trend Bar Chart, Payment Split card, Item Breakdown bars, and Matching Bills list.
- **Verification:** `dart analyze` on all new/modified files (0 errors, 0 warnings), `flutter test test/sales_billing_test.dart test/sales_redesign_test.dart test/print_engine_test.dart test/inventory_module_test.dart` (**55/55 passed**), DEV API `test_device_system_sync` (**22/22 passed**, pushed as `5dd0bca`). Live DEV device/printer acceptance pending rebuild & install.

## 2026-12-10 — Fix Dialog Premature Controller Disposal (Red Screen on Cancel) & App-Wide Dropdown/Row Pixel Overflows (`Dev_v01`)

- **Problem (reported on connected Android phone `ZD2232WCSL`):**
  1. Tapping `Cancel` in the `Add Print Category` dialog flashed a red Flutter `ErrorWidget` (`A TextEditingController was used after being disposed`) because local `TextEditingController` instances were disposed immediately after `await showDialog(...)` returned while the ~150ms dialog route exit transition was still painting the closing `TextField`.
  2. `Print Category` `DropdownButtonFormField` (`Print Cat 1 (Tea / Hot)`) next to `+ Add` on `InventoryProductDetailPage` showed `RIGHT OVERFLOWED BY 4.4 PIXELS` on narrow mobile widths because `DropdownButtonFormField` defaults to `isExpanded: false`.
- **Changes (27 files in `lib/` + 1 test file):**
  - **Dialog Lifecycle Fixes (5 dialog sites moved into private controller-owning `StatefulWidget`s disposing controllers in `State.dispose()`):**
    - `lib/features/inventory/inventory_product_detail_page.dart` (`_AddPrintCategoryDialog`)
    - `lib/features/orders/orders_management_page.dart` (`_AssignWaiterDialog`)
    - `lib/features/orders/orders_tables_page.dart` (`_NewTableReservationDialog`)
    - `lib/features/reports/reports_page.dart` (`_SaveReportDefinitionDialog`)
    - `lib/features/sales/sales_quotation_builder_page.dart` (`_EditQuoteLineDialog`)
  - **App-Wide Dropdown & Responsive Overflow Fixes:**
    - Added `isExpanded: true` to all **66** bounded `DropdownButtonFormField` widgets across 22 files (`inventory_product_detail_page.dart` + `TextOverflow.ellipsis`, `inventory_categories_units_page.dart`, `barcode_engine.dart`, `print_test_view.dart`, `regional_name_service.dart`, `voice_search_test_view.dart`, `access_security_page.dart`, `backup_sync_page.dart`, `business_settings_page.dart`, `data_import_page.dart`, `license_devices_page.dart`, `assets_page.dart`, `branches_page.dart`, `cash_page.dart`, `credit_dues_page.dart`, `customers_page.dart`, `employees_page.dart`, `expenses_page.dart`, `reports_page.dart`, `returns_page.dart`, `sales_hold_recurring_page.dart`, `suppliers_page.dart`).
    - `lib/features/sales/sales_overview_page.dart`: Scaled KPI `GridView` `mainAxisExtent` with `MediaQuery.textScalerOf(context)` and wrapped right-side qty/amount text in Item Breakdown `Row` with `Flexible` + `TextOverflow.ellipsis`.
  - **Regression Test (`test/inventory_module_test.dart`):**
    - Added `product detail print category row handles narrow mobile width without overflow and Cancel closes dialog without disposed controller error` testing `340x800` narrow viewport rendering, `toggle-auto-print-slip`, and `New Print Category` dialog `Cancel` exit frames (`0ms`, `60ms`, `pumpAndSettle`).
- **Dependencies / API / Schema:** Pure POS Flutter UI fix; zero SQLite schema, sync protocol, or API/hosting changes required.
- **Verification & Device Installation:**
  - `dart analyze lib test/inventory_module_test.dart`: **0 errors** (1 pre-existing warning in `lib/app.dart`).
  - `flutter test test/inventory_module_test.dart test/sales_billing_test.dart test/orders_redesign_test.dart test/administration_module_test.dart test/cash_module_test.dart`: **67/67 passed** (`11/11` in `inventory_module_test.dart` + `56/56` across the 4 sibling suites).
  - Built `flutter build apk --debug --target-platform android-arm64` and installed in-place (`adb -s ZD2232WCSL install -r -t`) on connected `motorola_edge_70_pro_` (`com.dnatechy.kallahpos.dev` v1.3.9+15) without clearing encrypted SQLite data or active session, then relaunched the app. Manual on-device visual acceptance ready for user check; TST/PRD promotion pending user sign-off on DEV.

## 2026-12-12 — Clear Record Sync Status & Diff Diagnostics (`Dev_v01`)

- **Problem (reported on connected emulators `emulator-5554` / `emulator-5556`):**
  - `BB0004` (`New customer 3`, Due `₹225.00`) exists on both emulators, yet tapping its cloud sync button displayed the generic message `Device and hosting differ. Your data is saved and needs review.` with no distinction between `different` and `unverified` and no detail about which table/field differed.
- **Root Cause & Fix:**
  - `lib/core/common/sync/business_transaction/business_transaction_engine.dart`:
    - Extracted `_formatRecordSyncMessage(Map<String, Object?> reply)` so `unverified` (e.g. `missing_source_audit`, `canonical_check_failed`, `comparison_error`) is clearly distinguished from `different` instead of falling through to `"Device and hosting differ"`.
    - For `different`, formats bounded server-supplied `diff` (`missing`, `extra`, `diffs`, `counts`) directly in the `Record sync` dialog while preserving idempotent original-operation replay and peer safety.
    - For `missing`, clarifies that the local copy is saved and can be pushed again safely without duplicates.
  - Companion DEV API change (`api.kallah.in` `Dev_v01`): `_v2_sale_row_diff` normalizes `Decimal` / `isoformat(sep=" ")` / `.000000` timestamps consistently with `_v2_apply_graph` and returns bounded `diff` / `reason` metadata on `POST /api/v1/sync/v2/record-check`.
- **Verification:**
  - POS `flutter test test/sqlite_system_sync_test.dart`: **47/47 passed**.
  - API `FinancialSyncV2Tests`: **14/14 passed**.
  - Note: API DEV branch must be deployed to DEV hosting (`deploy.sh --dev`) for the server-side `diff`/`reason` fields and timestamp normalization to take effect on live `BB0004`/`BB0005` checks.

## 2026-12-12 — Send Error Button & Hosting Sync Issue Reporting (`Dev_v01`)

- **Live Finding:** On both `emulator-5554` and `emulator-5556`, tapping cloud sync on `BB0004`/`BB0005`/`BB0007` surfaced `Different fields: crd_obligations.modified_at_ms` (fixed in companion API `Dev_v01` `_v2_sale_row_diff` to match `_v2_apply_graph`).
- **POS Changes:**
  - `lib/core/common/sync/business_transaction/business_transaction_engine.dart`: Added `HttpBusinessReplica.reportIssue(...)` (`POST /api/v1/sync/v2/report-issue`), `lastRecordSyncIssue`, and `reportLastRecordSyncIssue()`.
  - `lib/core/common/controlling/controlling_engine.dart`: Added `reportRecordSyncIssue(...)`.
  - `lib/ui_kit/ui_kit.dart`: Upgraded `RecordSyncButton` dialog to `_RecordSyncResultDialog` showing a **`Send Error`** button whenever verification does not return `Verified with hosting`.
  - Wired `onSendError` with record labels in `sales_service.dart`, `sales_history_page.dart`, `sales_hold_recurring_page.dart`, `customers_service.dart`, and `customers_page.dart`.
- **Verification:** `dart analyze` (0 errors), `flutter test test/sqlite_system_sync_test.dart` (**47/47 passed**). Companion API `Dev_v01` deploy (`deploy.sh --dev`) required for live `modified_at_ms` match and `report-issue` endpoint (zero DB migration).

## 2026-12-12 — Surface exact syncRecord error reasons & record Send Error context (`Dev_v01`)

- **Live Finding (`BC0010` — held with Madhesh, released with New customer 3, Pending ₹1000.00):**
  - API simulation of hold(Customer A) → release(Customer B, unpaid & UPI PENDING) passed `200 APPLIED` in all 3 cases.
  - On `emulator-5556` (tablet), `BC0010` initially returned `Could not verify this record with hosting now` (and `Send Error` saved `sissue-1a066e845936482e8cb8176fcce25196` to hosting), then `Record verification could not finish.` because `ControllingEngine.syncRecord` swallowed exceptions and omitted `lastRecordSyncIssue`.
  - After rebuilding/installing this diagnostic fix on `emulator-5556`, tapping `Sync this record` on `BC0010` returned **`Verified with hosting`**.
  - On `emulator-5554` (phone), `BC0010` was not yet pulled — consistent with the concurrent `v2_changes` `lock_branch=False` snapshot race fixed in companion API `Dev_v01@707f5a6`.
- **Changes (`lib/core/common/controlling/controlling_engine.dart`):**
  - Surface explicit guard reasons (`business_writes_disabled`, `replica_missing`, `epoch_mismatch`, `filter_mismatch`, `installation_mismatch`), HTTP status details, and caught exception summaries directly in the `Record sync` dialog and store them in `_business.lastRecordSyncIssue` for `Send Error`.
- **Verification:** `dart analyze` (0 errors), `flutter test test/sqlite_system_sync_test.dart` (**47/47 passed**). Installed on `emulator-5556` (verified `BC0010 -> Verified with hosting`). Deploy API `Dev_v01@707f5a6` via `bash Scripts/hosting/deploy.sh --dev` (zero DB migration).


### 2026-12-12 - DEV sale feed retry

The DEV tablet showed BC0010 and BC0011 as POSTED with an empty outbox. The phone had neither bill and its sales feed stopped at an older held-draft line already deleted locally. Runtime inspection confirmed both the incoming and stored line were deleted and the parent was already posted. Business sync now treats that same-sale replay as a no-op and can continue the feed. An active posted line still cannot be deleted. The focused SQLite checkout regression passed both checks. This specific fix is in POS and needs an updated DEV APK. Recheck both existing bills after installation before promoting to TST.


### 2026-12-12 - Billing details for customers and suppliers

The DEV Customer and Supplier Add/Edit screens capture a person's name, optional business name and billing address. Quick New Customer in Sales uses the same fields. The existing canonical party name holds the business if supplied and contact_name holds the person. Older plain-text address profiles are still readable. The new forms preserve synced customer codes and email metadata.

Sales receipts, invoice printing, and saved or shared invoices show the linked customer details. Purchase print output shows supplier contact, business and address. Reprints read the linked profile at print time. Walk-in bills and profiles without optional details retain their existing layout. No SQLite or hosting schema changes.

45 targeted POS tests passed. DEV API companion eeae347 preserves supplier details in peer sync and passed 38 isolated tests. DEV hosting needs that API commit for supplier peer delivery. Physical printer testing remains pending.


## 2026-12-13 - v1 Final Update on DEV (`Dev_v01`): 8 Fixes & Features

1. **Customer-Specific Price Sync & Immediate Tile Display:**
   - Added `'sales_document'` to `pages['customers']` and hardened `_applyCustomerPrice` in `lib/core/common/sync/business_transaction/business_transaction_engine.dart` (ignore volatile `modified_at_ms` on same-version replay to prevent `customer_price_version_conflict` holds).
   - Passed `customPricePaise` to `_PosBillProductTile` in `lib/features/sales/sales_new_bill_page.dart` so selecting a customer immediately shows their custom rate (`★` highlight) on product tiles and cart.
2. **Customer Name + Business Name on All Bill Prints (Including Pre-Update Bills):**
   - Enhanced `PartyBillingDetails` (`lib/core/common/module_foundation/module_foundation.dart`) with `displayLabel` (`Name · Business`) and alternate JSON key parsing (`business_name`/`company_name`/`shop_name`).
   - Added `customer_address_json` subquery in `SalesService.load()` and relaxed `_billCustomer` lookup to tenant-scoped `party_id=? AND tenant_uid=?` so older pre-`3c6cc3e` bills also resolve live customer + business details on Bill History, Thermal, A4/A5 Invoice, PDF/WhatsApp, and Counter Slips.
3. **Repeat Sale in Bill History:**
   - Added `Repeat Sale` button on Bill History rows (`history-repeat-*`) and preview bottom sheet (`preview-repeat-*`), wired through `SalesPage` (`_repeatSaleId`) into `SalesNewBillPage._loadRepeatSale()` with `draftSaleId == null`, ensuring Cash/UPI/Credit creates a brand-new sale and never modifies the original bill.
4. **Thermal 58mm/80mm Centering & Reliable Auto-Cut:**
   - `lib/core/common/print/printer_escpos_adapter.dart`: Added `ESC a 1` center alignment in `headerCommands` (`[0x1b, 0x40, 0x1b, 0x61, 0x01]`), switched `trailerCommands(autoCut: true)` to `LF` + `ESC d 5` + `GS V 66 0` Function B feed-and-cut, and added 2 KB paced chunks + 500 ms drain before `socket.close()` in `sendNetwork`.
   - `android/app/src/main/kotlin/com/dnatechy/kallahpos/MainActivity.kt`: Paced Bluetooth RFCOMM to 1 KB chunks / 22 ms + 900-1500 ms post-flush drain; added USB drain pause; closed failed secure BT socket before insecure fallback.
   - `lib/core/common/print/bill_printer_config.dart`: Added 500 ms gap between back-to-back counter slips in `printCategorySlips`.
5. **In-App RGB Screen + Voice Feedback Recorder (15 fps, Max 60 s, R2 Upload):**
   - Added Android native H.264 + AAC MP4 recorder (`android/app/src/main/kotlin/com/dnatechy/kallahpos/FeedbackRecorder.kt`) wired via `MethodChannel('kallah/feedback_recorder')` in `MainActivity.kt` (strictly in-app `RepaintBoundary` capture, zero `MediaProjection`).
   - Added `lib/core/common/feedback/in_app_feedback_recorder.dart` (`FeedbackRecordingController` + `FeedbackRecordingOverlay` with animated rotating RGB outer frame, bottom-center `REC MM:SS / 01:00` + `Stop` button, presigned R2 upload via `/api/v1/feedback/upload-url` & `/complete`, and OS notification bar + in-app drawer confirmation).
   - Wired header helper button (`feedback-record-button`) and `MaterialApp.builder` overlay in `lib/app.dart`.
6. **Overall Bill Discount (New Billing + Posted Bill History Edit + Sync + Print):**
   - Added reusable `showOverallBillDiscountDialog` in `lib/ui_kit/ui_kit.dart` (two-way Discount <-> Final Total inputs + smart round-down chips like `₹512 -> ₹500`).
   - Added tappable Total/Discount pill (`bill-overall-discount-btn`) in `sales_new_bill_page.dart`, `Edit Discount` / `Add Discount` button in `sales_history_page.dart`, and `SalesService.updatePostedBillDiscount(...)` reconciling `pos_sales`, `fin_payments`, and `crd_obligations` atomically with v2 sync (`sales.billing.apply_bill_discount`).
7. **Remove Hardcoded Role Restrictions (Permission-First Access):**
   - Removed hardcoded `OWNER`/`MANAGER`/`isSupervisor` blocks in `module_foundation.dart`, `inventory_service.dart`, `data_import_service.dart`, `controlling_engine.dart`, `sales_service.dart`, and `sales_new_bill_page.dart`; Admin-configured `app_features` grants and active device checks remain enforced.
- **Verification:**
  - `dart analyze` across all 14 modified/new Dart files: **0 errors**.
  - Android `:app:compileDebugKotlin`: **BUILD SUCCESSFUL**.
  - Targeted tests (`v1_final_features_test`, `print_engine_test`, `sales_billing_test`, `sales_redesign_test`, `sqlite_system_sync_test`, `inventory_module_test`, `administration_module_test`, `cash_module_test`): all passed.
- **Pending:** Companion API `Dev_v01` hosting deploy (`deploy.sh --dev`), DEV APK build/install, physical thermal printer + Bluetooth/Wi-Fi auto-cut check, and live device-to-device acceptance.

- **Follow-up fix (2026-12-13 — Feedback MP4 Video Capture):** Fixed `kallah/feedback_recorder` MethodChannel argument key mismatch (`path`/`rgba` vs `outputPath`/`bytes`) in `lib/core/common/feedback/in_app_feedback_recorder.dart` & `MainActivity.kt` that caused video start to fail and fall back to `.m4a` audio-only; normalized video/audio presentation timestamps to `0 us` in `FeedbackRecorder.kt` so H.264 video + AAC audio mux in sync from `00:00`.

- **Follow-up fix (2026-12-13 — Self-healing `Installation sequence reused` 409 & surfacing 409 messages):**
  - Live check on `emulator-5554` (`BB0011`, ₹165.00 with -₹5.00 overall bill discount) revealed `HTTP 409 IDEMPOTENCY_CONFLICT: Installation sequence reused` because the emulator's cold boot rolled local SQLite `local_seq` behind hosting's `ops_replica_log`.
  - Updated `lib/core/common/sync/business_transaction/business_transaction_engine.dart` to detect `409 IDEMPOTENCY_CONFLICT` (`Installation sequence reused`), advance `syn_replica_commands.local_seq` past the collision (bounded step backoff), and retry the exact same `operation_uid` automatically without losing idempotency or disturbing normal sync.
  - Updated `lib/core/common/controlling/controlling_engine.dart` to surface `error.message` in `409` record-sync dialogs and `outbox` hold diagnostics.

- **2026-12-14 - Fix Post-Update Emulator Crash (`EM_AARCH64 instead of EM_X86_64`) in Android R2 Publish Scripts:**
  - **Root cause:** `.ai/Scripts/android-publish.bat` hardcoded `-Target Phone` (`--target-platform android-arm64`), and `Build_Android_R2.ps1` rejected `-PublishToR2` for `Combined` builds. When an x86_64 emulator updated via the R2 in-app update notification, Android installed the ARM64-only APK over the x86_64 app, causing `java.lang.UnsatisfiedLinkError: dlopen failed: ".../libflutter.so" is for EM_AARCH64 (183) instead of EM_X86_64 (62)`.
  - **Fix:** Updated `.ai/Scripts/android-publish.bat` (removed hardcoded `-Target Phone`) and `.ai/Scripts/Build_Android_R2.ps1` so `-PublishToR2` allows `Combined` (`android-arm64,android-x64`) and automatically defaults to `Combined` on `dev`/`tst` (and `Phone` on `prd`), generating the exact `R2_Upload` + `latest.json` contract.
  - **Documentation:** Recorded the mandatory `Combined` ABI rule for DEV/TST R2 releases in `.ai/Scripts/README.md` and `Deployment Tracker.md`.

- **2026-12-14 - OneDrive / Google Drive Style Resilient Sync Architecture (`Dev_v01`):**
  - **Root causes eliminated:**
    1. Head-of-line outbox blocking in `BusinessTransactionEngine.run(push: true)`: a single HTTP 409 command (`BA0004`) previously threw out of the push loop with `next_attempt_ms=NULL`, permanently freezing every subsequent bill/customer/product (`BA0005`, etc.). Now uses fast batch `pushBatch(partial_receipts: true)` + per-command quarantine (`next_attempt_ms` exponential backoff 15s→15m + persistent diagnostics in `app_settings`) so independent aggregates keep syncing cleanly while held records auto-retry or retry immediately on user tap.
    2. Shared-context pull blocking in `_applyGraph`: read-only `fin_cash_sessions` rows attached to pending `sales_document` commands no longer block pulling peer cash bills sharing the same open drawer.
    3. Silent failures / zero visibility: added `SyncHealthSnapshot` + `SyncQueueItem` (`lib/core/common/sync/sync_health_models.dart`), OneDrive-style live AppBar sync badge (amber pending count / red `!` attention badge), full **Sync Center** bottom sheet (`lib/core/common/sync/sync_center_sheet.dart`) accessible to all users with per-item Retry Now & Send Error Report actions, and automatic deduplicated `NotificationEngine` warning alerts (`sync.open_center`) that auto-clear on resolution.
    4. Reliability & edge-case fixes: wired 401 token-refresh `BackendTransport` into `InfrastructureEngine` (`app.dart` + `main.dart`); fixed 1-hour business-sync freeze after transient `checkCompatibility` failure; added `AND deleted_at_ms IS NULL` to all 3 `recover()` checks; fixed `syncRecord` multi-revision auto-heal (`revision > known`); fixed `FeatureJsonStore` & `BranchSettingsDomainAdapter` print-category sync; aligned `voidPostedBill` with immutable-fact `VOID` transition; added `PRAGMA busy_timeout = 5000`; prevented `PendingBillSyncJobService` from stalling active foreground UI polls (`MainActivity.kt`).
  - **Companion API (`Dev_v01`):** Fixed `int(row["opened_by_user_uid"])` crash on `system:user:<tid>:<uid>` in `service.py:3374` (direct cause of Moto `BA0004`/`BA0005` 409), added `partial_receipts: true`, schema caching, lock-free reads, `allow_negative_stock`, `void_bill`, LWW customer pricing, and diagnostic errors (103/103 API tests passed).
  - **Verification:** `dart analyze` 0 errors; POS tests **72/72 passed** (`sqlite_system_sync_test`, `v1_final_features_test`, `sales_billing_test`, `cash_module_test`, `resilient_sync_engine_test`); Android `:app:compileDebugKotlin` **BUILD SUCCESSFUL**.
  - **Follow-up (2026-12-14 — Sync Center Conflict Resolution):** Captured live Moto DEV Sync Center showing `CONFLICT` on `BADAM MILK` (`regional_name_product`) and `admin.business.receipt_template` (`branch_settings`) with no resolution button. Added clear server/fallback conflict explanations + one-tap **`Force Sync Mine`** (audited `force_overwrite: true` re-queue) and **`Use Hosting`** (soft-delete local conflict + refresh from Hosting) in `sync_health_models.dart`, `business_transaction_engine.dart`, `controlling_engine.dart`, and `sync_center_sheet.dart`. Verified `dart analyze` 0 errors, `resilient_sync_engine_test.dart` **4/4 passed**.
  - **Root-Cause Fix (2026-12-14 — Eliminate False `branch_settings` & `regional_name_*` Conflicts):**
    - **`lib/features/administration/data_import_service.dart`:** Fixed the 3-way `aggregate_uid` mismatch (`'setting:$bUid:$code'` vs canonical `'bset:$bUid:$code'`) in `_enqueueOfflineBranchSetting` and `saveReceiptTemplate` that caused every receipt template / branch setting edit to submit `base_revision=0` and falsely `CONFLICT`; fixed `'offline-settings'` fallback installation bug (`engine.replicaInstallationUid ?? engine.infrastructure.serverInstallation`); removed remaining hardcoded `requireManagerOrOwner: true` checks on business settings saves.
    - **`lib/core/common/sync/business_transaction/business_transaction_engine.dart`:** `BranchSettingsDomainAdapter.applyChange` now mirrors pulled revisions under canonical `bset:<branchUid>:<code>` in `syn_replica_identity` even if Hosting sent a legacy UUID/setting UID; `resolveConflictForceSyncMine` upgrades legacy `setting:` UIDs to `bset:`.
    - **`lib/core/common/regional_name_service.dart`:** Seed `syn_replica_identity` from already-`SYNCED` `mst_regional_names.record_version` before `nextCommandRevision` (never regressing to `base_revision=0`); in `applyChange`, only hold for `regional_name_local_edit_pending` when an active non-applied command exists in `syn_replica_commands` (unblocking `Use Hosting` recovery), and clean up stale alias rows owned by no active command.
    - **Verification:** `dart analyze` 0 errors on all 3 modified files; `resilient_sync_engine_test.dart` **5/5 passed** (with companion API `Dev_v01` 52/52 passed).
  - **Follow-up (2026-12-14 — Fix `sales_document=dependency_or_fact_conflict` on Moto Snapshot Recovery):**
    - **Root cause:** After resolving old conflicts with `Use Hosting` on Moto DEV, snapshot recovery (`general` / `page:dashboard`) replayed historical `sales_document` graphs containing embedded `fin_cash_sessions` rows (whose drawer had later been `CLOSED` locally on Moto, plus MySQL `DATETIME` `.000` sub-second truncation vs local SQLite ms timestamps) or customer price overrides from voided bills. `ModuleDomainAdapter._applyOperational` treated `fin_cash_sessions` inside `sales_document` as immutable and threw `StateError`, which `recover()` swallowed as `dependency_or_fact_conflict`.
    - **Fix (`lib/core/common/sync/business_transaction/business_transaction_engine.dart`):** Skip overwriting existing `fin_cash_sessions` rows when replayed as parent FK context inside a `sales_document` graph (`cash_register` owns drawer lifecycle); tolerate MySQL sub-second timestamp truncation (`~/ 1000`) and null/empty `notes`/`reference_code` equivalence on immutable posted rows; skip re-applying customer price overrides whose `source_sale_uid` is `VOID`; surface concise sanitized `StateError.message` in `recover()` holds + `developer.log`.
    - **Verification:** `dart analyze` 0 errors; `resilient_sync_engine_test.dart` **6/6 passed** (including new closed-drawer + sub-second truncation regression test).
  - **Follow-up (2026-12-14 — `inv_stock_movements.notes` Snapshot Parity):** Live `flutter run -d ZD2232WCSL` on Moto DEV surfaced `Posted/ledger inv_stock_movements facts require a compensating event (notes).` during `sales_document` snapshot replay; added `'notes'` to `allowedMutableKeys` for `inv_stock_movements` inside `sales_document` in `business_transaction_engine.dart` (preserving quantity/item/reason immutability) and expanded the regression test in `resilient_sync_engine_test.dart` (**6/6 passed**).
  - **Root-Cause Fix (2026-12-14 — Deferred `inv_stock_movements` Placeholder Linking, Live-Verified on Moto `ZD2232WCSL`):**
    - **Root cause:** When `InventoryDomainAdapter._applyStockMovement` (`business_transaction_engine.dart:3672`) received an `inv_stock_movement` before its owning `sales_document` / `purchase_document` / `return_document` had arrived locally, it inserted an unlinked `ADJUSTMENT` placeholder (`sale_line_id = NULL`, `notes = '[SALE]'`) to satisfy the SQLite CHECK constraint. Later, when the owning `sales_document` snapshot arrived with the real linked movement (`reason = 'SALE'`, `sale_line_id = <id>`, `notes = null`), `ModuleDomainAdapter._applyOperational` rejected it as an immutable ledger mutation (`notes`, then `reason`), stalling `general` and `page:sales` snapshots only on devices where `inventory` synced ahead of `sales`.
    - **Fix (`business_transaction_engine.dart`):** Replaced the temporary `notes` whitelist with clean deferred placeholder promotion: when `inv_stock_movements` already has an unlinked `ADJUSTMENT` row tagged `[SALE]`/`[PURCHASE]`/`[SALE_RETURN]`/`[PURCHASE_RETURN]` with identical `item_id` and `qty_delta_milli`, promote it to the real linked document movement when the owning document graph arrives.
    - **Verification:** `resilient_sync_engine_test.dart` **6/6 passed**; built & installed DEV debug APK directly onto connected Moto (`ZD2232WCSL`) and verified live Dashboard + Sales & Billing Sync completes with **zero errors**.
  - **Follow-up (2026-12-14 — Inline New Customer Custom Unit Price):** Removed the stale `|| _quickNewCustomer` gate in `lib/features/sales/sales_new_bill_page.dart` (`_editCustomerPrice`) so customers created inline via `_QuickNewCustomerDialog` on the Sales page (which already saves to `mst_parties` and queues `customer` sync) can immediately have per-item custom unit prices edited via long-press and persisted without visiting the Customer module first. Verified `sales_redesign_test.dart` passed and full DEV vs TST Dart file parity checked (only `release_channel.dart` and `secret_db_tables_tab.dart` differ).
  - **Critical Build Isolation Fix (2026-12-14 — Windows Shared `tempJniRoot` Cross-Channel Pollution):**
    - **Root cause:** `android/app/build.gradle.kts` redirected `merge*JniLibFolders` on Windows to a single shared `%TEMP%\app_kallah_pos_jni` folder across `Dev`, `Tst`, and `Prd`. Building `Tst` after `Dev` caused Gradle to package `Dev`'s compiled `libapp.so` (`releaseChannel = 'dev'`) inside `com.dnatechy.kallahpos.tst`, throwing `Bad state: Saved activation does not match this DEV build` and sending all updated TST devices to the Activation screen (`License Key (LD)`).
    - **Fix (`android/app/build.gradle.kts`):** Scoped `tempJniRoot` per release channel (`app_kallah_pos_jni_$releaseChannel` -> `_dev`, `_tst`, `_prd`) and removed the stale shared `%TEMP%\app_kallah_pos_jni` folder.
    - **Verification:** Rebuilt `Tst` Combined release APK (`v1.4.6+22`), installed over `emulator-5554` (`com.dnatechy.kallahpos.tst` v1.4.5+21), and verified live that `emulator-5554` booted straight back into its preserved TST session with zero data loss and no re-activation required.
  - **Thermal Print Alignment Fix (2026-12-15 — Fix Left Gap / Right-Edge Clipping):**
    - **Root cause:** Sending `ESC a 1` (`0x1b, 0x61, 0x01`) in `PrinterEscPosAdapter.headerCommands` caused 80mm-firmware thermal heads (576 dots, e.g. Shreyans KP-307) to center 58mm (384-dot) rasters inside the 576-dot head, adding ~12mm of blank left gap and clipping the right edge of the receipt.
    - **Fix (`lib/core/common/print/printer_escpos_adapter.dart`):** Changed `headerCommands` to `ESC @` + `ESC a 0` + `GS L 0 0` (`[0x1b, 0x40, 0x1b, 0x61, 0x00, 0x1d, 0x4c, 0x00, 0x00]`) so rasters always start cleanly at dot 0 with zero hardware left margin while symmetric PDF margins (`2mm` on 58mm, `2.5mm` on 80mm) center the receipt inside its exact roll width without clipping.
    - **Verification:** `print_engine_test.dart` and `v1_final_features_test.dart` passed on `Dev_v01`.
  - **Portable Cross-Device Same-Tenant/Same-Branch Encrypted Backup (`2026-12-15`):**
    - Added `AppDatabase.branchPortableBackupKeyHex()`, `exportBranchPortableCopy()`, and `importBranchPortableCopy()` in `lib/core/database/app_database.dart` using SQLCipher `ATTACH DATABASE ... KEY` + `sqlcipher_export` (preserving `PRAGMA user_version`, zero plaintext on disk).
    - Updated `lib/features/administration/data_import_service.dart` (`AdminBackupRecord.portableBranchKey`, `createEncryptedBackup`, `previewBackupRestore`, `restoreEncryptedBackup`) so backups exported from any device in the same `(tenant_uid, branch_uid)` can be verified and restored on another device or emulator in that same tenant+branch (re-encrypted under the target device's own Keystore key), while cryptographically blocking other tenants/branches and preserving legacy same-device backup restore compatibility.
    - **Verification:** `dart analyze` 0 errors; `resilient_sync_engine_test.dart` **7/7 passed** (including real SQLCipher cross-device restore + cross-branch HMAC denial test); `sqlite_system_sync_test.dart` `restoreEncryptedBackup` passed.
  - **Secret Page Interactive Print Layout Calibration (Branch-Synced, `2026-12-15`):**
    - Added `ThermalMarginConfig` & `ThermalMarginStore` in `lib/core/common/feature_json_store.dart` storing 58mm & 80mm left/right margin offsets (mm) inside existing `ext.feature_config` (`branch_settings` v2 sync, zero SQL/API/schema changes).
    - Wired `BillPrinterConfig.thermalPageFormat` into `buildBillPdf`, `printBill`, and `printCategorySlips` (`lib/core/common/print/bill_printer_config.dart`) and updated `isNarrow` detection in `lib/core/common/print/print_engine.dart` so custom-margin 58mm formats keep narrow 58mm typography.
    - Added `SecretPrintLayoutTab` (`lib/Secret Page/secret_print_layout_tab.dart`) as the 5th tab (**Print Layout**) in `SecretDbConsole` (`secret_db_dashboard_tab.dart`, `secret_db_service.dart`, `app.dart`) with interactive draggable left/right margin handles on a live 58mm/80mm receipt preview, 0.5mm precision sliders/nudges, **Print Test**, and **Save & Sync** (pushes immediately to all devices in the branch).
    - **Verification:** `dart analyze` 0 errors across all 6 modified/new files; `resilient_sync_engine_test.dart` **8/8 passed**.


## 2026-12-15 — Targeted Per-Device Remote SQLite Repair (`device.sqlite_repair`)
- **Changes**:
  - `lib/core/common/device_data_access/device_data_access_policy.dart`: Registered `device.sqlite_repair` spec (24h max TTL, `platform.device.sqlite.repair` permission, `SELECT`/`INSERT`/`UPDATE`/`DELETE` SQL allowlist validator).
  - `lib/core/database/app_database.dart`: Added `executeRemoteRepair()` executing up to 25 statements (+ optional `resetCheckpoints`) inside one atomic SQLite transaction with full rollback & error reporting on failure.
  - `lib/core/common/device_data_access/device_data_request_engine.dart`: Validated and executed signed `device.sqlite_repair` envelopes once-only (`_consume`), submitting per-statement results back to `/api/v1/devices/commands/<uid>/result` and invoking `onRepairCommitted`.
  - `lib/core/common/controlling/controlling_engine.dart`: Added 60s periodic command polling while active and wired `onRepairCommitted` to refresh UI + queue `outbox`/`recovery`/`page` sync.
  - `test/device_data_request_engine_test.dart`: Verified atomic execution, rollback on runtime SQL error, unsafe SQL rejection, checkpoint reset, and replay protection.
- **Verification**: `flutter test test/device_data_request_engine_test.dart test/release_channel_test.dart test/resilient_sync_engine_test.dart` -> 13/13 PASS.


## 2026-12-15 — Silent Remote Device DB & Backup Snapshot to R2 (`device.upload_db_snapshot`)
- **Changes**:
  - `lib/core/database/app_database.dart`: Added `exportDeviceEncryptedCopy()` using SQLCipher `ATTACH ... KEY` + `sqlcipher_export` with this device's own SQLCipher key (zero plaintext on disk).
  - `lib/core/common/device_data_access/device_data_access_policy.dart`: Registered `device.upload_db_snapshot` spec (24h max TTL).
  - `lib/core/common/device_data_access/device_data_request_engine.dart`: Added silent background export of both encrypted `.db` + portable `.kallahbackup` (`MediaBackupBundle.pack`), presigned R2 `PUT` upload via `/api/v1/devices/commands/<uid>/snapshot-upload-urls`, immediate temp cleanup, and `COMPLETED` receipt (zero user/owner notifications).
  - `test/device_data_request_engine_test.dart`: Verified end-to-end silent export + dual R2 upload + receipt.
- **Verification**: `flutter test test/device_data_request_engine_test.dart` -> 3/3 PASS.


## 2026-12-16 — Sync Snapshot Timeout Increase, Calendar Bill Date Picker (23:59:59), and Edit Posted Bill (`Dev_v01`)
- **Changes**:
  - `lib/core/common/sync/infrastructure/infrastructure_engine.dart`: Increased HTTP timeout for `/api/v1/sync/v2/snapshot` to 60s (16 MB maxBytes) and `/api/v1/sync/v2/pull` to 30s so new devices on large branches never cut off at 8s.
  - `lib/features/sales/sales_new_bill_page.dart` + `sales_service.dart`: Replaced the Mic icon in New Billing with a Calendar date picker (`bill-date-picker`) supporting past and future dates; non-today dates save at `23:59:59` local time (`billDateMs`).
  - `lib/features/sales/sales_service.dart` + `sales_page.dart` + `sales_history_page.dart` + `sales_new_bill_page.dart`: Added **Edit Bill** for posted bills (`editPostedBill()`) allowing add/remove items, quantity changes, custom customer pricing, overall discount, and date edits using compensating stock movements and payment/credit reconciliation compatible with v2 financial sync.
- **Verification**: `flutter test test/v1_final_features_test.dart test/resilient_sync_engine_test.dart` -> 11/11 PASS.

## DEV bill recovery 2026-12-19
- replica/reconciliation.dart checks up to two posted/void local sales per recovery window, scoped by installation and branch. Standard pull handles peer records. Replay only contiguous APPLIED commands from this installation, then verify. Hold divergent money or unresolved changes for review.
- Android SyncNotification schedules recovery on boot after unlock and package update. Windows sync_tray.h keeps one engine on close. Quit stops it. Reopen after Windows restart.

## 2026-12-22 V05 pilot

See native-pos/README.md for Android DEV builds, test scope and known gaps. The Flutter project remains available unchanged.

### V05 Android DEV 5.0.0-dev.2

Updated native-pos Sync, Store, Billing, Onboarding, MainActivity and app/build.gradle. Continue foreground catch-up after eight pages, guard stalled cursors, handle access denial during conflict pulls, recheck local sale stock within the transaction, save cart reference edits and guard in-flight sign-in navigation. No schema or API changes.

Hosted DEV 18c7ebd passed its read-only preflight and unauthenticated sync returned HTTP 401. Two local API tests and six isolated JVM sync cases using a temporary mock store and API passed. Offline R8 builds with pilot lint skipped, ARM64 and ARM64/x86_64, passed signature checks against DEV version 1. WAITING_DEVICE for installation, signed Admin login, draft persistence, stock rollback and real peer sync. ADB listed no attached device and the disposable emulator could not use hardware acceleration.
