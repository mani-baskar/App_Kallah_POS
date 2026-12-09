# Testing Check list

**TST / Tst_v01** - Quick guide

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

This checkout: **TST / Tst_v01**.

| Record / date | Basis | Actual status / evidence |
| --- | --- | --- |
| DOC-QA-20261209-POS-TST / 2026-12-09 | POS Tst_v01@f4d3240445a667d54740b34d827c9b0e65e71f45; owner requested this checklist in POS DEV/TST/PRD | Documentation setup only; catalogue NOT_STARTED; no runtime deployment or acceptance run. Documentation commit SELF:DOC-QA-20261209-POS-TST (resolve via Tracker-ID trailer). |

No deployment run is imported from DEV. Previous branch evidence remains in [.ai/PROJECT_CONTEXT.md](.ai/PROJECT_CONTEXT.md) and [Deployment Tracker](<Deployment Tracker.md>); validate exact source/build/evidence before registering an accepted baseline. Latest DEV-only features are not assumed present here.

### DOC-QA-V2-20261209-POS-TST

2026-12-09: Owner requested short docs, exact-source promotion/R2 gates, reusable 40-case plan, A/B/W preflight and manual offline fallback. Definitions/docs updated only; no actual test/deployment/publication. Base Tst_v01@68f5dbed7b9b07daac9ee20ca96a91cf4f0661bf; commit SELF:DOC-QA-V2-20261209-POS-TST.
