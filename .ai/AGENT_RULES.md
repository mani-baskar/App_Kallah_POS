# KALLAH POS — AI Agent Development Rules

**Applies to:** Google Antigravity, ChatGPT, Codex, Gemini and any other AI or human contributor working on this project.

**Source of truth:** `mani-baskar/App_Kallah_POS`, branch `v1.0.1`.
**Companion document:** [PROJECT_CONTEXT.md](./PROJECT_CONTEXT.md).
**Last agreed:** 2026-11-18.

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

## 4. Approved foundation — preserve structure

- `lib/main.dart` — Flutter entry point (currently empty).
- `lib/app.dart` — top-level app setup/navigation (currently empty).
- `lib/core/theme/` — shared app theme.
- `lib/core/widgets/` — reusable UI components.
- `lib/core/database/app_database.dart` — one shared local database manager (create/open/version/migrations/close), **planned; currently empty**.
- `lib/core/database/database_tables.dart` — central SQL table/index declarations, **planned; currently empty**.
- `lib/features/home/`, `sales/`, `inventory/`, `people/`, `more/` — feature-specific screens and behavior (placeholders only).
- `assets/` — app images/icons/logo (placeholder).
- `android/`, `windows/` — Flutter platform locations (placeholders; not yet generated Flutter builds).
- `test/` — tests (placeholder).
- `pubspec.yaml` — dependency manifest (currently empty).
- `.ai/` — agent rules and approved project context.
- `README.md` — existing repository file; preserve unless approved otherwise.

The current repository is **not a runnable Flutter application**. Do not call it functional or ready to build.

## 5. Local-first database rules

- Target: Flutter/Dart on **Android mobile and Windows desktop**, offline/local-first.
- Planned local database: **SQLite**. No database package, encryption implementation, schema or table list has been approved yet.
- Database initialization/connection ownership belongs in `lib/core/database/app_database.dart`, reused by features.
- SQL table and index definitions belong in `lib/core/database/database_tables.dart`.
- Avoid independent SQLite connections or duplicated CREATE TABLE scripts inside each feature.
- Runtime database file (proposed name `kallah.db`) belongs in the platform-appropriate application data directory, **not** under `lib/` or inside source control.
- Before implementing migrations or adding any tables, propose the exact schema and get approval.
- Do not add cloud sync, API dependency or online-only behavior merely because older KALLAH projects had them.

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
