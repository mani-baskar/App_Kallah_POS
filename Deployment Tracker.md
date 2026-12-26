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

Repository: **mani-baskar/App_Kallah_POS**; this checkout: **DEV / Dev_v01**. Ledger below belongs only to this branch.

| ID / date | Source | Target base | Target commit | Scope / approval | Verification |
| --- | --- | --- | --- | --- | --- |
| DOC-20261209-POS-DEV / 2026-12-09 | N/A (documentation setup) | Dev_v01@89664f724e9833128a8f26c638e40975760b78ed | SELF:DOC-20261209-POS-DEV | Owner requested tracker in all three branches; docs only | Branch/remote baseline and documentation checks; no feature promotion or hosting/DB/device operation |
| CHK-20261209-POS-DEV-WINDOWS / 2026-12-09 | Dev_v01@7aee4b9ed130746a18d8f179725b2e254e1fe20b (local build source; no feature promotion) | Dev_v01@7aee4b9ed130746a18d8f179725b2e254e1fe20b | SELF:CHK-20261209-POS-DEV-WINDOWS | Owner requested Windows build-error recovery; documentation checkpoint only | Debug/Release builds PASS; release manifest 53/53 entries; full G5/G6 still pending |

### Known feature baseline (before tracker setup; not a promotion approval)

- POS DEV `89664f724e9833128a8f26c638e40975760b78ed`; API DEV `1516da6d54453aec6fd00441f324de705ecea400`. Receipt designs/fonts/custom-font media prerequisites + common regional names/SQLite11/print modes form the candidate scope; future AI must recompute exact live diff. POS target release channel must remain target-specific. DEV migration `.ai/database/migrations/20261208_regional_names.sql` selects `dnatechy_kallah`; never run it unchanged against TST/PRD.
- Owner-supplied cPanel transcript (attachment `1cf8f09f-a0c7-4ff3-8e35-45471f5a1e4c`, `Pasted text.txt`) confirms DEV API `1516da6` deployed, regional table created, schema_max=11, API health/protected diagnostics/environment/DB/R2 checks and `DEV_DEPLOY_AND_MIGRATION_OK`. Earlier context saying this deployment is pending is historical; this evidence supersedes that status only.
- DEV APK 1.3.9+15 built; owner reports app print OK. New feature A <-> hosting <-> B, offline recovery/custom-font delivery and exact installed-version acceptance remain unverified. Windows build blocked by PDFium dependency download. Do not infer full G5/G6 PASS from printing or hosting health.
- This docs-only setup does **not** promote these features to TST/PRD and does not deploy anything. Historical sync tests do not prove current feature acceptance. Future promotion must resolve remaining DEV evidence, re-read all heads and obtain the scoped report approval.

### 2026-12-09 - DEV Windows verification checkpoint

The stale generated CMake install prefix was reset without changing source/dependencies. Actual Debug (33.5s) and Release (162.9s) builds passed; Release identity is KALLAH POS DEV 1.3.9+15 and all 53 install manifest entries exist within its bundle. The earlier Windows build blocker is resolved for this local build. Recovery command, build source and artifact hashes are in [.ai/PROJECT_CONTEXT.md](.ai/PROJECT_CONTEXT.md). GUI/device/printer and current bidirectional sync acceptance remain pending; this checkpoint does not mark G5/G6 accepted or deploy/promote anything.


### 2026-12-09 - Testing Check list documentation checkpoint

- Tracker-ID: DOC-QA-20261209-POS-DEV; target base Dev_v01@dc1f13eab318d78127825ac01138ce595016be06; documentation commit SELF:DOC-QA-20261209-POS-DEV. Owner requested Testing Check list in all three POS branches; this approval is documentation-only.
- Added [Testing Check list](<Testing Check list.md>): stable IDs/revisions, unchanged regressions before changed/new tests within each layer, API/DB/System/Business/Infrastructure Sync checks, append-only per-deployment results and evidence, and explicit failure/pending/acceptance status. G0..G6 and current approval requirements remain in force.
- Documentation links/catalogue/scope/history preservation validated. No app/API implementation, promotion, build, hosting command, schema/data change or actual deployment testing is performed by this checkpoint.


### 2026-12-09 - Short checklist and reusable test plan

Tracker-ID: DOC-QA-V2-20261209-POS-DEV; base Dev_v01@9e4465c44c383f68cdf1376776b0646c091c712a; SELF:DOC-QA-V2-20261209-POS-DEV. Owner authorized documentation/data updates in all three POS checkouts. Added exact-candidate DEV/TST/PRD/R2 policy, short main checklist, preserved prior catalogue/history, first-level 40-case definitions and runner/device/offline design. Verified documentation only; runner, script enforcement, live tests and deployment NOT_IMPLEMENTED/NOT_STARTED as applicable.

### SR588-DEV-B25
Dev_v02@673cc65952b460f4de645aa8fdb3a1a9fd66e644 -> Dev_v02 base 673cc65952b460f4de645aa8fdb3a1a9fd66e644, SELF:SR588-DEV-B25. Owner requested both channels. Retain SR588 on 58 mm, fit 48 mm head and trim bottom feed. Back up zeroed Windows preferences. Validate v02 release scripts and upload hashes. Local 1.4.9+25, Run-ID SR588-DEV-B25 HOLD. No API, schema or PRD changes. Roll back via reviewed revert.

### SESSION-DEV-B27
Dev_v02@3616dca64bd8318b9153baba3e5b6d690f8c40f1 -> Dev_v02 base 3616dca64bd8318b9153baba3e5b6d690f8c40f1, SELF:SESSION-DEV-B27. Serialize session renewal, reuse refresh operation after interrupted updates, verify newer sign-in after a late rejection. Reopen from Start after setup. Local 1.5.1+27, Run-ID SESSION-DEV-B27 HOLD. No API, schema or PRD changes. Roll back via reviewed revert.


STATEMENT-DEV-B30 | 2026-12-26 | Dev_v02 base b3a64ea | 1.5.4+30 | Owner requested DEV and TST builds. Same ten statement source and test files across channels, with separate versions and identities. No API or schema changes. Local candidates only. Device/offline acceptance and R2 publication pending.

STMT-INVOICE-DEV-B31 | 2026-12-26 | Dev_v02 base 7ec854d | 1.5.5+31 | Company and branch headers plus period invoice totals and outstanding balances for customer and supplier statements on screen, PDF, print and Excel. Statement-only change. API, sync and schema unchanged. R2 and device acceptance pending.
