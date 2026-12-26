# Testing Check list

**PRD / Prd_v01** - Quick guide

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

**Now:** documents/case plan ready. Runner + R2 BAT lock **NOT_IMPLEMENTED**; current BATs are not disabled by this document.

[Runner/device/offline details](<Deployment Testing/README.md>) - [Deployment Tracker](<Deployment Tracker.md>) - [Previous definitions](<Deployment Testing/Previous Checklist.md>)

## Results - append below

One short row per run/attempt. Detailed evidence records full POS/API SHAs, schema/build/artifact hashes, A/B/W and per-case outcomes. ACCEPTED requires verified evidence + G6; preserve previous attempts.

| Run / date / attempt | POS + API / builds | Old + new + offline; A+B+W | Result / evidence / owner |
| --- | --- | --- | --- |
| Template only | Verified identities | Counts + device outcomes | NOT_STARTED; evidence link |

## 7. Branch-local history / open items

This checkout: **PRD / Prd_v01**.

| Record / date | Basis | Actual status / evidence |
| --- | --- | --- |
| DOC-QA-20261209-POS-PRD / 2026-12-09 | POS Prd_v01@c31bf120390982f987783b9959d95ffd63970c13; owner requested this checklist in POS DEV/TST/PRD | Documentation setup only; catalogue NOT_STARTED; no runtime deployment or acceptance run. Documentation commit SELF:DOC-QA-20261209-POS-PRD (resolve via Tracker-ID trailer). |

No deployment run is imported from DEV. Previous branch evidence remains in [.ai/PROJECT_CONTEXT.md](.ai/PROJECT_CONTEXT.md) and [Deployment Tracker](<Deployment Tracker.md>); validate exact source/build/evidence before registering an accepted baseline. Latest DEV-only features are not assumed present here.

### DOC-QA-V2-20261209-POS-PRD

2026-12-09: Owner requested short docs, exact-source promotion/R2 gates, reusable 40-case plan, A/B/W preflight and manual offline fallback. Definitions/docs updated only; no actual test/deployment/publication. Base Prd_v01@094774f2fcca39817a86c10887e2eae762cde38d; commit SELF:DOC-QA-V2-20261209-POS-PRD.


### PROM-20261210-TST-PRD - owner override / source promotion

Source Tst_v01@20a48cc -> PRD base 5baf154; SELF:PROM-20261210-TST-PRD-POS; API dependency source Test_v01@6a4fa35. Owner explicitly approved PRD promotion and bypass of testing/release acceptance gates for this release on 2026-12-10. This is an override, not an ACCEPTED test run. G1 PASS: 56/56 existing sales-billing, sales-redesign, print-engine and inventory regressions; source parity, CRLF-aware diff and release-script syntax checks PASS. No full release APK/EXE build or PRD device acceptance performed. Full PRD device/canonical hosting/Windows/offline acceptance NOT_STARTED; no R2 upload. Existing definitions/history remain authoritative for later runs.

### PROM-20261212-TST-PRD-SALES-SYNC

Owner authorized this TST to PRD promotion and a one-release exception for the manual R2 acceptance check. Source Tst_v01@78f52c1079f2d70be58ad639a5b321a2c62f1dd8 and target base Prd_v01@55c8d0258c5a230f4430ce21597995e096e3a183. Companion API prd_v01@22afe8ebe1c9fc89ee1e8c9877d3f5df4dc9e4b0.

Promote cloud check and Send Error for sale/customer records plus held bill release and receiver replay recovery. Ten promoted runtime/test files match TST ignoring line endings. Production retains its channel, package, environment and version settings. The existing local pubspec version 1.4.3+19 is used for the Android candidate. It and the lockfile formatting changes stay outside this source commit.

57 isolated POS sales and SQLite sync tests passed. Companion API had 38 isolated passes. Manual PRD acceptance is waived for this release by the owner. No acceptance gate is implemented in either publisher, so no bypass switch or permanent script change is required. Publish the Android artifact after verifying the API and schema on hosting and continuity of the installed signing certificate. Live hosting, device acceptance and R2 publication evidence remain pending.


### PROM-20261212-TST-PRD-BILLING-PROFILE

Owner approved TST to PRD migration of the customer and supplier business/address feature. Source Tst_v01@95d8ba114f55314f5c7be8db1f89a374f4af41d6, target base Prd_v01@63a34d4c45801efecaf25938498c21ae68b894df. Companion API prd_v01@d3513e68fa8a936fadb4189267f4a7de3fc3bfe3. One promotion commit per repository.

15 runtime/test paths match the TST billing feature, ignoring line endings. Customer/supplier Add/Edit and sales quick-create capture the person, optional business and billing address using the existing party model. Sales auto-print, reprint, shared/saved invoice and purchase invoice include those details. Reprints use the linked profile at print time. PRD SQL changes are unnecessary for this feature. Existing local pubspec version and lockfile edits are outside the promotion commit.

45 targeted POS tests and 38 isolated API tests passed on PRD source. TST hosting deployment and smoke checks are recorded in the TST tracker. PRD hosting deployment, app build/upload and device acceptance await their own results. Existing android-publish.bat / windows-publish.bat route Prd_v01 to the kallah bucket. Publish after the owner has provided PRD API deployment confirmation.

### PROM-20261218-SYNC-PRD

Tst_v01@4204b0e to Prd_v01 base 80c4de4 target SELF:PROM-20261218-SYNC-PRD. Owner confirmed TST deployment and three-device tests. Sync-only promotion. Recover interrupted peer edits, retry after reconnect and keep minimized Windows sync running. 61 SQLite and billing tests plus one Windows lifecycle test passed. Android ARM64 and Windows debug builds passed with existing local version overrides excluded from commit. PRD API 2d3a292 deployed per owner output, 34 stage tests and API DB R2 smoke passed. Update method JSON postcheck incomplete. PRD device verification pending. No schema or release change.

PRINT-Prd-B37 | Sales + printer 75/75 PASS including slow Cash, UPI capture, failed print queue recovery. R2 hashes PASS. Owner confirmed DEV behaviour. No physical print test on this build.

STMT-PRD-B38 | 1.6.2+38 | 37 suites. Statement, customer, supplier and print 82/82 PASS. Remaining suites first pass 384 PASS, 6 failed. Five admin cases passed on retry with a short temporary path and 180s timeout. Media picker saved image history failed on first retry. Passed in isolation, 472/472 after retries. Targeted Dart analyzer clean. Incremental Flutter release AOT with unchanged PRD native components. ARM64 package, manifest, upgrade signer and alignment verified. Windows runner version and Inno installer verified. WAITING_DEVICE for A/B/W, live API, offline sync and WhatsApp testing. No public R2 upload. Android SHA-256 9119dc804de3902b69ad9b4db4dfa9b5e8b475d28a4329edc230aa22ba3a1ae8, Windows SHA-256 0a28b558e996972e416536f6b421feff983c8c5af0bbe51afdde44d203e492d6
