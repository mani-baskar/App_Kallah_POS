# KALLAH POS — Project Context & Decisions

**Repository:** https://github.com/mani-baskar/App_Kallah_POS
**Working branch:** `v1.0.1` ONLY
**Updated:** 2026-11-18
**Companion rules:** [AGENT_RULES.md](./AGENT_RULES.md)

## 1. Why this project is a clean restart

The user previously developed a different KALLAH app under `Dev_v01`. Despite substantial development, it did not match expectations. Too many files and poorly localized logic made it hard to locate and debug issues. This project deliberately starts with a small, understandable codebase.

**Main goal:** One maintainable Flutter/Dart POS application targeting Android mobile and Windows desktop, with offline/local-first behavior. Do not migrate the old project or reproduce all its features by default.

**Development principles:** reuse existing code first; minimal files; clear ownership; easy debugging; no unnecessary layers or copied components; common theme; strictly approval-controlled structure.

## 2. Approved high-level architecture (proposal implemented as empty skeleton)

```text
App_Kallah_POS/
├── .ai/
│   ├── AGENT_RULES.md             # Strict shared agent rules
│   └── PROJECT_CONTEXT.md         # Decisions and handoff (this document)
├── android/
│   └── .gitkeep
├── windows/
│   └── .gitkeep
├── assets/
│   └── .gitkeep
├── lib/
│   ├── main.dart                  # Entry point
│   ├── app.dart                   # App setup and navigation
│   ├── core/
│   │   ├── theme/
│   │   │   └── .gitkeep           # One shared theme system
│   │   ├── widgets/
│   │   │   └── .gitkeep           # Reusable UI pieces
│   │   └── database/
│   │       ├── app_database.dart  # Single SQLite manager
│   │       └── database_tables.dart # CREATE TABLE / indexes
│   └── features/
│       ├── home/.gitkeep
│       ├── sales/.gitkeep
│       ├── inventory/.gitkeep
│       ├── people/.gitkeep
│       └── more/.gitkeep
├── test/
│   └── .gitkeep
├── pubspec.yaml
└── README.md                      # Existing file
```

Folders with `.gitkeep` are intentional placeholders. They are not functioning modules. `main.dart`, `app.dart`, both database Dart files and `pubspec.yaml` were created empty on request. `android/` and `windows/` are not yet populated by Flutter-generated native project files.

## 3. What each major location owns

| Location | Responsibility | Boundary |
| --- | --- | --- |
| `lib/main.dart` | App entry point | No business logic |
| `lib/app.dart` | Top-level Flutter app/navigation | Reuse shared theme/widgets |
| `lib/core/theme/` | Central colors, fonts, theme definitions | No per-screen competing theme constants |
| `lib/core/widgets/` | Reusable UI | Do not duplicate widget code in features |
| `lib/core/database/app_database.dart` | SQLite open/create, version, migrations, close | Features reuse it; no separate per-screen DB managers |
| `lib/core/database/database_tables.dart` | Table/index SQL declarations | No scattered duplicate CREATE TABLE strings |
| `lib/features/home/` | Home screen and feature-specific logic | Keep focused |
| `lib/features/sales/` | Sales screen and feature-specific logic | Keep focused |
| `lib/features/inventory/` | Inventory screen and feature-specific logic | Keep focused |
| `lib/features/people/` | People screen and feature-specific logic | Keep focused |
| `lib/features/more/` | More/settings screen and feature-specific logic | Keep focused |
| `test/` | Focused tests | Add only when functionality is approved |
| `.ai/` | Approved agent instructions and project decisions | Not application runtime code |

The five feature folders follow the previously proposed simple POS navigation grouping; this **does not mean those screens have been implemented**.

## 4. Local database decision

Agreed proposal:
- Use **local SQLite**, supporting offline Android and Windows.
- Put connection and lifecycle handling in `lib/core/database/app_database.dart`.
- Put CREATE TABLE and index SQL in `lib/core/database/database_tables.dart`.
- Use one common database manager, shared by all features.
- Use OS-specific app data storage for the runtime SQLite file; do not commit a `.db` file.
- Proposed example filename: `kallah.db` (not yet finalized as implementation).

**Not yet decided or implemented:** exact tables/columns, schema version, migration policy details, Dart database package, SQLCipher/encryption choice, synchronization, backup, API/server integration, or business data models. Ask the user before making these decisions.

## 5. Current exact status

As of this documentation task:
- Working branch `v1.0.1` contains only the approved empty Flutter-oriented skeleton, existing `README.md`, and these `.ai/` documentation files.
- No Dart application logic, UI screens, database creation, SQL tables, dependencies or tests have been implemented.
- `pubspec.yaml` is empty; native platform scaffolding is placeholder-only.
- There is **no working APK, Windows executable or runnable Flutter project** yet.
- No other branch, API repository, hosting, or production environment is in scope.

## 6. Approval procedure for the next task

Before adding even one screen, package, SQL table or config file, the contributing agent must:

1. Read [AGENT_RULES.md](./AGENT_RULES.md) and this document.
2. Inspect latest `v1.0.1` state and search for reusable existing code.
3. Present **exact paths** to be created/edited, **why**, **connections/dependencies** and **verification steps** in understandable Tamil/Tanglish.
4. Wait for user approval; then implement **only** the approved paths and behavior.
5. Report actual checks, modified paths and commit after the work.

Do not silently create `services/`, `repositories/`, `controllers/`, `models/`, `providers/` or additional folder trees. New architecture is a separate proposal requiring approval.

## 7. User preferences captured so far

- Prefer a simple and readable repository over a large theoretical architecture.
- Minimize code duplication and reuse functions/widgets everywhere possible.
- Keep common UI, navigation and theme definitions centralized.
- Make bugs straightforward to trace to a particular file.
- Mobile + Windows are both intended targets.
- Local-first operation has priority over cloud features at this stage.
- Communicate change requests clearly and briefly in Tamil/Tanglish.
- Never treat a plan, empty folder or placeholder file as a completed implementation.

## 8. Change log

| Date | Decision |
| --- | --- |
| 2026-11-18 | User asked for a basic Flutter folder proposal for a fresh KALLAH POS project. |
| 2026-11-18 | Agreed on `lib/main.dart`, `lib/app.dart`, shared `core/`, five `features/` folders, `assets/`, `android/`, `windows/`, `test/` and `.ai/`. |
| 2026-11-18 | Agreed that SQLite implementation will be centered in `lib/core/database/app_database.dart` and `database_tables.dart`. |
| 2026-11-18 | User explicitly approved committing **only empty files and placeholders** to branch `v1.0.1`; committed as `d223f2e`. |
| 2026-11-18 | User requested shared agent documentation inside `.ai/` to support Antigravity; documentation only, no application code. |

**Important:** This document records agreed scope; it is not authorization to implement features without a new user approval.
