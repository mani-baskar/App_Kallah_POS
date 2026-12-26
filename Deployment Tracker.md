# Deployment Tracker

Read [Testing Check list](<Testing Check list.md>) for preserved regression cases, new/updated test revisions and per-deployment POS/API/sync evidence. G1/G4/G5/G6 must link the applicable Run-ID; historical PASS does not verify a new build.

AI entry rule: **`migrate`, `promote`, `deploy` sonnaal mudhalil PREVIEW_ONLY.** Current source/target compare panni Tamil/Tanglish impact report koduthu owner approval vaanganum. Approval varum varai target files, commits, pushes, hosting, SQL, app release/install execute panna koodathu. Read-only inspection allowed. Existing explicit approval-ai adhe scope-kku marubadi ketka vendam.

## Promotion / release test gate

- **TST entry:** before target edits, read source DEV Testing Check list; verify ACCEPTED Run-ID matches the exact proposed POS code, deployed API/schema and tested artifacts. No older PASS substitution.
- **PRD entry:** same check against exact TST candidate + scoped owner production approval. Target environment gets its own tests after promotion.
- **R2:** PRD A/B/W + offline + required API/regressions accepted first; then publish only the identical tested artifacts. Source/build/API change makes evidence stale. Strict docs-only evidence exception: [runner design](<Deployment Testing/README.md>).
- Runner/R2 BAT enforcement is NOT_IMPLEMENTED in this documentation update; current BATs still invoke publishing. Future scripts must check a fail-closed acceptance gate before version bump/build/upload/notifications, including direct PowerShell publish paths. No publication is authorized by a checklist entry alone.
- Use [short checklist](<Testing Check list.md>) + [40 cases](<Deployment Testing/First Level 40.md>); missing device/offline/output means WAITING, not PASS. Historical G0..G6 rules below still apply.

## 1. Branch / environment map

| Repository | DEV | TST | PRD |
| --- | --- | --- | --- |
| mani-baskar/App_Kallah_POS | Dev_v01 | Tst_v01 | Prd_v01 |
| dnatechy/App_api.kallah.in | Dev_v01 | Test_v01 | prd_v01 |
| API URL | https://api.kallah.in/dev | https://api.kallah.in/tst | https://api.kallah.in/prd |
| Existing hosted database | dnatechy_kallah | dnatechy_kallah_tst | dnatechy_kallah_prd |
| R2 bucket | kallah-dev | kallah-tst | kallah |

Actual checkout/config mapping-ai read-only verify pannunga; secrets print panna vendam. Common gateway **Hosting_v01**, single shared `.env`, preserved **Publish** unchanged. Hosting root-ai child branch-kku switch panna koodathu. DEV -> TST -> PRD mattum; PRD promotion/deployment-kku separate explicit approval mandatory. Admin dependency irundhaal mattum owner-approved repo/branch-ai batch-la serkkavum.

## 2. Approval-kku mun impact report

1. Current branch instructions/context, indha tracker, Git status, existing deployment scripts padikkavum. Unrelated local changes preserve pannavum. Approved branch refs mattum fetch seithu source **full SHA**, target **full base SHA**, last accepted promotion source SHA pin pannavum. Baseline illai endraal adhai report pannavum; guess panna vendam.
2. Source/target tree diff + last accepted source-to-current source range + target-only changes compare pannavum. Latest commit mattum cherry-pick / entire DEV folder copy panna vendam. Renames, deletions, binary/assets, dependencies, migrations, permissions, tests, target environment differences include pannavum; EOL-only churn-ai semantic change-nu solla vendam.
3. Owner-kku keezhe ulla report Tamil/Tanglish-la kodukkavum. **Ella changed file paths-um** list aaganum; additions/deletions/new folders/dependencies/SQL explicit-a approve aaganum. Full reviewed manifest-ai commit body-lum retain pannavum.

| Required report | Enna sollanum |
| --- | --- |
| Batch ID / pinned route | Repo; source branch@full SHA -> target branch@full base SHA; previous accepted baseline |
| File impact table | ADD / UPDATE / REMOVE / RENAME; exact path; yen; before -> after behavior; app/API/DB effect and dependencies |
| Target protection | Target-only fixes eppadi preserve aagum; environment config/release channel/version differences; excluded changes and reason |
| Plan | Required tests/builds; schema/hosting/app deployment order; compatibility, data/downtime risk; backup/rollback plan |
| Approval | WAITING; concrete scope-ku owner approval reference/message; unresolved blockers |

Source/target head approval-kku piragu maarinaal diff refresh panni changed scope-kku approval vaangavum. Old approval-ai use panni silently extra changes serkka koodathu. Previous environment acceptance pending endraal next environment ready-nu solla koodathu.

## 3. Approved changes: one promotion commit

- Approved source state-oda required changes/dependencies ellam target-la integrate pannavum; target-only fixes, release channel, existing tracker history preserve pannavum. DEV `.env`, DB/R2 identifiers, credentials/key material target-kku copy panna koodathu. Unrelated cleanup/schema/collation/SP changes vendam.
- Tests pass aanadhum **implementation + tests + target tracker entry = ore squash promotion commit per repo per Batch ID**. POS/API separate repos; ore Git commit rendu repos-kku possible illai. Same Batch ID, repo-specific Tracker-ID, ovvoru repo-kum ore commit use pannavum. Commit body-la why, complete file manifest, source SHA, target base SHA, approval reference, actual validations include pannavum.
- Tracker `Target commit`-la **SELF:<Tracker-ID>** use pannavum; adhe ID-ai unique `Tracker-ID: <ID>` commit trailer-la podavum. Own SHA-ai adhe commit-kulla ezhudha mudiyadhu; fake SHA / adhukkaga second promotion commit vendam. Actual target SHA resolve: `git log -1 --format=%H --fixed-strings --grep="Tracker-ID: <ID>"`.
- Owner-approved target branch-kku mattum push; no force-push or published history rewrite. Cross-repo partial commit/push-ai PARTIAL-nu report pannavum; batch ready/deploy panna vendam. Source pushes, hosting deployment, DB migration, app install separate statuses.
- Deployment output approval-kku piragu varum; adharkana evidence update thevai endraal explicit **docs-only verification checkpoint**-a record pannavum; adhu second code-promotion commit alla. Pending gates-ai pass-nu fill panna vendam. Failures-ku required corrective commits-ai transparent-a link pannavum; single-commit wish-kaga published commit rewrite / failed checks hide panna vendam.

## 4. Mandatory layer gates: output confirm aanal mattum next

**Oru layer PASS + owner actual output-ai AI verify seitha confirmation illamal adutha layer-ku poga koodathu.** Error vandhaal adhe layer STOP -> fix -> rerun -> output verify. Previous environment ACCEPTED aagamal next environment promotion vendam.

| Gate | Evidence / next step condition |
| --- | --- |
| G0 Source + approval | Source/target pinned; Tamil/Tanglish file impact approved; previous environment accepted; rollback/backup readiness |
| G1 Target source | Required tests/build checks pass; one promotion commit per repo pushed; all approved dependencies accounted for |
| G2 Hosting deployment | Existing gateway deployment mechanism; exact target branch + deployed full SHA + environment confirmed from actual output |
| G3 Database | Target DB identity, pre-migration definition/backup readiness, required migration/table creation, post-migration schema/constraints/indexes/UID mapping/versioning/soft-delete checks pass; existing data retained |
| G4 API + DB + R2 | Actual target API health/import/version/environment, authenticated relevant endpoints and negative isolation checks, DB connectivity/schema readiness, R2 bucket access pass; no secret output |
| G5 App / devices | Correct target package/version; in-place update; activation/session retained; System/Business/Infrastructure Sync checked; A -> hosting -> B AND B -> hosting -> A, offline queue/reconnect/restart, pending recovery/no duplicates, changed feature/print acceptance verified |
| G6 Owner acceptance | Evidence references and remaining issues recorded; owner accepts this environment. App/Windows build failures or missing device evidence remain explicit blockers |

G2/G3 order-ai actual backward compatibility/deployment scripts-ku etrapadi approved report-la fix pannavum. Schema first thevai endraal G3 -> G2; **rendu gates-um verified aagamal G4/app update vendam**. Existing script deployment+SQL inseparable endraal ore bounded layer-a declare panni rendu evidence-um verify pannavum; later gates separate-a irukkanum.

### Owner run panna vendiya commands

- AI **ovvoru hosting/DB/API layer-kum** exact copy-paste-ready cPanel Bash block kodukkanum. Existing scripts/actual schema/path/venv/endpoint inspect pannitu target branch/SHA/API URL/DB/bucket assert pannavum; placeholders/guessed commands kodukka vendam. Next unverified layer commands-ai automatic-a chain panna vendam.
- Block fail-fast (`bash` + `set -euo pipefail` and explicit assertions); relevant HTTP status AND response/environment validate panni stage-specific PASS/STOP print pannavum. Failure-ai `|| true` pottu success-a maraikka vendam. Credentials shared `.env`/existing secure mechanism moolam mattum; keys/tokens/connection strings-ai print/paste panna vendam.
- DB migration SQL reusable-a Git-la approved path-il retain pannavum. Live target definition vs sync contract compare pannavum; FK canonical UID mapping, tenant/branch isolation, soft deletion, record version and identity resolution verify pannavum. Existing table-na definition validate pannavum; `CREATE IF NOT EXISTS` success mattum schema proof alla. Partial DDL rerun/recovery plan thevai; destructive drop/recreate vendam.
- **Owner block run panni actual output anuppanum; AI output padithu API/DB errors illai-nu evidence-based confirmation kodukkanum.** Source push / local mock tests / commands koduthadhu / "run panniten" mattum hosting success illa. Output missing-na WAITING_OUTPUT; error-na FAIL; next layer blocked. Owner already supplied valid output-ai repeat panna solla vendam.
- Current architecture/isolation retain pannavum. Shared `.env`, gateway, TST/PRD/Publish, existing data, device/license keys-ai unrelated-a touch panna vendam. Rollback target commit/app only as approved; DB data delete panna vendam, schema compatibility verify pannavum.

## 5. Tracking rules

Target tracker history-ai **append** pannavum; DEV tracker-ai target mela overwrite panna vendam. Oru batch-kku source repo/branch/full SHA, target branch/base SHA, target commit reference, file impact/approval reference, tests, migration path and every gate status/evidence irukkanum. Secrets/personal business data store panna vendam. Status values: NOT_STARTED / WAITING_APPROVAL / WAITING_OUTPUT / PASS / FAIL / BLOCKED / NOT_APPLICABLE (reason). `ACCEPTED` requires G6; Git push mattum completion alla.

New promotion row template: `Batch-ID | source repo/branch@full SHA | target branch@base SHA | SELF:<Tracker-ID> | scope + owner approval reference | G0..G6 statuses + sanitized evidence reference`. Detailed manifest/why/tests commit body-la; owner output transcript reference + verified observations tracker-la. Post-deploy checkpoint actual target SHA-ai resolve panni record pannavum. Ledger source SHA approval-time snapshot; later source development adhai maatra koodathu.

## 6. This checkout / ledger

Repository: **mani-baskar/App_Kallah_POS**; this checkout: **PRD / Prd_v01**. Ledger below belongs only to this branch.

| ID / date | Source | Target base | Target commit | Scope / approval | Verification |
| --- | --- | --- | --- | --- | --- |
| DOC-20261209-POS-PRD / 2026-12-09 | N/A (documentation setup) | Prd_v01@d6acdc361dec2079edf90e84c5f355301a61ae09 | SELF:DOC-20261209-POS-PRD | Owner requested tracker in all three branches; docs only | Branch/remote baseline and documentation checks; no feature promotion or hosting/DB/device operation |

### Known feature baseline (before tracker setup; not a promotion approval)

- POS DEV `89664f724e9833128a8f26c638e40975760b78ed`; API DEV `1516da6d54453aec6fd00441f324de705ecea400`. Receipt designs/fonts/custom-font media prerequisites + common regional names/SQLite11/print modes form the candidate scope; future AI must recompute exact live diff. POS target release channel must remain target-specific. DEV migration `.ai/database/migrations/20261208_regional_names.sql` selects `dnatechy_kallah`; never run it unchanged against TST/PRD.
- Owner-supplied cPanel transcript (attachment `1cf8f09f-a0c7-4ff3-8e35-45471f5a1e4c`, `Pasted text.txt`) confirms DEV API `1516da6` deployed, regional table created, schema_max=11, API health/protected diagnostics/environment/DB/R2 checks and `DEV_DEPLOY_AND_MIGRATION_OK`. Earlier context saying this deployment is pending is historical; this evidence supersedes that status only.
- DEV APK 1.3.9+15 built; owner reports app print OK. New feature A <-> hosting <-> B, offline recovery/custom-font delivery and exact installed-version acceptance remain unverified. Windows build blocked by PDFium dependency download. Do not infer full G5/G6 PASS from printing or hosting health.
- This docs-only setup does **not** promote these features to TST/PRD and does not deploy anything. Historical sync tests do not prove current feature acceptance. Future promotion must resolve remaining DEV evidence, re-read all heads and obtain the scoped report approval.


### 2026-12-09 - Testing Check list documentation checkpoint

- Tracker-ID: DOC-QA-20261209-POS-PRD; target base Prd_v01@c31bf120390982f987783b9959d95ffd63970c13; documentation commit SELF:DOC-QA-20261209-POS-PRD. Owner requested Testing Check list in all three POS branches; this approval is documentation-only.
- Added [Testing Check list](<Testing Check list.md>): stable IDs/revisions, unchanged regressions before changed/new tests within each layer, API/DB/System/Business/Infrastructure Sync checks, append-only per-deployment results and evidence, and explicit failure/pending/acceptance status. G0..G6 and current approval requirements remain in force.
- Documentation links/catalogue/scope/history preservation validated. No app/API implementation, promotion, build, hosting command, schema/data change or actual deployment testing is performed by this checkpoint.


### 2026-12-09 - Short checklist and reusable test plan

Tracker-ID: DOC-QA-V2-20261209-POS-PRD; base Prd_v01@094774f2fcca39817a86c10887e2eae762cde38d; SELF:DOC-QA-V2-20261209-POS-PRD. Owner authorized documentation/data updates in all three POS checkouts. Added exact-candidate DEV/TST/PRD/R2 policy, short main checklist, preserved prior catalogue/history, first-level 40-case definitions and runner/device/offline design. Verified documentation only; runner, script enforcement, live tests and deployment NOT_IMPLEMENTED/NOT_STARTED as applicable.


### PROM-20261210-TST-PRD

- Tracker-ID PROM-20261210-TST-PRD-POS. Source Tst_v01@20a48cceddd0b665825a35a035aaa3db6053b771 -> Prd_v01 base 5baf154b73073a309e56a919802640804b017082 -> SELF:PROM-20261210-TST-PRD-POS; prior accepted source baseline 0db757a. Companion API Test_v01@6a4fa3567a59cad98f8cf1a7cf55da7ea7630b70 -> prd_v01, same batch. One promotion commit per repository.
- Owner 2026-12-10 explicitly requested moving current TST to PRD and bypassing testing/release gates for this release while preparing the R2 publish process. This scoped override authorizes source promotion/process preparation without another preview or ACCEPTED run; missing tests are not fabricated as PASS. Existing branch/package/bucket/hash guards remain enabled. No R2 upload or live hosting operation is performed by this source task.
- Promote 35 Dart/test paths (2 additions: lib/core/common/feature_json_store.dart, lib/ui_kit/analytics_filter.dart; 33 updates). Credit inline customer checkout, bill soft-delete UI, category counter-slip grouping, reusable sales analytics, dropdown/dialog/layout fixes. Full file manifest/why retained in commit body. Preserve releaseChannel=prd, production package/API/bucket/signing identities, target tracker history and existing local pubspec version 1.4.1+17; the pre-existing version edit is not staged or overwritten.
- G1 PASS: 56/56 existing sales-billing, sales-redesign, print-engine and inventory regressions; source parity, CRLF-aware diff and release-script syntax checks PASS. No full release APK/EXE build or PRD device acceptance performed. G2/G3/G4 live PRD deployment/schema/API acceptance WAITING_OUTPUT; G5/G6 target device/full acceptance NOT_STARTED and explicitly waived for this source promotion by owner. TST phone BA0001 / tablet BC0002 peer delivery is observed source evidence only, not PRD acceptance.
- R2 preparation: current BATs have no implemented ACCEPTED-testing gate to bypass. Read-only branch routing and remote reads confirmed kallah / prd; latest Android 1.4.1, Windows 1.4.0. Existing rclone remote r2, Flutter and Inno Setup 6 available. Use .ai/Scripts/android-publish.bat and windows-publish.bat only when publishing is intended; scripts build fresh artifacts and update latest.json after artifact verification. No public upload or notification sent.
- Known source limitations carried unchanged: posted-bill soft deletion emits financial tombstones rejected by the current API; FeatureJsonStore can fall back to local SYNCED settings without queuing. Online peer sales/payment success does not certify these separate flows.

### PROM-20261212-TST-PRD-SALES-SYNC

Owner authorized this TST to PRD promotion and a one-release exception for the manual R2 acceptance check. Source Tst_v01@78f52c1079f2d70be58ad639a5b321a2c62f1dd8 and target base Prd_v01@55c8d0258c5a230f4430ce21597995e096e3a183. Companion API prd_v01@22afe8ebe1c9fc89ee1e8c9877d3f5df4dc9e4b0.

Promote cloud check and Send Error for sale/customer records plus held bill release and receiver replay recovery. Ten promoted runtime/test files match TST ignoring line endings. Production retains its channel, package, environment and version settings. The existing local pubspec version 1.4.3+19 is used for the Android candidate. It and the lockfile formatting changes stay outside this source commit.

57 isolated POS sales and SQLite sync tests passed. Companion API had 38 isolated passes. Manual PRD acceptance is waived for this release by the owner. No acceptance gate is implemented in either publisher, so no bypass switch or permanent script change is required. Publish the Android artifact after verifying the API and schema on hosting and continuity of the installed signing certificate. Live hosting, device acceptance and R2 publication evidence remain pending.


### PROM-20261212-TST-PRD-BILLING-PROFILE

Owner approved TST to PRD migration of the customer and supplier business/address feature. Source Tst_v01@95d8ba114f55314f5c7be8db1f89a374f4af41d6, target base Prd_v01@63a34d4c45801efecaf25938498c21ae68b894df. Companion API prd_v01@d3513e68fa8a936fadb4189267f4a7de3fc3bfe3. One promotion commit per repository.

15 runtime/test paths match the TST billing feature, ignoring line endings. Customer/supplier Add/Edit and sales quick-create capture the person, optional business and billing address using the existing party model. Sales auto-print, reprint, shared/saved invoice and purchase invoice include those details. Reprints use the linked profile at print time. PRD SQL changes are unnecessary for this feature. Existing local pubspec version and lockfile edits are outside the promotion commit.

45 targeted POS tests and 38 isolated API tests passed on PRD source. TST hosting deployment and smoke checks are recorded in the TST tracker. PRD hosting deployment, app build/upload and device acceptance await their own results. Existing android-publish.bat / windows-publish.bat route Prd_v01 to the kallah bucket. Publish after the owner has provided PRD API deployment confirmation.


### PRD billing profile - hosting confirmation

Owner transcript 99abfc11-7f3c-43b3-b59f-e0a30311b505 confirms API d3513e68fa8a936fadb4189267f4a7de3fc3bfe3 deployed. 34 staging tests, API import/health/protected diagnostics, environment, DB and R2 checks passed. Independent public PRD health returned 200 and report-issue returned AUTH_REQUIRED 401. Final common unsupported-method verifier still has the existing non-JSON parse failure.

Android release is pending. A concurrent external production publisher was detected after a second publisher started. The agent stopped its own publisher before upload. The shared local pubspec now reads 1.4.5+21. Verify the remaining publisher's actual APK version, staged manifest and signing identity before declaring publication complete. The last observed public PRD Android release remained 1.4.2+18.


### PROM-20261216-EDIT-BILL-PRD

- Source `Tst_v01@e00d2588155b7453e83df90e58f093336ef7688a` (DEV origin `fbc21825b6ec2c5153f1f0155bfdd351d5c6f672`, tax fix `572b961`) -> `Prd_v01` base `2133a96881ab821fa58404fc6f0d22a5d3493b3f`; target `SELF:PROM-20261216-EDIT-BILL-PRD`. Owner explicitly approved adding these missing edit fixes to TST and PRD; TST targeted tests passed before this promotion.
- Existing typed catalog-price fix already present. Added the correct SQLite tax column and English Cash/UPI change confirmation: No keeps the edit page without writing; OK records the full edited amount with UPI Pending or Cash Paid. Original receipts remain cancelled history; repeated same-method edits keep one active receipt.
- Updated two Sales runtime files and two existing regression files; no new files, schema/API/dependency changes. Production channel and pre-existing local version/lock edits preserved.
- Run `PRD-EDIT-BILL-20261216`: `flutter test --no-pub test/sales_redesign_test.dart test/v1_final_features_test.dart test/release_channel_test.dart --reporter expanded` -> 14 PASS; scoped patch/whitespace checks PASS. App build/install, live hosting/peer sync, owner acceptance and R2 release are not performed by this source promotion.

### PROM-20261218-SYNC-PRD

Tst_v01@4204b0e to Prd_v01 base 80c4de4 target SELF:PROM-20261218-SYNC-PRD. Owner confirmed TST deployment and three-device tests. Sync-only promotion. Recover interrupted peer edits, retry after reconnect and keep minimized Windows sync running. 61 SQLite and billing tests plus one Windows lifecycle test passed. Android ARM64 and Windows debug builds passed with existing local version overrides excluded from commit. PRD API 2d3a292 deployed per owner output, 34 stage tests and API DB R2 smoke passed. Update method JSON postcheck incomplete. PRD device verification pending. No schema or release change.

### PRD-V02-pos-01 / migration only / release HOLD
Tst_v02@fd21b94e8737aa95a00ab708e81ef0d3437a10b6 -> Prd_v02 from 40f7636ce476fef18d1538805d950a106418be14. Owner approved migration after B49 snapshots on four devices with zero differences. Conflict recovery and backup retries, sales, printing and background sync. Test devices used mixed builds. Stock and cross-branch live tests deferred. No public release or schema change. Rollback target 40f7636ce476fef18d1538805d950a106418be14.

PRINT-Prd-B37 | Tst_v02@26c2510 -> Prd_v02 base 1fd42fb SELF PRINT-Prd-B37 | 1.6.1+37 | Queue receipts and counter slips after save. No schema changes. R2 Android and Windows verified.

STMT-PRD-B38 | 2026-12-27 | Tst_v02@763fdf5681cba75462a4b29a2a2514d449a3a4ba -> Prd_v02 base 89ecdd1 | 1.6.2+38 | Owner requested production build and explicitly authorized migration without TST live sync testing. Offline customer and supplier statements, PDF sharing, search and invoice totals. Original PRD package, bucket and channel retained. No schema or API changes. Local candidate. Public R2 HOLD pending PRD release checks.
