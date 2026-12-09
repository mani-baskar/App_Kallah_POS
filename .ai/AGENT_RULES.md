## 2026-12-09 - Short deployment testing entry

Read [short checklist](<../Testing Check list.md>) first; [Deployment Testing](<../Deployment Testing/README.md>) holds reusable 40-case runner/device/offline and exact-source promotion/R2 requirements. Preserve historical results; current source/build/API evidence gates each environment. Missing A/B/W or offline control means explicit WAITING and precise user action, never PASS. This owner request authorizes documentation/case-data in all three POS branches; executable runner/R2 BAT gate remain NOT_IMPLEMENTED, not claimed enabled.

## 2026-12-09 - Testing Check list

Read [Testing Check list](<../Testing Check list.md>) with [Deployment Tracker](<../Deployment Tracker.md>) before deployment or testing. Preserve test definitions/revisions and branch-local results; rerun existing regressions before changed/new tests within each applicable layer. POS testing includes API/DB and live System/Business/Infrastructure Sync evidence. No inherited PASS, silent exclusions, or acceptance without verified output and owner confirmation. The owner explicitly authorizes this documentation in POS DEV/TST/PRD; it does not authorize feature promotion or runtime/hosting/DB/device changes.

## 2026-12-09 - Deployment Tracker

Read [Deployment Tracker](<../Deployment Tracker.md>) before any migration, promotion or deployment. It defines the owner-approved environment branch map, Tamil/Tanglish file impact report, approval before promotion, one promotion commit per repository and mandatory owner-output verification at each hosting/DB/API/device layer. The current explicit authorization adds documentation to DEV/TST/PRD only; it does not authorize feature promotion, runtime deployment or Publish changes. Older v1.0.1-only notes below do not replace the current explicit branch scope.

# KALLAH POS — AI Agent Development Rules

**Applies to:** Google Antigravity, ChatGPT, Codex, Gemini and any other AI or human contributor working on this project.

**Source of truth:** `mani-baskar/App_Kallah_POS`, branch `v1.0.1`.
**Companion document:** [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md).
**Last agreed:** 2026-11-22.

> User's core rule (Tamil): "Enoda approval illama entha folder structure ayum change or modify panna koodathu. Already ulla code-ah first reuse pannunga. Enakku puriyura maadhiri simple-a maintain pannunga."
>
> English: Do not change the approved folder structure without explicit user approval. Reuse existing code first. Keep the structure simple, understandable and easy to debug.

## 1. Strict scope and permissions

1. Work **only** in the repository `mani-baskar/App_Kallah_POS` on `v1.0.1`, unless the user explicitly changes this instruction.
2. Do not edit, create branches in, push to, or deploy any other repository, project, server, API, admin application or environment.
3. Before writing code or documentation, inspect the current target-branch files and read both documents in `.ai/`.
4. **No file/folder create, delete, rename, move or structural change without the user's explicit approval.** Do not interpret a broad goal as approval for unlisted files or folders.
5. Do not silently edit existing files. Explain each proposed file change and obtain approval before implementation. Stay within the specific approved paths.
6. No cleanup, scaffolding generation, dependency additions, migrations, refactors or configuration changes unless specifically approved.
7. If work needs new files or a changed structure, **stop and request approval before doing that work**.
8. Never force-push, reset, discard unrelated changes or overwrite another contributor's edits.

## 2. Mandatory proposal before each change

Explain in simple Tamil/Tanglish, **before editing**:

- **Goal:** What exact problem/feature is being addressed?
- **Files:** Exact relative paths; mark each as NEW, MODIFY or DELETE.
- **Why:** Why each file is necessary, and why existing code cannot be reused instead (if new).
- **Connections:** Which existing files, features, widgets, tables or functions it uses or affects.
- **Impact:** Behavior, database and mobile/Windows compatibility, if relevant.
- **Verification:** Small, focused tests/checks for the change.

Wait for explicit user approval of those proposed changes. After implementing, report changed paths, tests actually run, and commit/branch if pushed. Do not claim something is built or tested if it is not.

### Commit and push rule (mandatory after every approved update)

After completing and verifying any approved modification:
1. Commit and push the changes to the same repository and branch (`mani-baskar/App_Kallah_POS`, branch `v1.0.1`). Never force-push; rebase/pull first if remote is ahead.
2. Write a **detailed commit message** (subject + body) that clearly explains:
   - **Why:** The exact reason, root cause, or goal behind the change.
   - **What changed:** Every modified/added/removed file and what was changed in it.
   - **Verification:** The exact checks/tests/builds actually run and their results.
3. This ensures future AI sessions and contributors can read `git log` and continue work accurately without losing context.

## 3. Design priorities (strict order)

1. **Reuse first:** Search for an existing suitable function, widget, theme, database helper or screen before creating another.
2. **Minimal code and files:** Prefer a readable, small solution over a new abstraction/framework.
3. **Easy debugging:** A bug should have an obvious starting file; avoid scattering one workflow over many unnecessary layers.
4. **Single source of truth:** Shared theme, common UI and database initialization are centralized; avoid duplicated definitions.
5. **Incremental delivery:** Implement only approved, narrowly scoped functionality; avoid unrelated changes.
6. **Clarity:** Use self-explanatory Dart names; write short comments only where they add value.

Do **not** automatically generate controller/service/repository/provider/model folders for every feature. Such layers require a concrete need and advance approval.

## 4. Approved current structure — strict maintenance (2026-11-21)

The owner explicitly approved moving the 15 business modules directly under `lib/features/`. Do NOT recreate the old `lib/features/modules/` wrapper or a `lib/features/more/` directory without a new, explicit approval.

- `lib/main.dart` — Flutter entry point; `lib/app.dart` — shared app shell, module navigation, theme, layout, bottom shortcuts and the existing **More** button/menu.
- `lib/features/` — exactly these 15 DIRECT business module folders: `administration/`, `assets/`, `branches/`, `cash/`, `customers/`, `dashboard/`, `employees/`, `expenses/`, `inventory/`, `orders/`, `purchase/`, `reports/`, `returns/`, `sales/`, `suppliers/`.
- `lib/features/administration/data_import_page.dart` and `data_import_service.dart` — preserve existing local Excel/CSV import behavior; reuse before creating any Administration code.
- `lib/features/dashboard/dashboard_page.dart` — existing dashboard UI, moved without changing the implementation. `lib/features/home/` remains an intentional legacy navigation-hub placeholder.
- `lib/features/people/` remains a navigation-hub placeholder; `inventory/` and `sales/` each have ONE direct folder, not duplicated folders under a wrapper.
- `lib/features/more/` is removed **only as an unused placeholder directory**. The visible More action, Layout, About and Exit UI remain in existing `lib/app.dart` and `lib/menu/`.
- `lib/core/common/` — shared data provider, loaders, sync helpers; `lib/core/database/` — central SQLCipher SQLite manager and schema; `lib/core/system_sync/` — approved metadata synchronization.
- `lib/core/database/Data Inject/Modules/` — 15 module **JSON metadata assets** (distinct from removed Dart folder `features/modules/`); keep existing IDs and SQLite module ownership.
- `lib/ui_kit/` — shared reusable UI; `lib/activation/` — activation; `lib/menu/` — reusable menu; `test/` — tests; `.ai/` — agent instructions; `docs/` — human-readable documentation.

For future work, keep module-specific screens and functionality in the corresponding DIRECT feature folder, reuse existing provider/database/UI services, and propose every NEW/MODIFY/DELETE path and its dependencies before any code change. Do not add nested service/repository/controller/model folders by default.

## 5. Local-first database rules

- Target: Flutter/Dart on Android mobile and Windows desktop, offline/local-first.
- Existing encrypted SQLCipher SQLite is managed only by `lib/core/database/app_database.dart` and schema/index declarations by `lib/core/database/database_tables.dart`.
- Module navigation is driven by activated local `app_modules`; bundled JSON supplies initial metadata/preview only. Existing `AppDataProvider` and SystemSync contracts must be reused.
- Do not open independent SQLite databases from feature screens, duplicate CREATE TABLE statements, or change live schema, migration behavior, sync rules or API contracts without a separate, explicit approval.
- Runtime database belongs in OS-appropriate app data, never in the source tree.
- Preserve current Android and Windows compatibility and never introduce an online-only dependency for an offline operation without approval.

### 5.1 Physical table naming standard (approved 2026-11-22)

- Every application-owned physical table in SQLite and Hosting MariaDB MUST use exactly three lowercase ASCII letters, followed by an underscore and a descriptive snake_case name: `<prefix>_<table_name>`.
- Do not create unprefixed application tables. SQLite engine-owned objects such as `sqlite_sequence` are exempt. Views, indexes and triggers are not physical tables.
- Approved domain prefixes: `org_`, `app_`, `mst_`, `biz_`, `pos_`, `fin_`, `inv_`, `med_`, `ops_`, `crm_`, `crd_`, `hrm_`, `sup_`, `sys_`, `syn_`, and `rpt_`.
- SQLite and Hosting table names may differ when the approved mapping explicitly points to a shared canonical Hosting table. Keep both identifiers explicit in the mapping documents.
- An approved table rename must update CREATE/ALTER SQL, foreign-key references, runtime SQL, triggers, indexes where their definitions reference the table, and queued `table_name` values. Preserve records and verify foreign keys; never use uninstall/reinstall or DROP/CREATE as a migration substitute.
- Increment the SQLite schema version for a rename and support both fresh installation and in-place migration from the previous version.

### 5.2 Sync v2 schema version & Hosting compatibility rule (mandatory — added 2026-12-02)

- **Current SQLite schema version:** `DatabaseTables.version = 11` (`lib/core/database/database_tables.dart`).
- **Why this rule exists:** `InfrastructureEngine.checkCompatibility()` (`lib/core/common/sync/infrastructure/infrastructure_engine.dart`) enforces `schema_min <= DatabaseTables.version <= schema_max` against Hosting `GET /api/v1/sync/v2/capabilities`. If `DatabaseTables.version` is bumped above Hosting's `V2_SCHEMA_MAX` (even for local-only tables such as notification tables), `checkCompatibility()` fails closed (`Contract: 2 · v2 Business Writes: Disabled · Enabled v2 Domains: None reported`) and **halts all v2 multi-device PUSH/PULL sync** across Owner, Manager, and Employee devices.
- **Mandatory checklist whenever `DatabaseTables.version` is increased:**
  1. **Coordinate Hosting `V2_SCHEMA_MAX`:** Update `V2_SCHEMA_MAX` in authorized DEV Hosting `api.kallah.in/dev/app/modules/sync/service.py` to `>= DatabaseTables.version` (keep `V2_SCHEMA_MIN = 7` for backward compatibility unless explicitly deprecating older builds).
  2. **Document in BOTH handbooks:** Record the schema bump (`vOld -> vNew`, date, and reason) in this section (`5.2`) AND in authorized DEV Hosting `api.kallah.in/dev/.ai/ChatGPTHandBook.md`.
  3. **Notify the user for Hosting deployment:** Explicitly remind the user to deploy `app/modules/sync/service.py` and restart Passenger on Hosting so live multi-device Sync v2 stays enabled.
- **Sync v2 command payload contract rule:**
  - Whenever any POS module writes a new `action` or `fields` shape to `syn_replica_commands` (`ModuleFoundation.commitEnvelope` / `saveBranchParty`), verify the corresponding `_v2_apply_<domain>` handler in Hosting `app/modules/sync/service.py` accepts that `action` and normalizes/validates the payload. A `REJECTED` receipt blocks all subsequent `local_seq` commands for that `(aggregate_kind, aggregate_uid)`.
- **Schema version log:**
  - `v7` (2026-11-22): Three-letter table naming standard + Sync v2 foundation.
  - `v8–v9` (2026-11-26 / 2026-12-02): Local notification engine tables (Phase 1 & 2A); Hosting `V2_SCHEMA_MAX` updated `7 -> 9` + `_normalize_v2_customer_fields` added in `app/modules/sync/service.py`.

## 6. UI reuse and performance

- Reuse common headers, theme tokens, widgets and navigation across features wherever applicable.
- Never independently hardcode a different primary theme in individual screens.
- Keep each feature's UI and behavior in its existing feature folder.
- Optimize for maintainability and reasonable startup/performance without premature complexity.

## 7. Debugging and quality

- First reproduce/localize the issue; inspect only relevant code and dependencies.
- Explain likely cause, precise proposed fix and affected files; avoid wide speculative edits.
- Run the smallest relevant checks first, then `flutter analyze` / applicable tests if a runnable project exists.
- Do not hide, disable or weaken tests just to achieve a green result.
- State explicitly if tests could not run or platform build prerequisites are missing.

## 8. Context boundaries

- Earlier KALLAH `Dev_v01` work is **historical context, not approved code to copy automatically**.
- The new repository exists because the former project became difficult to debug, grew many files and did not meet the user's expectations.
- No assumption that legacy API, admin, permissions, licenses, encrypted SQLite, cloud infrastructure, business logic, or UI have been transferred.
- Any future transfer/reuse must be proposed file-by-file and approved.

## 9. Antigravity / agent handoff

At the beginning of every Antigravity task, explicitly instruct the agent to read:
1. `.ai/AGENT_RULES.md`
2. `.ai/PROJECT_CONTEXT.md`

These Markdown files are the project-level working agreement, **not** a guarantee that every agent automatically loads them. If an agent cannot read these files, give it their contents before asking for changes.

**Conflict rule:** The latest explicit user instruction takes precedence, but never infer authorization for extra paths or scope.


## 2026-12-08 - Current regional-name task scope correction

The owner explicitly corrected the active feature scope to POS Dev_v01 and API Dev_v01. Complete and test DEV, then give the owner a DEV build. Do not promote, commit or push this feature to TST. Earlier explicit TST wording was superseded. Both TST source checkouts were restored to their original HEAD content; this task has made no TST commit/push/deployment/device installation.

SQLite v10 -> v11 adds mst_regional_names and optional immutable sale/purchase name snapshot fields; no business records are deleted. Existing checkpoint snapshot identities are invalidated during the upgrade to obtain a signed snapshot including newly negotiated name domains; checkpoints and pending commands are retained. Coordinate DEV V2_SCHEMA_MAX=11 before installing the new APK. The reusable hosting migration targets existing DEV dnatechy_kallah, not a new database, and must be applied only after verifying the configured DEV DB. No PRD/Publish edit or deployment is authorized.
