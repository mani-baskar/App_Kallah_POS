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
