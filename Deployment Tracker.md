# Deployment Tracker

Read [Testing Check list](<Testing Check list.md>) for preserved regression cases, new/updated test revisions and per-deployment POS/API/sync evidence. G1/G4/G5/G6 must link the applicable Run-ID; historical PASS does not verify a new build.

AI entry rule: **`migrate`, `promote`, `deploy` sonnaal mudhalil PREVIEW_ONLY.** Current source/target compare panni Tamil/Tanglish impact report koduthu owner approval vaanganum. Approval varum varai target files, commits, pushes, hosting, SQL, app release/install execute panna koodathu. Read-only inspection allowed. Existing explicit approval-ai adhe scope-kku marubadi ketka vendam.

## Promotion / release test gate

- **TST entry:** before target edits, read source DEV Testing Check list; verify ACCEPTED Run-ID matches the exact proposed POS code, deployed API/schema and tested artifacts. No older PASS substitution.
- **PRD entry:** same check against exact TST candidate + scoped owner production approval. Target environment gets its own tests after promotion.
- **R2:** PRD A/B/W + offline + required API/regressions accepted first; then publish only the identical tested artifacts. Source/build/API change makes evidence stale. Strict docs-only evidence exception: [runner design](<Deployment Testing/README.md>).
- **Android ABI rule for R2 updates (DEV & TST vs PRD):** DEV (`kallah-dev`) and TST (`kallah-tst`) R2 Android updates MUST be published as **Combined (`android-arm64,android-x64`)** APKs (`.\.ai\Scripts\android-publish.bat` / `Build_Android_R2.ps1 -PublishToR2` without `-Target Phone`). Never publish an ARM64-only (`-Target Phone`) APK to DEV or TST R2, because x86_64 Android emulators that accept the in-app update will crash on launch with `UnsatisfiedLinkError: libflutter.so is for EM_AARCH64 (183) instead of EM_X86_64 (62)`. PRD (`kallah`) uses `Phone` (`android-arm64`).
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

Repository: **mani-baskar/App_Kallah_POS**; this checkout: **TST / Tst_v01**. Ledger below belongs only to this branch.

| ID / date | Source | Target base | Target commit | Scope / approval | Verification |
| --- | --- | --- | --- | --- | --- |
| DOC-20261209-POS-TST / 2026-12-09 | N/A (documentation setup) | Tst_v01@f406742ea8f8d2352c6ea64880ce52c42678e613 | SELF:DOC-20261209-POS-TST | Owner requested tracker in all three branches; docs only | Branch/remote baseline and documentation checks; no feature promotion or hosting/DB/device operation |

### Known feature baseline (before tracker setup; not a promotion approval)

- POS DEV `89664f724e9833128a8f26c638e40975760b78ed`; API DEV `1516da6d54453aec6fd00441f324de705ecea400`. Receipt designs/fonts/custom-font media prerequisites + common regional names/SQLite11/print modes form the candidate scope; future AI must recompute exact live diff. POS target release channel must remain target-specific. DEV migration `.ai/database/migrations/20261208_regional_names.sql` selects `dnatechy_kallah`; never run it unchanged against TST/PRD.
- Owner-supplied cPanel transcript (attachment `1cf8f09f-a0c7-4ff3-8e35-45471f5a1e4c`, `Pasted text.txt`) confirms DEV API `1516da6` deployed, regional table created, schema_max=11, API health/protected diagnostics/environment/DB/R2 checks and `DEV_DEPLOY_AND_MIGRATION_OK`. Earlier context saying this deployment is pending is historical; this evidence supersedes that status only.
- DEV APK 1.3.9+15 built; owner reports app print OK. New feature A <-> hosting <-> B, offline recovery/custom-font delivery and exact installed-version acceptance remain unverified. Windows build blocked by PDFium dependency download. Do not infer full G5/G6 PASS from printing or hosting health.
- This docs-only setup does **not** promote these features to TST/PRD and does not deploy anything. Historical sync tests do not prove current feature acceptance. Future promotion must resolve remaining DEV evidence, re-read all heads and obtain the scoped report approval.


### 2026-12-09 - Testing Check list documentation checkpoint

- Tracker-ID: DOC-QA-20261209-POS-TST; target base Tst_v01@f4d3240445a667d54740b34d827c9b0e65e71f45; documentation commit SELF:DOC-QA-20261209-POS-TST. Owner requested Testing Check list in all three POS branches; this approval is documentation-only.
- Added [Testing Check list](<Testing Check list.md>): stable IDs/revisions, unchanged regressions before changed/new tests within each layer, API/DB/System/Business/Infrastructure Sync checks, append-only per-deployment results and evidence, and explicit failure/pending/acceptance status. G0..G6 and current approval requirements remain in force.
- Documentation links/catalogue/scope/history preservation validated. No app/API implementation, promotion, build, hosting command, schema/data change or actual deployment testing is performed by this checkpoint.


### 2026-12-09 - Short checklist and reusable test plan

Tracker-ID: DOC-QA-V2-20261209-POS-TST; base Tst_v01@68f5dbed7b9b07daac9ee20ca96a91cf4f0661bf; SELF:DOC-QA-V2-20261209-POS-TST. Owner authorized documentation/data updates in all three POS checkouts. Added exact-candidate DEV/TST/PRD/R2 policy, short main checklist, preserved prior catalogue/history, first-level 40-case definitions and runner/device/offline design. Verified documentation only; runner, script enforcement, live tests and deployment NOT_IMPLEMENTED/NOT_STARTED as applicable.


### PROM-20261210-DEV-TST / 2026-12-10

- Source: POS Dev_v01@508e05c9a5e8d8c1f96e958953673f6f51555ea6; prior source baseline b6b226f4e59c9250471f5e174343ae7af40e0cfb. Target Tst_v01@0db757a7627892f804d3026208ce7ed382ef2d6b -> SELF:PROM-20261210-DEV-TST-POS. API dependency: Dev_v01@5dd0bca2d9fb7c1960ee16c6ce754f2232210789 -> Test_v01, same batch.
- Owner 2026-12-10: "athulam panatha na manual ah test paniten nee test ku move panalam". Owner reports manual DEV testing and explicitly requests immediate TST promotion without another preview/acceptance round; this overrides the earlier preview and exact automated DEV acceptance gate for this batch only. No fabricated per-case PASS or automated ACCEPTED run.
- Scope: 35 runtime/test paths (2 added, 33 updated; zero removals), plus branch-local context/checklist/tracker. Credit inline-customer checkout; soft-delete bill UI; JSON print categories and grouped counter slips; sales analytics filters/charts; dialog lifecycle/dropdown overflow fixes. Exact file manifest/why is in the promotion commit body.
- Preserve: releaseChannel='tst', Android/Windows/package/API environment configuration, target tracker/checklist history and test evidence. No dependency/version/SQLite schema change, SQL execution, app install, R2 publication, hosting or PRD/Publish/gateway/.env change.
- G0 PASS (explicit owner manual sign-off/override). G1: POS 11/11 focused inventory UI/domain tests, exact DEV runtime/test parity except target release_channel.dart; analyzer 0 errors, 1 existing app.dart:2535 warning, 145 infos (analyzer nonzero retained). API dependency 22/22 isolated System Sync tests. G2/G3/G4 WAITING_OUTPUT; G5/G6 target live acceptance NOT_STARTED. Source push is not deployment acceptance.
- Known source limitations preserved for TST testing: (1) voidPostedBill sends financial tombstones which the current API financial-graph guard rejects; local bill deletion is not proof of successful hosting/peer sync. (2) FeatureJsonStore uses inventory.products.update (not in InventoryFunctionKeys) and catches write failures / offline incompatibility by persisting locally as SYNCED without enqueuing; branch print-setting delivery is not certified. These need separate corrective work; this source promotion does not fix or certify them.


### LIVE-TST-20261210-SYNC-01 - device checkpoint

TST runtime baseline POS promotion 1f2f298; live API e2d7a87. User reported phone BA0001 missing on tablet. Tablet had no real network; recovered same AVD/activation/data via cold boot and 2 GB runtime launch under host memory pressure. Existing BA0001 and one new reverse Cash fixture BC0002 now appear once on both devices with matching line/payment graphs; pending/unresolved 0. No application/API/schema patch, build or hosting action. Schema snapshot from owner reviewed; common verifier PUT 403 remains open. Scoped peer test success only, not full G5/G6 acceptance; canonical hosting proof, Windows/offline/full catalogue and exact artifact/source binding remain unverified. Full sanitized observations/APK hashes in .ai/PROJECT_CONTEXT.md; result appended to Testing Check list.md.

### PROM-20261212-CLOUD-RELEASE
Owner confirmed DEV BB0007 release reached the peer after installing the DEV document-item soft-deletion column, and requested DEV -> TST. POS source Dev_v01@c7d2b74afd67f6eedb9bc5347ae03c797aec2f7e, previous promoted source 508e05c9a5e8d8c1f96e958953673f6f51555ea6, target base Tst_v01@20a48cceddd0b665825a35a035aaa3db6053b771. One TST commit covers per-record sale/customer cloud verification, bill history/held bill actions, and preserving unchanged held bill lines on release. Runtime files: lib/core/common/controlling/controlling_engine.dart; lib/core/common/sync/business_transaction/business_transaction_engine.dart; lib/features/customers/customers_page.dart; lib/features/customers/customers_service.dart; lib/features/sales/sales_history_page.dart; lib/features/sales/sales_hold_recurring_page.dart; lib/features/sales/sales_service.dart; lib/ui_kit/ui_kit.dart. Target tests: test/sales_billing_test.dart; test/sqlite_system_sync_test.dart. TST-only environment/config and previous test evidence retained. API companion Dev_v01@ff5d692889ac7f8bcb10669de90e11bf3e0b1824 -> Test_v01. TST hosting schema requires ops_document_items.deleted_at_ms on dnatechy_kallah_tst. Local tests and live TST device/hosting status are recorded separately.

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


### PROM-20261216-EDIT-BILL-TST

- Source `Dev_v01@fbc21825b6ec2c5153f1f0155bfdd351d5c6f672` (tax fix `572b961`, payment fix `fbc2182`) -> `Tst_v01` base `7ce173cc874033d32e825d22a9fb899d5475d7ec`; target `SELF:PROM-20261216-EDIT-BILL-TST`. Owner explicitly approved adding the missing edit fixes to TST and PRD.
- Existing typed catalog-price fix already present. Added the correct SQLite tax column and English Cash/UPI change confirmation: No keeps the edit page without writing; OK records the full edited amount with UPI Pending or Cash Paid. Original receipts remain cancelled history; repeated same-method edits keep one active receipt.
- Updated two Sales runtime files and two existing regression files; no new files, schema/API/dependency changes. Target channel, local version/lock edits and untracked devtools file preserved.
- Run `TST-EDIT-BILL-20261216`: `flutter test --no-pub test/sales_redesign_test.dart test/v1_final_features_test.dart test/release_channel_test.dart --reporter expanded` -> 14 PASS; patch and whitespace checks PASS. App build/install, live hosting/peer sync, owner acceptance and R2 release are not performed by this source promotion.

### PROM-20261218-SYNC-TST

Dev_v01@81ef51b to Tst_v01 base cce061a target SELF:PROM-20261218-SYNC-TST. Owner confirmed DEV deployment and three-device tests. Sync-only promotion. Recover peer edits and duplicate voids with API Test_v01 c4f56ad. Add reconnect and minimized Windows retry. Adapt test to branch-scoped SQLite without DEV filter helpers. 61 SQLite and billing tests plus Windows lifecycle passed. Android and Windows debug builds passed with existing local version override. TST hosting and live acceptance pending. No schema or release change.

### PROM-V02-POS-20261219
Dev_v02@ecc6459768424bc5308e2f4c59b3e17c3ffc01a4 -> Tst_v02 base Tst_v01@4204b0e774d2965a51f6304a682578ea88ab1e08 SELF:PROM-V02-POS-20261219. Bill reconciliation, conflict guards, Android jobs, Windows tray, sales filters and v02 build tools. TST 1.5.1+27 retained. 165 tests PASS. Owner approved Git migration. Live acceptance pending. Rollback by reviewed revert of this promotion.

### UPDATE-TLS-20261219
Dev_v02@4aa50f6da604355052073e32acb8587ed1f78a86 -> Tst_v02 base 56e13dc5 SELF:UPDATE-TLS-20261219. Owner requested both. Update GET retries and stage-specific errors. No release, API or schema change.

### POS-LABEL-20261219
Dev_v02@fd3c965383e05d06be8be298d300151d57a8f8fc -> Tst_v02 base b34ba507 SELF:POS-LABEL-20261219. Owner requested both. Channel label in Recents and splash. No release, API or schema change.

### BILL-RELAY-02
Dev_v02@1bc1e836a7be64c2394952b7d779b27e90297bb5 -> Tst_v02 base 6bbc3addb3ff50c9a1841ef12788a46dc7268371 SELF:BILL-RELAY-02. Group tablet/desktop billing controls and route encrypted fallback backups in signed JSON parts. TST API a422093. Flutter 453/453. Live release HOLD. Rollback by reviewed revert.

### SR588-TST-B32
Dev_v02@3616dca64bd8318b9153baba3e5b6d690f8c40f1 -> Tst_v02 base add4aa305815dd9b777f863fc3a4d0431d7db2a4, SELF:SR588-TST-B32. Owner requested both channels. Retain SR588 on 58 mm, fit 48 mm head and trim bottom feed. Back up zeroed Windows preferences. Validate v02 release scripts and upload hashes. Local 1.5.6+32, Run-ID SR588-TST-B32 HOLD. No API, schema or PRD changes. Roll back via reviewed revert.

### SESSION-TST-B34
Dev_v02@2e79e89a49a22a1fd12f36410644754877137bd2 -> Tst_v02 base bd84a06a118402163b9730dac90115afc6657ef4, SELF:SESSION-TST-B34. Serialize session renewal, reuse refresh operation after interrupted updates, verify newer sign-in after a late rejection. Reopen from Start after setup. Local 1.5.8+34, Run-ID SESSION-TST-B34 HOLD. No API, schema or PRD changes. Roll back via reviewed revert.

PRINT-Tst-B36 | Dev_v02@567d478 -> Tst_v02 base 867651a SELF PRINT-Tst-B36 | 1.6.0+36 | Queue receipts and counter slips after save. No schema changes. R2 Android and Windows verified.


STATEMENT-TST-B37 | 2026-12-26 | Tst_v02 base 26c2510 | 1.6.1+37 | Owner requested DEV and TST builds. Same ten statement source and test files across channels, with separate versions and identities. No API or schema changes. Local candidates only. Device/offline acceptance and R2 publication pending.

STMT-INVOICE-TST-B38 | 2026-12-26 | Tst_v02 base 000b472 | 1.6.2+38 | Company and branch headers plus period invoice totals and outstanding balances for customer and supplier statements on screen, PDF, print and Excel. Statement-only change. API, sync and schema unchanged. R2 and device acceptance pending.
