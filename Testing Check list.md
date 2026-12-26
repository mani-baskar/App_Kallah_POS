# Testing Check list

**DEV / Dev_v02** - Quick guide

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
| `DEV-20261209-140828` / 2026-12-09 | POS `Dev_v01@750e7f8` + API `Dev_v01@1516da6` (A/B APK + Windows debug) | Local 379/379 PASS; API 108/108 PASS; Online + Offline A/B + Windows->A/B sync PASS; Print `BC0007` printed (`glyph_logo_footer_details: NOT_CONFIRMED`) | Evidence in `Deployment Testing/runs/DEV-20261209-140828/`; pending owner print detail confirmation + DEV->TST impact approval |

## 7. Branch-local history / open items

This checkout: **DEV / Dev_v01**.

| Record / date | Basis | Actual status / evidence |
| --- | --- | --- |
| DOC-QA-20261209-POS-DEV / 2026-12-09 | POS Dev_v01@dc1f13eab318d78127825ac01138ce595016be06; owner requested this checklist in POS DEV/TST/PRD | Documentation setup only; catalogue NOT_STARTED; no runtime deployment or acceptance run. Documentation commit SELF:DOC-QA-20261209-POS-DEV (resolve via Tracker-ID trailer). |
| HIST-DEV-UI-20261209 / 2026-12-09 | POS Dev_v01@dc1f13eab318d78127825ac01138ce595016be06; [.ai/PROJECT_CONTEXT.md](.ai/PROJECT_CONTEXT.md), readable-business-screens entry | Historical local evidence only: 92 filtered tests passed, Windows/Android Release builds passed; 5 baseline navigation/gallery tests failed and were excluded. Live API/bidirectional recovery and native visual acceptance were not verified by that run; no deployment acceptance inferred. |

Open: Template 04 narrow last-title scrolling; horizontal/vertical/accordion reordering; Test gallery preview switching. Prior evidence reproduced these five failures against baseline 8a37066d66c0e49be1376a1e36a6ce5b055c4c30. Preserve them as QA-UI-01 regressions; rerun on current deployment, do not silently exclude them to claim acceptance. Historical log files in TEMP are not durable acceptance evidence; original context/commit records remain the reference.

### DOC-QA-V2-20261209-POS-DEV

2026-12-09: Owner requested short docs, exact-source promotion/R2 gates, reusable 40-case plan, A/B/W preflight and manual offline fallback. Definitions/docs updated only; no actual test/deployment/publication. Base Dev_v01@9e4465c44c383f68cdf1376776b0646c091c712a; commit SELF:DOC-QA-V2-20261209-POS-DEV.

### DEV-20261209-140828 - candidate regression

35 unfiltered suites: **379 PASS, 0 fail/skip**. [Results](<Deployment Testing/runs/DEV-20261209-140828/summary.md>). Runtime fixes: Windows focus loss keeps sync running; long-label scroll and icon card sizing. Test fixtures now follow current SQLCipher scope/media-history/preferences contracts. Live devices/API/offline acceptance is still pending; this is not promotion approval. Earlier failed attempts are preserved.

## 2026-12-12 DEV single-record sync smoke test

- POS build `657d031` (DEV Android 1.3.9+15), installed in place on phone emulator 5554. DEV API `86d080a` deployed and public health returned 200.
- Customer Directory cloud returned Verified with hosting for an existing customer. Bill History detail returned Verified with hosting for BC0007 using the emulator mobile connection. BB0005 returned needs review and its data remains preserved. On an earlier Wi-Fi path, BA0004 and BC0007 showed Hosting sync is unavailable. Wi-Fi was restored after the successful check.
- 62 POS regression tests, the later result-dialog and targeted queue checks, and 13 isolated API financial tests passed. Replay and unrelated queue isolation are covered by automated tests. This smoke test did not establish live missing-bill recovery, mixed-version acceptance, or coverage for the other modules.


### DEV 2026-12-12 - Android update APK reuse

Automated: 3 focused Android/Windows update and notice tests PASS; static analysis no errors/warnings; targeted Android compileDebugKotlin PASS (Flutter asset build excluded; no full APK built). Covers cancel/restart reuse, checksum/partial failures, installed-build cleanup, future/unrelated file preservation. Physical installer Back -> retry -> install -> reopen/cleanup: WAITING_DEVICE_TEST. Android lock sync remains paused; background worker is not implemented. This is not promotion/R2 acceptance.


### DEV 2026-12-12 - Locked/background pending bills

PASS: focused SQLite offline/retry/overlap/cancel-replay/installation-isolation test; analysis no errors/warnings; DEV APK build. 5554 screen Asleep + process reclaimed + offline persisted job -> internet restored -> automatic headless job finished (empty queue). Final DEV APK installed in place on 5554/5556; periodic jobs registered, existing-engine jobs completed, and forced final cold-entry smoke completed. SHA-256 d539477edf13aa450389b79b071c67a2f8578b2ca012d82be0c1e8a99c364d01. WAITING_OWNER_TEST: save one offline DEV bill, lock device, restore internet, confirm canonical hosting receipt and peer history exactly once. Android may defer jobs; force-stop needs app reopen. No PRD/R2 acceptance.


### DEV-FILTER-20261216

DEV shared filters regression. Repeat category -> product restriction, customer -> category/product restriction, stale selection removal, hidden groups/date controls, History All Time reset, pinned Filter + status/compact controls at phone/desktop sizes, failed read -> Retry and older bill customer preservation. SQLite reads must exclude foreign branch, draft/deleted bills and removed lines. Baseline 17/17 and final 26/26 sales tests PASS. Static analysis 0 errors with existing 1 warning/8 infos. Android DEV debug 1.4.6+22 build/install PASS on emulator-5554. Live History UI: Hot Drinks -> BADAM MILK only; New Customer 2 -> Birthday Cakes/Hot Drinks only; Birthday Cakes -> BIRTHDAY CAKE 1/2 only; Apply showed that customer's matching bills; Reset restored All Time. APK SHA-256: CC86E6446A5607DD3EE974726353A02F7A49ABB1DEFC5A62BA8885A0B346008B. Source: feature commit carrying Test-ID DEV-FILTER-20261216. Targeted feature validation only; native Windows/full A/B/W/offline/API acceptance not claimed.

### DEV-SYNC-20261218

PARTIAL - POS commit containing this entry + API DEV 2992ecf. PASS locally 77 SQLite/sales/UI + 1 Windows lifecycle + 46 API tests. Replay an edited bill, retired and replacement lines, matching double void, divergent receipt, archived equivalent lines with different IDs, offline retry and missed pull. DEV debug builds PASS (local pubspec version override excluded). Android SHA-256 1E42E85A83EEBF4D003C245B0330A4BAA7C5D3F1A1EF045C4A7A8AD4BB44EC7D. Windows EXE SHA-256 40168C9D9B84CFAB0BAA3DAF671F35DA337573ECD0AC157F26149D9934FE56B4.
WAITING - Deploy and verify DEV API, then A/B/Windows offline and bidirectional replay. Confirm one financial cancellation, unchanged prices, matching histories, zero unaccounted pending rows and confirmed cursors. No release acceptance.

### DEV-RETRY-20261218
Resequence two offline edits on the same record. Verify lowest revision wakes first, successor waits and held records remain unchanged. Sales and inventory unit fixtures failed before fix and passed after. SQLite/billing 63 PASS. Wider suite 127 PASS, 9 FAIL (role expectations and device-local thermal margins). WAITING_DEVICE for DEV A/B/Windows delivery and replay. No promotion for this batch.

### DEV-SYNC-20261219
63 SQLite and billing tests PASS including page timeout isolation, 413 hold, lost receipt, direction and replay. DEV Android debug build and emulator install PASS. API 6e8e0aa suite 98 PASS. WAITING for DEV hosting, mail receipt, three-device bidirectional and offline verification. Check app-closed status probe, retry after reconnect, one held bill beside a good bill and confirmed peer cursors before promotion.

### DEV-WORKER-KPI-20261219
Dashboard tests 9 PASS. Windows and Android debug builds PASS. Phone emulator DEV 1.4.6+22 in-place install, notification Pull/Push/Refresh and Home refresh each finished with retry=false. After the idle process exited, manually triggering Android job 93543 launched a fresh headless worker and refresh finished without retry. WAITING for autonomous interval, physical device, real Windows Hello and three-device record comparison. DEV API 6e8e0aa deployed per owner output. Shared gateway postcheck JSON error stopped the mail test. No email acceptance yet.

### DEV-SYNC-STRUCTURE-20261219
POS sync tests 94 PASS including the corrected device-local calibration fixture. API 0756659 tests 112 PASS. DEV 1.4.6+22 installed over existing data on phone and tablet. Phone reported All synced and refresh completed. Tablet first displayed All synced, then showed five pending updates for POS-C0013-e97737. Stock evidence mismatch on one update, four successors waiting. Keep records for review. First phone process start timed out before successful relaunch. Tablet system UI paused on boot. Check constrained-device startup again. WAITING for hosting confirmation and a new three-device record comparison. Owner confirmed the earlier test email.

DEV follow-up. POS 95 and API 2265510 123 local tests passed. Checked startup status, retained stock, edit increments, replay, peer response and rejected incomplete history. Android debug APK rebuilt and installed on the tablet. WAITING for live deployment, tablet retry and peer comparison.

DEV 2265510 deployed per owner output. Tablet POS-C0013-e97737 after retry went from five pending to zero pending and zero review. Intermittent TLS protocol alerts seen. 96 POS tests passed including transient, repeated and certificate failures. Peer verification pending.

DEV tablet to hosting to phone. Tablet 5 pending to 0. Phone BC0013 paid INR 325 on 15/12 showed pos_sale_lines.deleted_at_ms differences before repair and Verified with hosting after the updated APK. Sales suite 10 PASS. Devices tested sequentially. Reverse direction and final tablet APK still pending.

### DEV-20261219-9340e3a — partial, promotion blocked

POS 9340e3a / API 2265510. API sync 76 PASS, POS session/recovery 15 PASS. Android debug 1.4.6+22. A phone c1599590feb0, B tablet 5965b7873161 then c1599590feb0 (APK SHA256 prefixes, same version label). Verified matching DEV scope, distinct devices. Tablet showed transient app and System UI unresponsive dialogs during startup under memory pressure.

- A → B BB0015. Simultaneous ₹25 cash saves BB0016 and BC0014 replicated both ways on mixed builds. First tablet ₹10 biscuit attempt stayed in cart, no posted bill. Cause unconfirmed.
- Offline A BB0017 survived app restart with 1 pending. B stayed at 55 bills. Reconnect without manual refresh showed ₹75 → ₹100 on B by 14.1s. Both queues 0 pending, 0 unresolved, no hold.
- All four bills had exactly one occurrence per device, matching line/payment hashes and confirmed cash. Hosting record checks verified all four. Separate stock/drawer ledger probe returned RPCError. No direct ledger certification.
- Windows debug build succeeded. INVALID_SESSION at startup after reported key/PC change. WAITING_DEVICE. Windows and full baseline acceptance, tablet-offline backlog and separate release-version coverage remain open. No promotion.

### DEV-20261219-9340e3a Windows follow-up

- Windows DEV active in matching scope. BB0015, BB0016, BC0014 and BB0017 each once with matching Android graph hashes and confirmed cash. Overview INR 100.
- Tablet offline at 56 bills. Windows posted BD0002 INR 25, queue cleared. Tablet restarted offline, reconnected and reached INR 125 (5 today). One BD0002 per database, same graph c3c65986f11e, verified with hosting from tablet. Wi-Fi restored. No unresolved commands.
- Windows blocked INR 10 biscuit checkout at 0 PK although its card showed Available. Prior tablet attempt consistent with this but unconfirmed. Windows offline-origin, phone readback of BD0002, separate ledger checks and full release acceptance still open.

### 2026-12-19 DEV sync regression | partial
- API b85a0de local 77 PASS including equivalent and conflicting edits. POS targeted 111 PASS including interrupted audit, queued exclusion and missing-host replay. APK SHA256 2ec31ccb...5b5e0d, Windows debug.
- Phone 5554 offline B0018 INR 25 pending 1, reboot + unlock, initial job bind timeout then automatic recovery without opening POS. Tablet 5556 and Windows received once. Three graphs dd1c70b32824.
- Tablet C0015 INR 25 reached phone and hidden Windows once. Three graphs 5fb8955a95c2, 57 to 59 bills. Transient tablet hold cleared automatically. All queues zero. Tray reopen same PID. Phone data restored.
- WAITING: confirm hosting b85a0de, live simultaneous offline same-bill edits. Full promotion gate remains open.

- UPDATE-TLS-20261219 Dev_v02 | sqlite_system_sync_test 55 PASS. Update API and storage GET retry transient TLS handshakes twice. Persistent handshake failures block installation. Android, Windows and notice tests use simulated responses. Live R2 upgrade pending.

- POS-LABEL-20261219 Dev_v02 | release_channel_test 3 PASS. Android Recents and startup use channel labels from the same build configuration as the launcher.


### DEV-20261219-V02 | HOLD
- POS Dev_v02 a680011 and API Dev_v02 addb538 pushed. API 299/299 local. POS initial 417/419, targeted print/media/SQLite 122 passed after font case split. Final media 11/11.
- Employee cash policy pending. No live DEV or four-device acceptance for this revision. TST results are separate.

### 2026-12-19 | Dev_v02 ed45878 | Partial live QA
- DEV cash/media 18 and sync 63 passed. Device evidence below is TST only. Employee cash grants and revocation covered in fixtures. Manual in/out share one permission.
- TST tablet offline BC0008 INR 25 queued, Wi-Fi restored, no manual refresh. Windows, Android phone and both emulators showed INR 215 / 10 bills. Both emulator graphs 6e2d3476cb0e, one POSTED copy each, pending/unresolved 0 and holds cleared.
- Tablet required OS reboot after system ANRs. Final offline DNS failure recovered. Live employee grant/revoke and visibility change require primary Owner #1 and employee fixture. Separate branch, mixed versions and direct hosting ledger proof still open. No promotion.

### Thermal receipt feed | Dev_v02 | automated checks
- Printer Setup 0–12 extra lines, device storage, legacy defaults, ESC/POS cut and manual tear, thermal PDF and color layout checks. Print engine and final features suites 62/62 passed. Changed files analyzed cleanly.
- Physical feed/cut pending. Cash to UPI test passed with a sqflite null argument warning. No production promotion.

### 58mm thermal output | Dev_v02
- Analyzer clean, 60/60 printer tests passed, Android arm64 debug built. Reopen 58mm, restore stale dots, check both edges across raster bands and 80mm regression.
- Physical acceptance pending. Print two consecutive receipts on 58mm at 384 dots and verify logo, right totals, Tamil, footer and feed. Repeat on 80mm at 576 dots.

### 58mm pacing and anonymous Cash to UPI sale | Dev_v02
- 65 printer and final-feature tests passed. Android debug built. No null argument warning. Physical timing, live permissions, mixed-version conflict and ledger checks remain open.

### 2026-12-20 Dev_v02 Android background refresh
- Desktop/Android live results below are TST only. DEV API f25df53 and TST API 637eda5 smoke passed. Each API 73 isolated tests. Android debug built and 58 targeted tests passed per environment.

### 2026-12-20 | Dev_v02 | Billing and recovery | HOLD
- POS 452/452 and API ee0f5f2 122/122 isolated tests passed. Bill origin, filters, phone 25-75%, tablet/Windows 25-50%, checkout, expired lease retry and explicit rejection covered. Hosting rollout pending.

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

### Run-ID SR588-DEV-B25 / 2026-12-20 / Dev_v02 1.4.9+25 / G6 HOLD
- PASS Flutter 458/458, changed Dart analysis, Android + Windows BAT --check. Covers SR588 selection, amount edge, 0/5/12 feed and zeroed preference backup.
- Installed Windows Start shortcut and matched app.so. Installer SHA256 dd6e090a839ad0720592a63fb6561c85fcfc002b21894ddee9d34b2d912c9236.
- 5554 + 5556 installed local debug-signed Combined APK and verified SHA256 51c26a1ca434a46d484d00290701183a2fa148b933db3ef6ef7765d6f441c3d6. Windows restart returned inactive session. Auth recovery needs live verification.
- Previous R2 release 1.4.7+23 only. Final live FL-01..40, stock purchase/sale/refund, offline and another branch remain unverified on this pair.

### Run-ID SESSION-DEV-B27 / 2026-12-20 / Dev_v02 1.5.1+27 / G6 HOLD
- Flutter 463/463 on +26 with session fix. Final installer and text changes source only, TST-only testing requested.
- No DEV activation retest after owner rotation. Previously revoked sign-in remains invalid.
- Previous R2 release 1.4.7+23 only. Final live FL-01..40, stock purchase/sale/refund, offline and another branch remain unverified on this pair.


STATEMENT-DEV-B30 | 1.5.4+30 | 82/82 customer, supplier, credit and print tests on the feature source before version bump. Analyzer clean. Offline incremental Flutter AOT with existing channel native components. Android arm64 and x86_64 signature, upgrade certificate, manifest and alignment verified. Windows runner identity and Inno packaging verified. No physical WhatsApp or install test. A/B/W and live sync pending. R2 not published. HOLD. android SHA-256 980bfea9286deecec9fbb515c73fcafcbbea1a3ea511c828277ec11a92433957, windows SHA-256 58dbe7d17b977bbfbd877b91f66afad554cf0f5d669214a301b65315d6e0d3c2

STMT-INVOICE-DEV-B31 | 1.5.5+31 | 17/17 credit, customer and supplier tests passed. Targeted analysis clean. DEV sample A4 and 58 mm PDF previews reviewed. Offline incremental Flutter AOT with reused native components. Android arm64 and x86_64 signature, previous signer, manifest and alignment verified. Windows runner version and Inno packaging verified. Device installation, WhatsApp delivery and live R2 verification pending. HOLD. Android SHA-256 9075e8ca8c265d951f7ee157dc55514171115163732d8a9c6a76f120252f53d7, Windows SHA-256 38a938c2df451adab2ce568ab02894411be0acafa86d1a66ce91b0047c125de9
