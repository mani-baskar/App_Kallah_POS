> Preserved original checklist from Dev_v01@9e4465c44c383f68cdf1376776b0646c091c712a; original UTF-8 SHA256 7aee6df0297aa1b9b156900ac7a048565809985b4adb6d23db338f9d55cbb096. Only relative links rebased for this folder. Current quick rules: [Testing Check list](<../Testing Check list.md>).

# Testing Check list

[Deployment Tracker](<../Deployment Tracker.md>)-udan indha document-ai ovvoru deployment/testing task-kku mun padikkavum. Idhu **reusable test catalogue + deployment-wise evidence history**. Rules common; catalogue/results indha branch-kku sondham. Documentation setup testing/deployment authorization alla.

## 1. Ovvoru deployment-kkum process

1. Deployment Tracker Batch-ID, target environment, POS/API repo+branch+**full deployed SHA**, app package/version/build hash, schema version, A/B device labels, tester/date (Asia/Calcutta) record pannavum. Planned SHA, pushed SHA, deployed SHA, installed build-ai separate-a verify pannavum. API-only update-na existing client versions record pannavum.
2. Source/target diff + previous accepted run + **existing test/ suites, manual cases, known failures** compare pannavum. Table below starter index mattum; already-tested behavior/cases ellam catalogue-kku import pannavum. Existing test files-ai replace panna vendam. Target-la feature illai endraal reason record; DEV results-ai TST/PRD PASS-a copy panna vendam.
3. Affected Test-ID revisions/new IDs + steps/expected results + Android/Windows/API matrix plan pannavum; Deployment Tracker approval/scope follow pannavum. Ovvoru run-um selected latest active revisions-ku NOT_STARTED-il start aaganum; previous PASS carry panna koodathu.
4. **Ovvoru applicable layer-il: unchanged old regression cases first -> changed revisions/new cases last.** Old regression FAIL-na adhe layer STOP; correct/fix scope-kul rerun pannitu thaan new tests. Hosting/DB/API prerequisites verify aagamal device tests start panna vendam. G0..G6 order and layer-specific owner-output confirmation Deployment Tracker-padi mandatory.
5. Results/evidence append pannavum. Required FAIL/BLOCKED/WAITING_OUTPUT/NOT_STARTED irundhaal deployment testing complete alla. Failure fix-kku new attempt number; old failure retain. Fix affect panna earlier tests-aiyum rerun pannavum. Final required results PASS/all justified NOT_APPLICABLE + G6 owner acceptance aanal mattum ACCEPTED; adutha environment promotion appuram.

## 2. Test revision/history preserve pannum rule

- Stable ID e.g. QA-SALES-01; first definition @r1. Steps/expected result change-na **same ID @r2 as a new row at catalogue bottom**; previous @r1 definition/results retain. New feature-na new ID, bottom-il add. Same ID-oda latest revision mattum current; earlier revisions historical. IDs reuse/renumber panna vendam.
- New/revised case first successfully verified deployment-kku appuram, next deployment-il existing regression-a consider pannavum. Catalogue row/date order preserve; execution order run plan-la explicitly record. Future revision vandhaal latest definition thirumba changed-tests tail-il poganum.
- Oru revision-um self-contained-a irukkanum: feature/module, safe preconditions/test-data alias, exact numbered steps or version-pinned test procedure, expected visible/business/DB/API outcome, platforms and automated test path/test name where available. Previous revision -> new revision enna/yen maaruchu, introduced Batch-ID/full source SHA record pannavum. Starter summaries-ai overwrite pannaamal detailed revisions/child cases append panni actual run-kku mun ready pannavum.
- Feature approved-a remove aanaal retirement Batch-ID/reason append pannavum; old rows/results delete panna vendam. Promotion-il target catalogue/history-ai preserve panni approved definitions merge pannavum; DEV document-ai whole-file overwrite panna vendam. Same ID/revision different definitions-na next unused revision + source/supersession note append pannavum; target definition/results retain.
- Screenshots/output paths/attachment IDs, counts/assertions, HTTP status + safe response observations, timestamps/versions use pannavum. Password/token/key, connection string, full customer/bill data/log dump commit panna vendam. Evidence secure authorized location-il retain; link expire aanaal evidence unavailable-nu record pannavum.

## 3. Existing POS regression starter catalogue

Indha @r1 summaries **definitions only; execution PASS alla**. Ovvoru deployment-il applicable existing suites unfiltered-a run pannavum; specific test names/results-ai run evidence-la list pannavum. Exact feature cases missing-na preserve/add detailed child IDs before acceptance. Paths below `test/`-relative; current checkout implementation thaan source of truth.

| Test-ID@revision | Safe action -> expected regression outcome | Existing automated suites |
| --- | --- | --- |
| QA-BOOT-01@r1 | Existing install update/restart; dashboard open -> correct environment/version, retained session/data and working entry actions | widget_test.dart; dashboard_module_test.dart; release_channel_test.dart |
| QA-ACCESS-01@r1 | Approved owner/limited-role fixtures; branch/admin actions -> permitted actions work, forbidden actions blocked, branch data isolated | administration_module_test.dart; branches_module_test.dart |
| QA-STOCK-01@r1 | Create/edit/import/count test items -> category/unit/prices and stock reconcile; invalid/duplicate rows handled without silent overwrite | inventory_module_test.dart; inventory_products_redesign_test.dart |
| QA-SALES-01@r1 | Test order -> bill -> payment -> return -> correct totals/tax/rounding, unique bill numbers, saved history and correct stock/credit effects | sales_billing_test.dart; sales_redesign_test.dart; orders_module_test.dart; orders_redesign_test.dart; returns_module_test.dart |
| QA-PURCHASE-01@r1 | Supplier purchase/receipt/payment test flow -> payables, stock and supplier balances reconcile | purchase_module_test.dart; suppliers_module_test.dart |
| QA-MONEY-01@r1 | Cash open/in/out/close, expense, credit capture/settlement -> correct ledger/outstanding/variance and permissions; no duplicate posting | cash_module_test.dart; credit_dues_module_test.dart; expenses_module_test.dart |
| QA-PEOPLE-01@r1 | Customer/reward, staff and asset test flows -> correct names, related records, rules and role visibility | customers_module_test.dart; employees_module_test.dart; assets_module_test.dart |
| QA-REPORT-01@r1 | Known test period + transaction totals -> reports/exports match source totals with correct branch/permission filtering | reports_module_test.dart |
| QA-PRINT-01@r1 | Print/reprint representative documents -> correct header/footer, amounts, supported script/fonts and paper width; real printer output separately verified | print_engine_test.dart |
| QA-UI-01@r1 | Navigate/scroll/resize Android + Windows, expand/collapse menu, tabs and accessible font sizes -> usable controls, correct content and no overflow | sub_module_navigation_test.dart; menu_style_test.dart; ui_kit_vertical_scroll_test.dart |
| QA-SYNC-01@r1 | Existing system/data/media sync fixtures -> compatible payloads, durable pending state, scope-safe reads and correct media processing | sqlite_system_sync_test.dart; common_engines_test.dart; device_data_request_engine_test.dart; media_sync_engine_test.dart |
| QA-RECOVERY-01@r1 | Disposable pending/restart/recovery fixtures -> retained transactions and safe recovery, no live DB reset/deletion | secret_db_service_test.dart; secret_recovery_test.dart |
| QA-NOTIFY-01@r1 | Notification/native adapter fixtures -> correct routing/state/deduplication; actual device delivery separate | notification_engine_test.dart; notification_native_adapter_test.dart |
| QA-VOICE-01@r1 | Existing voice/speech fixtures -> expected model/fallback/recognition handling with optional hardware availability recorded | speech_to_text_engine_test.dart; voice_model_engine_test.dart |

Local G1 evidence: run existing analyzer and test commands from the verified checkout (`flutter analyze --no-pub`, `flutter test --no-pub`); capture exact invocation, exit code and per-suite pass/fail/skip counts. Dependencies/toolchain missing-na BLOCKED with reason. Filtered/partial runs, mocks and successful builds **full regression or live acceptance proof alla**; failures/skips/exclusions-ai list pannavum, green counts-kul maraikka vendam.

## 4. API + DB + live POS integration catalogue

Local tests-ku additional-a, ovvoru deployment-il applicable live cases required. Exact endpoint/method/payload/table mapping and validation query-ai approved **current target code/schema**-il irundhu resolve pannavum; guessed endpoints/SQL vendam. API/DB actual outputs owner/authorized access moolam verify pannavum; health-only success business sync PASS alla.

| Test-ID@revision / gate | Preconditions + action -> required proof |
| --- | --- |
| QA-ENV-01@r1 / G2-G4 | Approved target deployment + auth -> deployed SHA/API environment, target DB/R2 identity, health/version, relevant authenticated endpoints match; unauthorized request denied |
| QA-DB-01@r1 / G3 | Actual schema before/after approved migration -> required columns/indexes/constraints, tenant+branch scope, canonical FK/UID resolution, soft deletion and record-version rules match sync contract; existing rows retained, rerun safe |
| QA-CONTRACT-01@r1 / G4 | Installed SQLite version + live capabilities -> schema_min <= client <= schema_max; required domains/actions/payloads and write-lease signatures/expiry accepted; unsupported write fails safely |
| QA-SESSION-01@r1 / G4-G5 | Already-activated approved devices; restart/refresh/token expiry and reconnect -> valid unrevoked session recovers without reactivation/extra sessions; invalid credentials denied; do not rotate/deactivate real keys for testing |
| QA-SYSTEM-01@r1 / G5 | Same-branch A/B, verified API -> System Sync applies configured modules/permissions/master/config revisions without overwriting local pending business work |
| QA-BUSINESS-01@r1 / G5 | Unique approved test bill with sale/payment/stock/cash/credit effects: A -> hosting -> B, then a different B-origin bill -> hosting -> A -> same business identities/totals/versions on both; commands/receipts/cursors prove each direction; no duplicate ledger effects |
| QA-OFFLINE-01@r1 / G5 | Isolate one approved device network; save bill, restart, reconnect -> local history usable; pending durable while offline; acknowledged/uploaded/downloaded on reconnect; refresh/page updates show remote changes without manual DB edits |
| QA-PENDING-01@r1 / G5 | Record existing pending IDs/counts before sync (sanitized) -> accepted receipts plus canonical hosting rows plus peer data reconcile after recovery; no lost bill or re-created IDs. Empty queue requires explicit zero-state evidence; never delete/reset SQLite/hosting to force success |
| QA-REPLAY-01@r1 / G5 | Approved duplicate retry/concurrent edit/soft-delete fixtures -> idempotent replay, deterministic conflict/review state, tombstone/version propagation and no duplicated stock/cash/credit. Rejected command reason visible; never silently label it synced |
| QA-ISOLATION-01@r1 / G4-G5 | Approved other-tenant/branch fixtures and read-only environment checks -> forbidden reads/writes denied, no cross-tenant/branch leakage; DB/R2/API/channel routing stays target-specific; no writes into other environments |
| QA-INFRA-01@r1 / G4-G5 | Infrastructure Sync + approved media/settings fixture -> correct bucket/asset hash/download/retry, branch settings reach both devices, local hardware settings remain device-local where specified; app updates reach only correct channel/devices |
| QA-DEVICE-01@r1 / G5 | Correct installed Android/Windows versions; run affected page/workflow, refresh and real receipt tests -> expected content/actions, stable navigation/layout, correct fonts/language/logo/media and actual printer output; screenshots/output retained per platform |

Every command block: Deployment Tracker-padi one bounded layer, verified target assertions, fail-fast + sanitized output; AI review/confirmation before next layer. PRD tests use separately approved test account/data and safe procedures; indha documentation permission live transactions, key changes, DB cleanup, installs or releases-ai authorize pannadhu.

## 5. New / changed test definition (append here)

Oru case-kku indha compact record copy pannavum; placeholder records-ai executed tests-nu count panna vendam.

| ID@revision; previous revision; change reason | Introduced Batch-ID + full source SHA | Feature; platforms; safe preconditions | Numbered steps / pinned procedure | Expected result |
| --- | --- | --- | --- | --- |
| _Template only_ | _Batch + SHA_ | _Module; Android/Windows/API; fixture alias_ | _1. action; 2. action; query/assertion or test path+name_ | _Exact visible result, totals/counts, identity/version/scope rules_ |

## 6. Deployment run record (append one block per deployed build)

G1 plan stage-il Run-ID open pannalam; deployed/installed fields actual verification varumvarai WAITING_OUTPUT. Deployment confirm aanadhum actual manifest/evidence-ai dated addendum-a append pannavum. Copy template; actual values fill pannavum. Result definitions/catalogue revisions immutable; evidence correction-na dated addendum. Same build retest-na attempt append; code/API/build change-na new Run-ID linked to previous run.

- **Run-ID / Batch-ID / attempt / date+tester:** ...
- **Environment / previous accepted Run-ID:** ... (unknown-na UNKNOWN; guess panna vendam)
- **POS source/deployed SHA, installed Android+Windows package/version/hash; API source/deployed SHA+URL; schema version:** ...
- **Test fixtures/device A+B aliases; approved scope; G2/G3/G4 prerequisite evidence:** ...
- **Ordered plan:** unchanged Test-ID@rev list -> changed/new Test-ID@rev list, per applicable gate; includes existing automated suites and required manual/live cases.

| Test-ID@rev / attempt / platform+device | Expected reference | Actual observation + sanitized evidence link + timestamp | Result | Defect / fix SHA / next attempt |
| --- | --- | --- | --- | --- |
| _Template only_ | _Pinned definition_ | _Actual output/counts; no inferred success_ | NOT_STARTED | _If applicable_ |

- **Totals:** selected / passed / failed / blocked / waiting / not-started / not-applicable / automated skips+exclusions (counts reconcile; Android and Windows outcomes separate).
- **G0..G6 status + linked Deployment Tracker entry; pending bills before -> acknowledged/canonical/peer confirmed -> remaining; known issues:** ...
- **Final:** NOT_STARTED / IN_PROGRESS / FAILED / BLOCKED / WAITING_OUTPUT / ACCEPTED; owner acceptance reference only after required evidence verified. Old failures stay visible after successful rerun.

Per-test Result: NOT_STARTED / PASS / FAIL / BLOCKED / WAITING_OUTPUT / NOT_APPLICABLE (explicit reason, impact-based approval reference). No output => WAITING_OUTPUT; no native screen/printer test => unverified, not PASS. Evidence lost/contradictory-na acceptance review reopen; history edit panna vendam.

## 7. Branch-local history / open items

This checkout: **DEV / Dev_v01**.

| Record / date | Basis | Actual status / evidence |
| --- | --- | --- |
| DOC-QA-20261209-POS-DEV / 2026-12-09 | POS Dev_v01@dc1f13eab318d78127825ac01138ce595016be06; owner requested this checklist in POS DEV/TST/PRD | Documentation setup only; catalogue NOT_STARTED; no runtime deployment or acceptance run. Documentation commit SELF:DOC-QA-20261209-POS-DEV (resolve via Tracker-ID trailer). |
| HIST-DEV-UI-20261209 / 2026-12-09 | POS Dev_v01@dc1f13eab318d78127825ac01138ce595016be06; [.ai/PROJECT_CONTEXT.md](<../.ai/PROJECT_CONTEXT.md>), readable-business-screens entry | Historical local evidence only: 92 filtered tests passed, Windows/Android Release builds passed; 5 baseline navigation/gallery tests failed and were excluded. Live API/bidirectional recovery and native visual acceptance were not verified by that run; no deployment acceptance inferred. |

Open: Template 04 narrow last-title scrolling; horizontal/vertical/accordion reordering; Test gallery preview switching. Prior evidence reproduced these five failures against baseline 8a37066d66c0e49be1376a1e36a6ce5b055c4c30. Preserve them as QA-UI-01 regressions; rerun on current deployment, do not silently exclude them to claim acceptance. Historical log files in TEMP are not durable acceptance evidence; original context/commit records remain the reference.
