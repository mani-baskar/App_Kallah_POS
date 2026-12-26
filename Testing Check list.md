# Testing Check list

**TST / Tst_v02** - Quick guide

1. **Deploy panna pora exact code/API/build test pass aaganum.** Old commit PASS podhathu.
2. **A + B emulators, W Windows app** compulsory. Missing-na entha device/app open pannanum-nu solli WAITING_DEVICE record pannu.
3. Old regressions first; changed/new tests next. Each deployment-ku fresh results.
4. **Offline last.** Auto OFF mudiyalana online work mudichu user-kitta specific device OFF/ON panna sollu; same run resume pannu.
5. [40 baseline tests](<Deployment Testing/First Level 40.md>) + existing 35 suites reuse pannu. [Reusable case data](<Deployment Testing/cases.json>)/handlers update; each time scripts rewrite panna vendam.
6. Updated test revision last-il append; old steps/results preserve. FAIL/pending/missing evidence-na testing complete illa.

| Next action | First verify |
| --- | --- |
| DEV -> TST | Exact DEV candidate ACCEPTED Run-ID; TST Deployment Tracker checks it before promotion |
| TST -> PRD | Exact TST candidate ACCEPTED Run-ID + owner production approval |
| PRD -> R2 | PRD A/B/W + offline/API tests accepted; publish SAME tested artifacts |

**Now** See latest run below. Automated checks passed. Production acceptance is on hold.

[Runner/device/offline details](<Deployment Testing/README.md>) - [Deployment Tracker](<Deployment Tracker.md>) - [Previous definitions](<Deployment Testing/Previous Checklist.md>)

## Results - append below

One short row per run/attempt. Detailed evidence records full POS/API SHAs, schema/build/artifact hashes, A/B/W and per-case outcomes. ACCEPTED requires verified evidence + G6; preserve previous attempts.

| Run / date / attempt | POS + API / builds | Old + new + offline; A+B+W | Result / evidence / owner |
| --- | --- | --- | --- |
| Template only | Verified identities | Counts + device outcomes | NOT_STARTED; evidence link |

## 7. Branch-local history / open items

This checkout: **TST / Tst_v01**.

| Record / date | Basis | Actual status / evidence |
| --- | --- | --- |
| DOC-QA-20261209-POS-TST / 2026-12-09 | POS Tst_v01@f4d3240445a667d54740b34d827c9b0e65e71f45; owner requested this checklist in POS DEV/TST/PRD | Documentation setup only; catalogue NOT_STARTED; no runtime deployment or acceptance run. Documentation commit SELF:DOC-QA-20261209-POS-TST (resolve via Tracker-ID trailer). |

No deployment run is imported from DEV. Previous branch evidence remains in [.ai/PROJECT_CONTEXT.md](.ai/PROJECT_CONTEXT.md) and [Deployment Tracker](<Deployment Tracker.md>); validate exact source/build/evidence before registering an accepted baseline. Latest DEV-only features are not assumed present here.

### DOC-QA-V2-20261209-POS-TST

2026-12-09: Owner requested short docs, exact-source promotion/R2 gates, reusable 40-case plan, A/B/W preflight and manual offline fallback. Definitions/docs updated only; no actual test/deployment/publication. Base Tst_v01@68f5dbed7b9b07daac9ee20ca96a91cf4f0661bf; commit SELF:DOC-QA-V2-20261209-POS-TST.


### PROM-20261210-DEV-TST / 2026-12-10

POS source 508e05c9a5e8d8c1f96e958953673f6f51555ea6; TST base 0db757a7627892f804d3026208ce7ed382ef2d6b; commit SELF:PROM-20261210-DEV-TST-POS. API source 5dd0bca2d9fb7c1960ee16c6ce754f2232210789; same batch. Owner explicitly reports manual DEV testing and approves immediate promotion; no exact automated DEV ACCEPTED run is invented.

Target checks: **11/11** inventory/domain/dialog regression PASS; API **22/22** System Sync PASS; exact source parity PASS with TST config preserved. Analyzer: 0 errors, 1 existing warning, 145 infos. Full target A/B/W, offline, hosting/API/database and print acceptance remain **NOT_STARTED / WAITING_OUTPUT**; source push alone does not complete target testing.

Open: financial bill soft-delete rejected by current API; print JSON fallback can remain local without a queued command. Preserve existing runs/results; retest these flows after a separate correction. See Deployment Tracker for scope, source binding and owner sign-off.


| PROM-20261210-DEV-TST hosting checkpoint / 2026-12-10 | POS 1f2f298e7010718161b6bd8ca5bc101f0a459048; deployed API e2d7a87e32f766fcbf39daa1458a5f84c5dd7851 | Owner cPanel: staging 34/34 + API/DB/R2 smoke PASS; common verifier JSON parse FAIL during unsupported-method check (actual HTTP status unknown); wrapper isolation checks not reached | Full hosting verification WAITING_OUTPUT; schema/device acceptance BLOCKED. Evidence attachment 49b5bd0d-aafd-42e9-aa49-08960c2a57ed; API TST Deployment Tracker has details. No TST devices tested by this checkpoint. |


### LIVE-TST-20261210-SYNC-01 - targeted online recovery

- Observed failure: tablet had no connected Wi-Fi/IP/default network; phone BA0001 was absent. Reconnected via cold boot; 2 GB runtime allocation reduced severe PC memory pressure. Existing activation/data retained.
- Peer delivery PASS: phone BA0001 (50.00) recovered automatically; one new tablet Cash test bill BC0002 (25.00) reached phone automatically. Both histories show both bills; exact UID/line/payment hashes match once; 8 bills per device; pending/unresolved 0, no sync hold.
- Scope: two installed TST Android 1.3.9+15 apps, same branch, different devices, /tst API. No app/API runtime patch, build, DB migration or hosting command. Full case/canonical DB/Windows/offline acceptance NOT_RUN/NOT_VERIFIED; this is not an ACCEPTED 40-case run. Details and APK hashes: .ai/PROJECT_CONTEXT.md.

### PROM-20261212-DEV-TST-SALES-SYNC

Owner approved the current DEV to TST promotion on 2026-12-12. POS source Dev_v01@478b1aaf15f9721fcd317c913f7e3fa8c35360bc; previous promoted DEV source 508e05c; TST base 20a48cceddd0b665825a35a035aaa3db6053b771. The incomplete earlier POS promotion and the subsequent DEV changes are included in this single TST commit. Companion API Test_v01@2896b5b880ab5c130084aceb9f29f6e8bc1219a1 uses DEV API source 707f5a6b6f4af5d285bcbf088345834862798657.

Changes cover Sales Bill History, Held Bills and customer record verification, displayed difference details, the Send Error action, held bill line preservation and replay of an already removed draft line. TST retains its release channel and existing branch-specific history. Ten runtime/test paths match committed DEV, ignoring line endings. The local DEV app.dart diff is formatter-only and is outside the promotion.

Regression results: 57/57 TST POS sales and SQLite sync tests and 38/38 TST API operational sync tests passed. On DEV, BC0010 and BC0011 matched bill IDs and posted amounts across both emulators with empty outboxes. Live TST API, database and device checks are pending the hosting deployment. Verify TST held bill edit/release reaches a peer and record verification reports the same state.


### PROM-20261212-DEV-TST-BILLING-PROFILE

Owner requested customer and supplier business name/address promotion to TST first. POS source Dev_v01@3c6cc3e2291690dbd56b924bb9ae3af11800e44f, target base Tst_v01@78f52c1079f2d70be58ad639a5b321a2c62f1dd8. Companion API Test_v01@4b30f2311797c346ee59060bd7bf7a0eda207271 from DEV eeae347. One feature promotion commit per repository.

15 runtime/test paths match DEV ignoring line endings. Changes add optional business name/address to customer and supplier forms, include them on sales receipts/PDF/share and purchase invoices, and preserve synced profile metadata through the existing party model. Reprints read the saved linked profile at print time. No database migration or dependency change.

45 targeted POS tests passed on TST and 38 isolated API sync tests passed on TST. Existing TST devtools_options.yaml is an unrelated untracked file. Hosting deployment, customer/supplier peer sync, physical prints and owner acceptance remain WAITING_OUTPUT. Verify add and edit for both party types, view the same details on a second TST device, and print a sales/purchase invoice before PRD promotion.


### PROM-20261212-BILLING - hosting checkpoint

Owner cPanel output confirms Test_v01@4b30f2311797c346ee59060bd7bf7a0eda207271 deployed via the existing gateway mechanism. 34 staging tests, local API/DB/R2 smoke and direct/common TST health passed. An independent TST public health probe also passed. Final common verification still fails while parsing a non-JSON PRD unsupported-method response. That check remains open. No SQL was required. POS Tst_v01@a9c2993fc32a65155248eaf85f12b806eeb702eb debug APK compiled successfully, with com.dnatechy.kallahpos.tst and ARM64/x86_64 verified. APK SHA256 2891a0da700a9ac9aa970138ae129dea9db4559d30b0b97c2b5f4ee08cc41809. Customer/supplier peer sync, print and owner acceptance on this TST build await device results before PRD promotion.

### PROM-20261218-SYNC-TST

Dev_v01@81ef51b to Tst_v01 base cce061a target SELF:PROM-20261218-SYNC-TST. Owner confirmed DEV deployment and three-device tests. Sync-only promotion. Recover peer edits and duplicate voids with API Test_v01 c4f56ad. Add reconnect and minimized Windows retry. Adapt test to branch-scoped SQLite without DEV filter helpers. 61 SQLite and billing tests plus Windows lifecycle passed. Android and Windows debug builds passed with existing local version override. TST hosting and live acceptance pending. No schema or release change.

### TST-V02-20261219 | source checks only
POS 165 and API 111 local tests PASS. Owner approved source promotion with DEV live conflict confirmation outstanding. TST hosting, offline reboot, peer billing, concurrent edits and Windows tray acceptance pending. No release approval.

- UPDATE-TLS-20261219 Tst_v02 | sqlite_system_sync_test 55 PASS. Update API and storage GET retry transient TLS handshakes twice. Persistent handshake failures block installation. Android, Windows and notice tests use simulated responses. Live R2 upgrade pending. Source Dev_v02@4aa50f6da604355052073e32acb8587ed1f78a86.

- POS-LABEL-20261219 Tst_v02 | release_channel_test 3 PASS. Android Recents and startup use channel labels from the same build configuration as the launcher. Source Dev_v02@fd3c965383e05d06be8be298d300151d57a8f8fc.

### TST-20261219-FOUR | BLOCKED | no PRD
- Local POS 9a93802, Android 1.5.3+29, Windows debug predates label change. API local 2461307. Edge cPanel live Test_v01 ec5d32b. Candidate not live.
- Flutter 411/419 passed. Role expectations failed in assets, branches, credit, customers, employees, expenses, reports and suppliers. Verify actual grants and payroll privacy.
- API 32 selected suites 269/288 passed. 9 failures (feature policy 2, purchase 2, sales changes 4, supplier reads 1). 10 fixture errors (branch device 2, order 5, stock 3). Operational 51/51, system 22/22, alert 4/4 passed locally.
- Windows Manager, RMX3360 and both emulators showed 0 sales today and 3 unverified. Emulators 16 bills each, F0002 INR 40 graph aa50f543bed6 matched. 5554 offline reads retained 16 and same graph. Network hold cleared after reconnect, pending/review 0. No new writes.
- Resume after TST deployment verification. Run four-way module writes, interrupted uploads, duplicate retry, conflict and branch isolation, missed push after reboot, mixed versions and separate ledger checks. Offline read alone does not pass FL-37..39.


### TST-20261219-FOUR follow-up | HOLD
- POS Tst_v02 7587d58, API Tst_v02 b4a2052 deployed. API 302/302 local, hosted smoke OK. Debug APK 1.5.3+29 (local pubspec override) SHA256 7839082C5BA2BD9A8A3E365855FE3DDF78FB08F80F2A44BC9DB36ED1D58ED266.
- During testing BF0003 offline + BC0005 online, BC0006 offline, Windows BD0002. Final build BC0007 INR 5 offline -> automatic retry -> both emulators 21 bills, matched POSTED line/payment digest 4e7733e85536, one copy each. Windows today INR 90 / 5 bills. Final two emulator queues 0 pending, 0 unresolved, hold cleared.
- Earlier POS run 417/419. Print matrix split per font pair, passed rerun. Final media 11/11. Employee salary payout blocked by supervisor check, original cash test still expects allow. Owner decision required.
- Final Android sample no TLS alert, media DNS/connection/timeouts observed. Earlier startup ANRs under memory pressure. Physical Android installed, locked, refresh notification only. Manager menu checks and synthetic scope tests only. Owner menu change, mixed versions, live role/isolation, full four-device writes, hosting ledger proof and final full suite pending. No promotion.

### 2026-12-19 | Tst_v02 12e7e3c | Partial live QA
- TST final full suite 448/448 passed. Local TST build 1.5.3+29 uses pre-existing version override. Employee cash grants and revocation covered in fixtures. Manual in/out share one permission.
- TST tablet offline BC0008 INR 25 queued, Wi-Fi restored, no manual refresh. Windows, Android phone and both emulators showed INR 215 / 10 bills. Both emulator graphs 6e2d3476cb0e, one POSTED copy each, pending/unresolved 0 and holds cleared.
- Tablet required OS reboot after system ANRs. Final offline DNS failure recovered. Live employee grant/revoke and visibility change require primary Owner #1 and employee fixture. Separate branch, mixed versions and direct hosting ledger proof still open. No promotion.

### Thermal receipt feed | Tst_v02 | automated checks
- Printer Setup 0–12 extra lines, device storage, legacy defaults, ESC/POS cut and manual tear, thermal PDF and color layout checks. Print engine and final features suites 62/62 passed. Changed files analyzed cleanly.
- Physical feed/cut pending. Cash to UPI test passed with a sqflite null argument warning. No production promotion.

### 58mm thermal output | Tst_v02
- Analyzer clean, 60/60 printer tests passed, Android arm64 debug built. Reopen 58mm, restore stale dots, check both edges across raster bands and 80mm regression.
- Physical acceptance pending. Print two consecutive receipts on 58mm at 384 dots and verify logo, right totals, Tamil, footer and feed. Repeat on 80mm at 576 dots.

### 58mm pacing and anonymous Cash to UPI sale | Tst_v02
- 452 full-suite tests and 72 isolated API tests passed. Android debug built. No null argument warning. Physical timing, live permissions, mixed-version conflict and ledger checks remain open.

### 2026-12-20 Tst_v02 Android background refresh
- Desktop/Android live results below are TST only. DEV API f25df53 and TST API 637eda5 smoke passed. Each API 73 isolated tests. Android debug built and 58 targeted tests passed per environment. TST B49 Check status 3 replies. Request sync PC and emulator caught up. Android headless job completed with manual scheduler trigger. Snapshot phone + PC received, emulator upload failed. G0005 old phone to hosting to newer emulator passed. 30 posted bills INR 3125 reconciled payments and credit. HOLD for tablet session, snapshot TLS, conflict, employee, isolation, stock/cash ledger, physical print and automatic idle recovery.

### 2026-12-20 08:15 IST | Tst_v02 112c273 | PASS automatic Android pull
- Emulator 5554 posted BF0004 (BADAM MILK x1, INR 25 cash) at 08:10 while RMX3360 was awake with no POS process. Android job 93543 started headless at 08:15:05 and finished at 08:15:23 without retry or manual trigger.
- Before opening POS, disconnected phone data and Wi-Fi. Offline Sales showed one bill BF0004 and INR 25. Restored both within 22 seconds. This covers normal process death, not Android Force stop or instant delivery.

### 2026-12-20 | Tst_v02 | Billing and recovery | HOLD
- POS 452/452 and API ecb0cd3 122/122 isolated tests passed. Bill origin, filters, phone 25-75%, tablet/Windows 25-50%, checkout, expired lease retry and explicit rejection covered. Hosting rollout pending.
- Android and Windows debug built. Installed on three Android devices without clearing data. B49 Request sync at 09:17 IST returned Caught up with pending/review 0/0 on GT, Manager Emulator and Manager PC. Employee tablet startup ANR, then invalid session. HOLD for live conflict resolution, employee grant/revoke, second branch, stock/cash reconciliation, snapshots and physical print.

### 2026-12-20 | Snapshot retry | HOLD
- Both v02 POS 452/452, API 124/124 passed. Test simulates a lost socket on the second PUT and verifies identical backup bytes on retry. No key resets.
- Live TST B49 only, before API rollout. 31 posted bills INR 3150, per-bill mismatches 0. Cash 2385 (1065 linked to open drawer, 1320 outside), pending UPI 245, open credit 520. All 36 lines have tracking off. PC and GT backups show 31 bills, 0 open commands, template revision 6 under legacy/current aliases. Emulator 5554 retry verification open due to DNS failure. Tablet 5556 invalid session. Earlier live holds remain.

### 2026-12-20 | R2 TLS fallback | HOLD
- TST emulator 5554 had All synced but failed three R2 TLS attempts. 5556 session rejected. No activation change.
- Both v02 Flutter suites passed 453/453. Simulated three failed PUTs followed by one authenticated portable backup POST with identical bytes. Wrong receipt rejected. TST Android debug built.
- API Dev_v02 401efe7 and Tst_v02 b49eb42 needed for live relay (max 8 MiB). Pending deployment, device confirmation, Windows rebuild and earlier live holds.

### 2026-12-20 | Tablet and Windows billing | HOLD
- Both v02 billing suites 26/26 PASS. TST tablet and Windows verified the single-row toolbar and fitted default amount columns. Employee cash grant/revoke automated PASS. B49 tablet has an active Manager assignment, unchanged.
- Live backup verification still open. DEV storage checks passed, but the public binary relay returned HTTP 403 and the shared gateway caps requests at 2 MiB.

### 2026-12-20 | BILL-RELAY-02 | HOLD
- Both v02 Flutter suites 453/453 PASS. API regression 102/102 per branch. DEV 45dccc1 and TST a422093 deployed in order with scoped checks. No gateway, schema or role changes.
- TST B49 four test backups verified, pending/review 0/0 and 0 differences among replies. Two other active devices did not reply. Encrypted relay uses 512 KiB signed JSON parts up to 8 MiB. First comparison preceded the faster fallback.
- TST Windows and tablet verified the grouped billing toolbar. Windows collapsed and dragged to 28%, tablet 38%. TST debug used local 1.5.3+29. Release needs reproducible builds, live conflicting edits, tracked stock, paper checks and final acceptance.

### 2026-12-20 | B49-RELAY-03 | HOLD
- POS DEV 8ba55f8 and TST 02d5dbf passed 455 tests each. Admin web be8f86c fixed the missing conflict action. Only DEV and TST were deployed.
- TST B49 on Windows, GT and two emulators matched 10 bills / INR 453. Offline restart and reconnect delivered BF0006, BC0011 and BD0004. BF0005, BC0010 and BG0006 were saved concurrently. Admin selected INR 28 over 53 on BC0010, hosting applied revision 3 once. A separate bill synced during review.
- Hosting check across 40 posted bills matched INR 3578 (cash 2813, pending UPI 245, open credit 520). No tracked stock in this sample. All four status probes returned 0 pending and 0 review. One later backup reached R2 without the final receipt. The comparison covered three replies only.
- API DEV 0664ec20a70a7e3abb419290f477300ecb6bc291 and TST 11ce49ca307b9fe325e8c171949cf044c7eb7699 deployed. Hosting tests 45/45 and 48/48, DB, R2 and scoped public health passed. Signed commands wait at least 3s before claim. Tests use isolated SQLite, including a simulated legacy tenant-code trigger.

### 2026-12-20 | B49-ACK-04 | HOLD
- POS DEV 4d8ad1bf95205f3ac86185fa635b54ed55c9ded7 and TST c73cabb20ca002581327d4eeb092f58f3e10e719. Lost result response test sends identical receipt twice with one export. Flutter TST 455/455. DEV 454/455 under load (saved image strip), then 455/455 with concurrency 2.
- API code as in B49-RELAY-03. Isolated suites DEV 480/480, TST 483/483, external MySQL suites excluded. Updated SQLite test fixture rerun 49/49 each. Test-only commits DEV 95bc415 and TST ae8d390.
- TST 1.5.3+29 uses local version override. Android SHA256 8F709AE532982FD3E9FCE5E7A9A67BE79671162E7C8AF04B01F39C17082CDECF on both emulators and GT. Windows EXE A73459E2298F14FE8C64427313126A446613E728B6ADCFF94C2062548874F613, app.so 84C93C20D22BA0C670D78EBCC7DE8B6BB2FDAF701AE4FD85E8D109AD9C45F67C.
- All four retained activation and showed 10 bills / INR 453 today. B49 confirmed 40 distinct posted IDs / INR 3578. Windows cash sales INR 2813, four customer dues INR 520. Expenses, orders and inventory overviews opened. Stock ledger empty.
- Admin Analyse on TST completed for GT, Windows, tablet and phone emulator in 10/31/52/81 seconds. Each returned pending 0 and review 0. At 14:10:24 Admin reported 0 differences for these four (bill details and other entity revisions). Owner Primary Mobile and kalai manager Device did not respond, so branch coverage is partial.
- G6 open. Repeat the full live FL-01..40 matrix on the exact final pair. Earlier offline, collision, background and old-client tests are prior evidence. Stock-tracked purchase through sale and refund, non-sales workflows and cross-branch isolation lack final live evidence. Employee permissions tested automatically only as agreed. Owner handles physical print. No PRD or R2 publication.

### Run-ID SR588-TST-B32 / 2026-12-20 / Tst_v02 1.5.6+32 / G6 HOLD
- PASS Flutter 458/458, changed Dart analysis, Android + Windows BAT --check. Covers SR588 selection, amount edge, 0/5/12 feed and zeroed preference backup.
- Installed Windows Start shortcut and matched app.so. Installer SHA256 ab83feaf5960bd8266a32ffb51847175fc8cbdd67a2f24d78107efe1ecdcf735.
- 5554 + 5556 verified debug-signed APK SHA256 d3c405e4ce9b87c8196a902c92b4eae590be1417788da41e1af97054cbc15688. After manual sign-in, Quick Access loaded, B49 READY with zero pending, failed or conflicts. SR588 USB002 58 mm / 100% / 0 lines physical sample PASS confirmed by owner. Inactive session on upgrade remains open.
- Previous R2 release 1.5.4+30 only. Final live FL-01..40, stock purchase/sale/refund, offline and another branch remain unverified on this pair.

### Run-ID SESSION-TST-B34 / 2026-12-20 / Tst_v02 1.5.8+34 / G6 HOLD
- PASS Flutter 463/463, API device/session tests 14/14 locally and on hosting with test data. Windows installer ca7ffc7a2befc1c55a9ccd42e2aa3c6cbe466aa8a76a3f81ece1a78b55f9d3a3.
- Windows +32 to +33 to +34 retained login. B49 device 5 at 914s since refresh before reopen, same active session created 10:06:39 UTC renewed at 10:36:45, Quick Access and All synced. Emulators 5554 and 5556 +32 to +34 both restored Dashboard without sign-in, phone pending/review 0, tablet READY queue/failed/conflicts 0. Local debug-signed APK SHA256 b683f1a14c5e551da77a574839d5a8c505900a38dac7a8e52dc7022be16d28e4.
- Previous R2 release 1.5.4+30 only. Final live FL-01..40, stock purchase/sale/refund, offline and another branch remain unverified on this pair.

PRINT-Tst-B36 | Sales + printer 75/75 PASS including slow Cash, UPI capture, failed print queue recovery. R2 hashes PASS. Owner confirmed DEV behaviour. No physical print test on this build.


STATEMENT-TST-B37 | 1.6.1+37 | 17/17 customer, supplier and credit tests on the TST candidate. Offline incremental Flutter AOT with existing channel native components. Android arm64 and x86_64 signature, upgrade certificate, manifest and alignment verified. Windows runner identity and Inno packaging verified. No physical WhatsApp or install test. A/B/W and live sync pending. R2 not published. HOLD. android SHA-256 1d3a2bf0e55244c8e31f2081b31f2268681e099bbf85df6cbfa7b4921d2a23b4, windows SHA-256 87c7881bfdeba6413cfb518854bd56b7d9c113f5156beb7f1723e179c243ff9f

STMT-INVOICE-TST-B38 | 1.6.2+38 | 17/17 credit, customer and supplier tests passed. Targeted analysis clean. DEV sample A4 and 58 mm PDF previews reviewed. Offline incremental Flutter AOT with reused native components. Android arm64 and x86_64 signature, previous signer, manifest and alignment verified. Windows runner version and Inno packaging verified. Device installation, WhatsApp delivery and live R2 verification pending. HOLD. Android SHA-256 f0920618c3b3b3d8d441978bdac576cc0728cf4f852d8f27bb917e2d9464c09b, Windows SHA-256 f838cecacc0a46869b032bcc63dcf9a9887960048e049e7e9e57688d915dba1b
