# KALLAH POS — Complete Backend Architecture & Implementation Plan

**Document status:** Architecture proposal approved for documentation; implementation not yet authorized  
**Repository:** mani-baskar/App_Kallah_POS  
**Branch:** v1.0.1  
**Platform:** Flutter / Dart — Android mobile and Windows desktop  
**Architecture:** Local-first POS with encrypted SQLite, Hosting API, MariaDB and Admin control plane  
**Prepared:** 22 November 2026

---

## 1. Purpose and approval boundary

This document consolidates the approved backend direction discussed with the project owner. It is the working architecture and implementation plan for completing the KALLAH POS backend foundation.

The immediate approved deliverable is this document only. It does not authorize implementation, folder creation outside this document, Dart changes, API/Admin changes, SQL execution, deployment, app builds or device installation. Those actions require a later implementation approval with exact paths and scope.

The architecture covers five connected responsibilities:

1. Local database and migration lifecycle.
2. System, business and infrastructure synchronization.
3. Central controlling/orchestration.
4. Hosting API, database and Admin control.
5. Secure on-demand retrieval of information that exists only in a device's local database.

The goal is to finish the core backend foundation before starting the remaining module UI-to-backend integration at scale.

### 1.1 What “backend complete” means in this plan

The word backend must not be used to mean only “the SQL tables exist”.

For this project, the platform backend foundation is complete only when:

- Every SQLite table has an explicit ownership, sync and remote-read policy.
- AppDatabase, Migration Manager and the three sync engines have clear responsibilities.
- Controlling Engine is the only application-level entry point for engine lifecycle and sync requests.
- Local writes remain immediate and reliable while offline.
- System sync and business replication use separate contracts and checkpoints.
- Business transactions can be replicated safely in both directions with idempotency, dependency ordering, conflict handling and branch isolation.
- Hosting API can safely deliver a request to a selected device and receive an approved read-only result from its local database.
- Admin can inspect device, sync, policy, conflict, migration and on-demand request status through authenticated API services.
- Android and Windows behavior is verified.
- Recovery, compatibility, security and performance acceptance tests pass.

The existing 460 function keys and 105 visibility keys are a documented function/permission contract. They do not prove that all 460 module backend functions have already been implemented.

Therefore, completion of this platform foundation may be a major backend milestone and could represent approximately 80% of the **core backend infrastructure scope** if all acceptance gates pass. It must not be reported as 80% of the entire KALLAH POS product backend until the remaining module-owned business services and their tests are also measured.

---

## 2. Current verified baseline

The following baseline is taken from the current v1.0.1 POS source, the existing architecture/mapping documents and the user's post-DDL Hosting export recorded in the project.

| Area | Current verified position | Meaning |
|---|---|---|
| POS application | Flutter/Dart local-first Android and Windows target | Local SQLite remains the immediate source for the active device |
| SQLite | 60 logical application tables, schema version 7 | Schema foundation exists; table count alone does not mean all tables are synchronized |
| Hosting MariaDB | 81 physical tables plus 1 view (82 objects) | User reported CREATE and ALTER scripts completed; supplied export verifies the schema |
| Function mapping | 460 unique owner function keys across 16 module specifications; 105 visibility keys | Permission/function contract is documented, not proof of full runtime implementation |
| SystemSync | Existing startup and hourly control sync | Retrieves system catalog, roster, plan/limits and notices; does not replicate business records |
| SyncEngine | Existing foreground global two-second row poll | Push batch up to 10 and pull batch up to 50; no active-page subscription and not the target hourly recovery worker |
| Legacy capture | Existing generic capture declarations for 25 legacy TableSpec tables, excluding local audit | The 29 v6 business extension tables are not enabled by simply adding them to the legacy row queue |
| Migration | Existing SQLite v7 migration behavior | Migration Manager abstraction and separation of migration ownership from AppDatabase are still required |
| API v1 | POS and API Publish generic sync contracts differ | Business end-to-end replication must not be enabled until a versioned compatible contract is agreed and tested |
| Admin | Existing Admin controls are a separate central control surface | Sync monitoring, conflict review, policy management and device data requests need a defined API-backed workflow |

### 2.1 Existing API v1 mismatch — blocking dependency

The inspected POS v1 client sends a single event envelope to the generic sync push route and expects an uppercase APPLIED acknowledgement with the matching event UID. Its pull client expects a particular event list and server sequence.

The inspected API Publish generic writer expects an operations array, currently accepts only its supported pilot operation types, returns a receipt with a different status casing and uses a different pull cursor/envelope.

These are incompatible contracts. A successful HTTP response is not proof that a business record was committed to the correct Hosting business tables.

**Decision:** preserve existing activation, token, SystemSync, app-update, operational-policy and legacy sync routes. Resolve business replication through a separately negotiated, versioned contract or a fully tested compatibility adapter. Do not silently change the meaning of the existing v1 routes.

---

## 3. Core architecture principles

1. **Local-first:** a valid business action must save to the activated branch's local SQLCipher SQLite database without waiting for the Internet.
2. **One database owner:** all domain services use the existing AppDatabase connection. Feature screens must not open independent SQLite databases.
3. **One active branch:** all POS reads, writes, sync operations, exports and on-demand device queries use the verified active branch and tenant.
4. **Reuse first:** reuse existing SystemSync, SyncEngine, AppDatabase, DatabaseTables, activation/session handling, AppDataProvider and tests before creating new abstractions.
5. **Separate responsibilities:** system metadata, business transactions, infrastructure state, orchestration and migrations must not be mixed together.
6. **No empty-queue polling:** an empty business outbox must not cause repeated network requests.
7. **Explicit policy:** table presence does not automatically permit sync, remote reading or writing.
8. **Server authority:** Hosting decides license, device status, plan, effective access and branch assignment. The device enforces verified cached policy within its permitted offline lease.
9. **No arbitrary remote SQL:** Hosting may request only a registered, parameterized, read-only query. It must never send arbitrary SQL to a device.
10. **Versioned compatibility:** schema, API contract, policy and command capabilities must be negotiated before a domain is enabled.
11. **Safe failure:** failed migration, conflict, missing parent, invalid scope or unsupported contract must preserve local data and pending work.
12. **Android and Windows parity:** the same Dart policies and database contracts apply on both platforms; platform-specific notification/wake-up behavior is an adapter, not a second business implementation.

---

## 4. Target application architecture

The approved logical design is:

- **System Sync Engine:** synchronizes control and metadata.
- **Business Transaction Engine:** synchronizes business aggregates and transactions.
- **Infrastructure Engine:** monitors connectivity, device health, API compatibility, queue health and transport readiness.
- **Controlling Engine:** coordinates when and how the three engines run.
- **Migration Manager:** owns migration rules and upgrade validation.
- **Device Data Access subsystem:** handles authorized Hosting-initiated read requests against local SQLite. It is not a fourth business sync engine.

### 4.1 Responsibility boundary

| Component | Owns | Must not own |
|---|---|---|
| System Sync Engine | License/control snapshot, module and feature catalog, branch roster, plan/limits, notices and verified policy revisions | Sales, Purchase, stock or other business transaction replication |
| Business Transaction Engine | Local outbox commands, active-page sync, hourly recovery, aggregate push/pull, receipts and conflicts | License authority, database schema migration or arbitrary device diagnostics |
| Infrastructure Engine | Network/API reachability, device heartbeat, client/server compatibility, sync health and retry coordination signals | Business posting or business data ownership |
| Controlling Engine | Startup/lifecycle, triggers, priority, serialization, duplicate-request suppression and engine selection | SQL schema definitions, financial rules or direct business writes |
| Migration Manager | Version registry, ordered migration steps, pre/post checks and recovery policy | Opening/closing the database connection or general CRUD |
| AppDatabase | Single database connection, SQLCipher setup, transaction boundary, query/CRUD APIs and coordination of migration execution | Owning all migration implementation code or making network requests from SQLite triggers |
| Device Data Access | Validating and executing approved read-only query IDs and returning results | Arbitrary SQL, remote writes or ordinary business synchronization |

---

## 5. Proposed POS folder structure

The following is the proposed target structure for the approved engine separation. It is a proposal recorded here; no runtime folder or Dart file has been created, moved, renamed or modified as part of this documentation task.

All paths remain inside the approved App_Kallah_POS repository. Existing feature folders and the 15 direct module layout must not be restructured by this work.

### 5.1 Target tree

    lib/
      app.dart
      core/
        common/
          sync/
            system_sync/
              system_sync_engine.dart
            business_transaction/
              business_transaction_engine.dart
            infrastructure/
              infrastructure_engine.dart
            sync_policy.dart
          controlling/
            controlling_engine.dart
          migration_manager/
            migration_manager.dart
          device_data_access/
            device_data_request_engine.dart
            device_data_access_policy.dart
        database/
          app_database.dart
          database_tables.dart

### 5.2 File-by-file proposal

| Path | Action | Purpose and connection |
|---|---|---|
| lib/core/common/sync/system_sync/system_sync_engine.dart | MOVE / rename existing | Move the existing SystemSync implementation from lib/core/system_sync/system_sync.dart. Preserve its working API calls, cache behavior, roster/catalog/plan apply behavior and R2 update handling. Update imports and rename the public class only as part of the approved refactor. |
| lib/core/common/sync/business_transaction/business_transaction_engine.dart | MOVE / rename existing | Move the existing SyncEngine from lib/core/common/sync_engine.dart. Reuse existing push/pull, queue, receipt and local apply logic while replacing the fixed global polling behavior with event-driven and scheduled triggers. |
| lib/core/common/sync/infrastructure/infrastructure_engine.dart | NEW | Own connectivity/API health, heartbeat, compatibility, queue-health signals and bounded retry readiness. Uses the existing activation session and AppDatabase diagnostics. |
| lib/core/common/sync/sync_policy.dart | NEW | Single runtime registry for table classification, sync eligibility, direction, channel, ownership, branch scope and aggregate dependencies. Avoid duplicating table policy in several engines. |
| lib/core/common/controlling/controlling_engine.dart | NEW | Single orchestration entry point used by app.dart. Coordinates startup, resume, reconnect, active page, hourly recovery and manual sync requests. |
| lib/core/common/migration_manager/migration_manager.dart | NEW | Owns ordered schema migrations, preflight checks, post-migration validation and recovery decisions. Receives the database handle from AppDatabase; it does not open its own database. |
| lib/core/common/device_data_access/device_data_request_engine.dart | NEW | Receives authenticated Hosting command-inbox requests, dispatches an approved local read and returns a correlated result. This is a read-request workflow, not a business sync worker. |
| lib/core/common/device_data_access/device_data_access_policy.dart | NEW | Allowlisted query IDs, permitted columns/filters, sensitivity, scope, row/byte limits and expiry rules for on-demand local reads. |
| lib/core/database/app_database.dart | KEEP / MODIFY | Remains the sole database connection and transaction coordinator. Calls Migration Manager, applies sync policy guards, exposes approved local read/transaction methods and signals the controller after committed outbox work. |
| lib/core/database/database_tables.dart | KEEP / MODIFY only if required | Remains the schema/table/DDL source. Do not copy migration logic or create a second table-definition source here. Any trigger changes must follow SyncPolicy and must not perform network calls. |
| lib/app.dart | KEEP / MODIFY | Replaces direct lifecycle ownership of separate workers with one Controlling Engine instance. UI must not call individual engines directly. |
| test/sqlite_system_sync_test.dart | KEEP / EXTEND | Preserve and extend existing SystemSync, queue, migration and regression tests. |
| test/device_data_request_engine_test.dart | NEW, if required by the final implementation | Focused tests for allowlisted local reads, invalid commands, expiry, scope and response handling. |

### 5.3 Restructuring rules

- Reuse the existing implementations before writing replacements.
- Moving a file requires updating all imports, constructors, tests and lifecycle references.
- Do not leave duplicate old and new engine implementations running.
- Do not create a second database connection or a second table schema registry.
- Keep the existing direct 15 business module folders unchanged.
- Keep all source changes inside App_Kallah_POS unless the owner separately authorizes API/Admin work.
- The above file list is the intended proposal. Before implementation, provide the exact move/create/modify list and wait for approval of that implementation phase.

---

## 6. Table ownership, sync and remote-read policy

The SQLite v7 schema contains 60 logical application tables. These tables are divided into four mutually exclusive ownership groups.

| Classification | Count | Default handling |
|---|---:|---|
| System / Control | 8 | Hosting-authoritative metadata delivered through activation/System Sync; never ordinary business row PUSH |
| Business / Domain | 47 | Eligible for approved business replication through domain/aggregate commands; not automatically enabled merely because a table exists |
| Replication Infrastructure | 4 | Device-local transport state; never synchronize these tables as business data |
| Local Audit | 1 | Keep the full local audit table local; send only the required approved audit projection with an accepted business command |
| **Total** | **60** | Every table must have an explicit policy; no unclassified table is allowed |

### 6.1 System / Control tables — 8

- org_branches
- org_users
- org_user_branches
- org_devices
- app_modules
- app_features
- app_settings
- sys_policy_leases

Rules:

- Hosting is authoritative for tenant/branch identity, registered device state, user/branch roster, module and feature access, plan limits and signed policy.
- Device receives only the authenticated branch's effective projection.
- Client-originated business PUSH must not modify Hosting-owned identity, roster, module or license data.
- org_branches is populated through activation/bootstrap.
- org_users and org_user_branches are roster projections, not employee payroll/profile records.
- org_devices contains the approved device roster projection; registration secrets, signing material and installation secrets are never returned.
- app_modules and app_features are system catalog/policy projections.
- app_settings requires row-level rules: shared Hosting-controlled settings may be delivered through System Sync, while device-specific preferences and OS bindings remain local. Do not classify every row in app_settings identically.
- sys_policy_leases is a signed control lease foundation. It must be validated as a signed policy object, not accepted as an ordinary business row. The current SystemSync does not yet populate this table.

### 6.2 Business / Domain tables — 47

**Existing business tables — 18**

- mst_categories
- mst_units
- mst_items
- mst_branch_items
- mst_parties
- biz_resources
- pos_sales
- pos_sale_lines
- pos_purchases
- pos_purchase_lines
- pos_returns
- pos_return_lines
- fin_expenses
- fin_cash_sessions
- fin_payments
- inv_stock_movements
- med_assets
- med_links

**v6 business extension tables — 29**

- ops_work_items
- ops_schedules
- ops_document_steps
- ops_step_lines
- ops_bookings
- sup_catalog_lines
- mst_party_terms
- mst_party_contacts
- crm_groups
- crm_group_members
- crm_interactions
- crm_reward_entries
- crd_obligations
- crd_allocations
- fin_cash_entries
- hrm_staff_shifts
- hrm_staff_punches
- hrm_staff_leave_entries
- hrm_staff_pay_lines
- ops_asset_jobs
- ops_asset_agreements
- ops_asset_events
- fin_budgets
- inv_stock_reservations
- mst_unit_conversions
- inv_stock_cost_entries
- rpt_definitions
- hrm_staff_profiles
- fin_standalone_settlements

Rules:

- These are local-first business records and are eligible for Business Transaction Engine only after the owner-approved aggregate, API capability, direction, dependency and conflict policy is declared.
- Do not add all 47 tables to the old generic row-capture list as a shortcut.
- A single sale, purchase, return, payment or stock operation may touch multiple tables. Its related header, lines, stock, cash, payment, credit and audit effects must be handled as one validated aggregate/command where the domain requires atomicity.
- Child rows must resolve to their parent using stable UIDs and the active branch. Local integer foreign keys must never be sent as portable cross-device identity.
- Some reference/catalog records may be Hosting-to-device or bidirectional according to their explicit ownership rule. Direction is declared per table/domain, not guessed from the fact that the table is business data.

### 6.3 Replication Infrastructure tables — 4

- syn_queue
- syn_replica_identity
- syn_replica_checkpoints
- syn_replica_commands

Rules:

- These are transport bookkeeping and device-local state.
- They must not be included in the business outbox or pulled as ordinary domain records.
- The local queue and v2 command outbox are not the business journal itself.
- Checkpoints are scoped by installation, branch, stream, filter version and epoch as applicable.
- Server-side receipts/change logs are separate Hosting-owned records; they are not a reason to replicate the device's internal queue tables.

### 6.4 Local Audit table — 1

- sys_audit_events

Rules:

- Keep the full device-local audit evidence in SQLite.
- Do not run generic row replication over the entire audit table.
- For an accepted business command, send the minimum approved business audit projection—actor UID, device identity, action/function key, aggregate UID, policy revision, UTC event time and compact before/after evidence—inside the same Hosting transaction as the business effect.
- Control/security audit belongs to the appropriate Hosting control audit owner and must not contain business payloads or secrets.
- Sensitive diagnostic access must be separately authorized and redacted.

### 6.5 Sync eligibility and remote-read eligibility are separate policies

This is a mandatory design rule.

A table can be excluded from automatic synchronization but still be available for a specific, approved Hosting-initiated read request. Conversely, a table that synchronizes to Hosting is not automatically available to every remote reader.

Use independent policy dimensions:

| Policy dimension | Meaning |
|---|---|
| sync_enabled | Whether records from this table/domain may participate in automatic replication |
| sync_channel | System/control, active-page, general-recovery or none |
| sync_direction | Hosting-to-device, device-to-Hosting, bidirectional or none |
| sync_transport | Control snapshot, aggregate command, approved projection or none |
| remote_read_enabled | Whether an approved remote query may read selected data from the device |
| remote_query_ids | Exact registered query IDs allowed for this table |
| remote_read_scope | Device, active branch, tenant projection or other explicitly authorized scope |
| sensitivity | Public operational, internal, personal, financial, HR-restricted, secret or other approved class |
| owner | The module/service responsible for validating the data |
| dependencies | Parent and related aggregates that must be resolved |
| policy_version | Version of the policy used to authorize the operation |

**Default-deny rule:**

- If no sync policy exists, sync is disabled.
- If no remote-read policy/query exists, remote read is denied.
- A remote request must never turn on synchronization automatically.
- A remote-read request must never modify the business record or its sync status.
- An approved remote-read result must not create a syn_queue event, change last_updated, increment row_version or advance a business replication checkpoint.

This permits the required case: a local-only table can remain sync-disabled by default, yet a specifically authorized Hosting request can retrieve a small, approved read-only result from the device when it is online.

### 6.6 Table policy matrix deliverable

Before enabling business replication, produce a complete 60-row policy matrix containing:

- SQLite table name and any different canonical Hosting destination.
- Classification and owner.
- Hosting-owned, device-owned or shared ownership.
- Sync enabled/disabled default.
- Direction and sync channel.
- Transport type: control snapshot, aggregate command, projection or none.
- Branch/tenant/device scope.
- Parent/child dependencies.
- Remote-read enabled/disabled default.
- Allowed query IDs and selected columns, if any.
- Sensitivity and redaction requirements.
- Conflict strategy and retention.
- API capability and minimum compatible client/schema version.

For mixed-purpose tables such as app_settings, the matrix must include row/key-level conditions. A table-level label alone is insufficient.

---

## 7. System Sync Engine

System Sync handles control-plane data required to operate the app. It must remain independent of business transactions.

### 7.1 Scope

- License and device activation status.
- Tenant and active branch identity projection.
- Registered branch devices.
- Active user/employee roster and branch assignment.
- Subscription plan, limits and effective entitlements.
- Module and feature catalog/visibility.
- Versioned shared branch/system settings.
- System notices and app update metadata.
- Signed offline policy lease and policy revision when the API contract is ready.

Do not add Sales, Purchase, Inventory, Cash, Credit, HR business records or promotional business workflows to this engine.

### 7.2 Triggers

| Trigger | Required behavior |
|---|---|
| Successful activation | Fetch and validate the first control snapshot |
| App startup after database readiness | Run a control check immediately |
| Internet reconnect | Run if the cached revision/check is stale or verification is required |
| App resume | Run if the one-hour interval is overdue or a lease/policy check is due |
| Existing hourly cadence | Recheck system metadata and revisions |
| Explicit header action | Allow the controller to request System Sync |
| Lease expiry/near-expiry | Verify the relevant signed policy purpose; do not silently extend an expired lease |

### 7.3 Safety

- Stage and validate the complete response before applying it.
- Apply related control projections atomically.
- Missing or malformed policy data must not be interpreted as permission.
- System data must not echo back into the business PUSH queue.
- A temporary network failure must not erase a still-valid cached lease or roster.
- A verified suspension or expired write lease must prevent new protected writes while preserving pending local records.

Reuse the existing SystemSync API calls, cache, notice and app-update behavior. The restructuring must not regress the current startup/hourly flow.

---

## 8. Business Transaction Engine

This engine is responsible for business replication, not for deciding license or module entitlement.

### 8.1 Local transaction first

Every business operation follows this order:

1. Resolve the verified active tenant, branch, actor, installation and effective function permission.
2. Validate the aggregate, expected revision, business invariants and parent references locally.
3. In one SQLite transaction, write the business header/lines and required stock, cash, payment, credit or other owner effects.
4. Append the required local audit evidence.
5. Add the immutable outbound command/outbox record with a stable operation UID, sequence, expected base revision and canonical payload hash.
6. Commit.
7. Refresh the UI from local SQLite immediately.
8. Notify the Controlling Engine that committed outbound work is available.

The network must not be awaited inside the local business transaction.

### 8.2 Event-driven queue wake-up — replace the fixed global two-second poll

The existing global two-second polling worker is not the target design.

Required behavior:

- When a local transaction commits an eligible outbox event, it signals the Business Transaction Engine immediately.
- If online and authorized, the engine wakes and sends a bounded batch.
- If offline, it leaves the event durable and pending; no repeated failed network request is made.
- Internet reconnect wakes pending push and required pull.
- App resume checks pending work and runs overdue recovery.
- Opening an active module/page requests that page's owned aggregates and dependencies.
- A server notification or device command wake-up requests the corresponding incremental pull.
- The hourly general recovery worker catches anything missed.
- A manual header Sync action may request selected channels through Controlling Engine.
- If the queue is empty and there is no due pull, command, notification or scheduled recovery, do not make repeated business sync API calls.

The event signal is an optimization only. The persisted queue remains the source of truth, so a lost in-process notification is recovered on startup, reconnect, resume or hourly recovery.

SQLite triggers must never make HTTP calls. The transaction owner/AppDatabase coordination layer emits the in-process wake-up only after commit.

### 8.3 Active-page sync

- On page open, identify the page's owner function keys and the exact aggregate dependencies from the Function Backend & Database Mapping.
- Request only the active page's authorized business stream and required parents/children.
- Send pending commands for the relevant aggregate where ordering permits.
- Pull changes for that page's independent stream/checkpoint.
- Coalesce rapid changes and use bounded command/change batches.
- Do not let a page-specific checkpoint advance the general recovery checkpoint.
- When the page closes, stop its page-specific subscription; already committed outbox commands remain durable.
- A page refresh, server notification, reconnect or user request may wake the page stream.
- Do not recreate a fixed two-second global business poll. Any fallback refresh interval must be explicitly justified, configurable, limited to an active page and supported by measured hosting capacity.

### 8.4 Hourly general business recovery

- Run once per hour when the app is online and active.
- Also run when the app resumes or reconnects if the last successful general recovery is overdue.
- Cover the complete authorized branch recovery dataset, including closed pages and their dependencies.
- Use one independent branch-wide recovery cursor per installation and epoch.
- Fetch bounded, ordered pages and use snapshot recovery if the cursor is below the server retention floor.
- Apply each aggregate and its checkpoint atomically in SQLite.
- Send server checkpoint acknowledgement only after local commit.
- Use bounded backoff and jitter to prevent all devices reconnecting at the same moment.
- Do not run the hourly timer while the OS has suspended the app; perform overdue catch-up on resume.

### 8.5 Business dependencies and transaction ordering

A business action may span multiple tables. Example: a sale can involve pos_sales, pos_sale_lines, fin_payments, inv_stock_movements and related audit/settlement evidence.

The engine must:

- Use aggregate ownership and dependency definitions, not arbitrary table order.
- Preserve stable record and operation UIDs.
- Resolve local integer foreign keys to stable parent UIDs for transport.
- Include child additions, changes and explicit tombstones.
- Keep predecessor/successor command relationships for multiple offline edits to the same aggregate.
- Stop dependent commands when a predecessor conflicts.
- Never silently rewrite an already transmitted request hash or rebase a monetary command without review.

### 8.6 Conflict handling

| Situation | Required behavior |
|---|---|
| Network timeout / server unavailable | Keep command pending and retry with bounded exponential backoff and jitter |
| Duplicate request with same operation UID and same payload hash | Return the original durable receipt; do not apply twice |
| Same operation UID with a different payload hash | Reject as an identity/payload mismatch |
| Stale base revision | Return CONFLICT with expected/actual revision; preserve local proposal |
| Authorization or license denial | Do not retry as a network error; hold/reject according to policy and show a clear status |
| Missing/ambiguous parent | Preserve command and checkpoint; request prerequisite/snapshot or reject with stable reason |
| Financial, inventory, payroll or credit conflict | No automatic last-write-wins; require owner-approved reconciliation or compensating operation |
| Lost response after Hosting commit | Retry with the same operation UID/hash and retrieve the original receipt |

Posted invoices, payments, payroll and other immutable postings must be corrected through approved returns, reversals or compensating entries, not by overwriting historical facts.

---

## 9. Infrastructure Engine

Infrastructure Engine handles technical readiness and health information.

Responsibilities:

- Network connectivity state.
- API reachability, not merely operating-system Internet connectivity.
- Device heartbeat and last-seen state.
- App version, database schema version and API capability compatibility.
- Sync queue counts and oldest pending age.
- Last successful system sync, page sync and general recovery.
- Retry/backoff coordination and endpoint availability.
- Server maintenance and minimum-client compatibility signals.
- Sanitized diagnostic information for Admin.

It must not:

- Post sales or financial transactions.
- Decide business conflict outcomes.
- Own license or entitlement authority.
- Read arbitrary local tables.
- Treat queue/checkpoint tables as business data.

Heartbeat and command-inbox checks should be lightweight and bounded. Do not add another two-second poll. Where practical, reuse an existing authenticated heartbeat/health exchange to check for pending device commands.

---

## 10. Controlling Engine

Controlling Engine is the only application-level entry point for starting, stopping, waking or manually requesting the engines.

### 10.1 Responsibilities

- Start only after activation is valid and AppDatabase reports the database ready.
- Coordinate app foreground/background/resume lifecycle.
- Listen for post-commit outbox wake-up events.
- Receive connectivity changes.
- Dispatch active-page requests.
- Schedule System Sync and hourly general recovery.
- Receive manual header Sync requests.
- Coordinate device command-inbox checks.
- Prevent duplicate/in-flight overlapping cycles.
- Apply priority and bounded concurrency.
- Pause or resume appropriate work when the app backgrounds.
- Keep channel checkpoints independent.
- Report state to UI/Admin diagnostics without putting engine logic in app.dart.

### 10.2 Trigger matrix

| Trigger | System Sync | Business Transaction | Infrastructure | Device Data Access |
|---|---|---|---|---|
| First activation | Initial snapshot | No business replay until scope and capability are ready | Register/check device | Check pending commands after authorization |
| App startup | Immediate control check | Wake pending outbox and overdue recovery only | Connectivity/API/schema check | Check command inbox |
| Local business transaction committed | No | Immediate queue wake-up | Optional queue-health update | No |
| Active page opened | Only if control policy is stale | Active-page stream and dependencies | Ensure API readiness | No, unless an authorized command is pending |
| Internet reconnect | If stale/due | Pending queue and incremental catch-up | Health/compatibility check | Fetch pending commands |
| App resume | If hourly/lease check is due | Pending queue and overdue recovery | Health check | Fetch pending commands |
| Hourly timer | System metadata check | General branch recovery | Health/queue snapshot as needed | Command check may share the health request |
| Header Sync button | If selected | If selected | Check readiness | Only if selected/authorized |
| Migration required | Must wait | Must wait | Compatibility state | Must wait |
| App background | Pause normal timers safely | Stop active network cycles; retain durable queue | Minimal platform-safe state | Do not execute a new request unless platform lifecycle permits |

### 10.3 Serialization and performance

- One controller owns engine lifecycle.
- Prevent duplicate requests for the same channel/aggregate.
- Use a bounded concurrency limit; unrelated channels must not starve one another.
- Serialize conflicting writes to the same aggregate and SQLite writer.
- Network retries must not block local SQLite business transactions.
- Empty business queue means no repeated PUSH request.
- A lost wake-up is recovered by durable queue inspection on startup/resume/reconnect/hourly.
- All intervals and batch sizes must be configuration/capability controlled and measured, not scattered magic constants.

### 10.4 Header manual sync

The future header button must call Controlling Engine, never a Sync Engine directly.

The controller should accept an explicit request describing which channel(s) to run and why. The UI may show progress and last result, but must not decide table eligibility or bypass policy.

---

## 11. Migration Manager and AppDatabase coordination

The owner explicitly requires Migration Manager to own migration implementation while AppDatabase remains the database coordinator.

### 11.1 Migration Manager owns

- Schema version registry and ordered migration steps.
- Fresh database initialization sequence where migration-specific.
- Upgrade path from every supported prior schema version.
- Pre-migration checks.
- Backup/recovery policy.
- SQLCipher/integrity/foreign-key validation coordination.
- Post-migration schema and data validation.
- Migration failure state and safe startup decision.
- Compatibility checks between installed app, local schema and negotiated API capability.

### 11.2 AppDatabase owns

- The single SQLite/SQLCipher database connection.
- Database path and key-provider integration.
- Open, close and handle lifecycle.
- Transaction boundaries and database executor.
- CRUD and approved query access.
- Calling Migration Manager during database open/upgrade.
- Installing/reconciling approved database triggers.
- Reporting database-ready only after migration and validation succeed.

### 11.3 Required call direction

1. Application startup asks AppDatabase to open the activated database.
2. AppDatabase obtains/opens the database handle using the existing SQLCipher setup.
3. AppDatabase invokes Migration Manager with that database handle and old/new schema versions.
4. Migration Manager runs the ordered steps using the supplied handle. It does not open another database and does not call AppDatabase.open(), avoiding circular dependencies.
5. DatabaseTables remains the schema/DDL source and is called by the migration step when table creation/index/trigger definitions are needed.
6. Migration Manager validates the result and returns success/failure.
7. AppDatabase completes initialization and exposes the ready database.
8. Only then may Controlling Engine start sync and device command workers.

### 11.4 Update safety workflow

| Stage | Required checks |
|---|---|
| Preflight | Installed app version, supported source schema, target schema, SQLCipher availability, database open state, API compatibility |
| Quiesce | Controller stops new sync cycles; wait for in-flight database/network work; do not discard pending commands |
| Backup | Safe database backup/checkpoint under the existing encryption and key policy; record backup manifest |
| Integrity | SQLite integrity and foreign-key checks; validate required tables/columns/indexes |
| Migration | Execute ordered version steps; never DROP/CREATE as a shortcut for existing user data |
| Post-check | Target schema version, required columns/constraints, data/UID/queue preservation, foreign-key integrity |
| Resume | Reopen/validate database and resume controller only after a safe result |
| Failure | Preserve original data and backup; report the failed step; do not mark migration complete or silently reset the database |

The current schema is v7. Migration Manager must adopt the existing v1–v7 migration history; it must not rewrite the version history or require uninstall/reinstall.

Offline local migrations may proceed when the app/schema pair is compatible. A network outage alone must not block a safe local migration. If a server-required policy or API capability is unavailable, keep the affected online feature disabled while preserving local data.

---

## 12. On-demand Device Data Access — Hosting requests data from local SQLite

This is a separate and important requirement.

Some tables or records should not be continuously synchronized to Hosting. However, an authorized owner/Admin may occasionally need information that exists only on a particular device.

The system must support this without enabling automatic sync for that table.

### 12.1 Key rule

**Sync disabled does not mean remote read impossible.**

- A table may have sync_enabled = false.
- The same table may have remote_read_enabled = true for one or more approved query IDs.
- Hosting can request a specific query from a selected device.
- The device reads the allowed data from its own local SQLite database and returns the result.
- The result does not automatically become a permanent Hosting business record.
- The read must not change the local record, sync status, business revision, queue or sync checkpoint.

Both permissions are independent and default-deny.

### 12.2 Hosting cannot directly open an Android/Windows SQLite connection

A mobile or Windows device may be behind NAT, a firewall, mobile carrier networking or a private LAN. Hosting cannot safely assume it can open a new inbound connection to that device.

Therefore, use a device-initiated command channel:

1. An authorized user/Admin requests information through the API.
2. API validates the requester and creates a durable, expiring device-data request.
3. The request is addressed to the exact installation/device and verified tenant/branch.
4. The online device checks its authenticated command inbox through an outbound API request or an available push/long-lived connection.
5. The device receives the request, validates it and executes only the registered query ID.
6. The device returns a correlated result through an authenticated API response.
7. API stores the result temporarily and exposes request status/result to the authorized requester/Admin.

Use an outbound command-inbox check/heartbeat and bounded retry. Android push notification may be used as a wake-up hint if supported; the signed API command remains the source of truth. Windows uses the supported outbound command-check mechanism. Do not use a global two-second poll for this workflow.

If the device is offline, the request remains Pending until its expiry. The API must show Pending/Expired rather than pretending the data was retrieved.

### 12.3 Request lifecycle

| State | Meaning |
|---|---|
| CREATED | Authorized requester submitted a request |
| QUEUED | API stored it for the target device |
| DELIVERED | Target device received the command |
| RUNNING | Device is validating/executing the approved query |
| COMPLETED | API accepted the correlated result |
| REJECTED | Device or API denied the request by policy |
| FAILED | Execution/transport failed; retry only when policy permits |
| EXPIRED | Device did not complete it before expiry |
| CANCELLED | Authorized requester/operator cancelled it |

Every request has a unique request UID/correlation ID, target installation/device, tenant/branch, requester identity, purpose/reason, query ID, parameters, policy revision, created/expiry time and result status.

### 12.4 Query allowlist — never arbitrary SQL

The API must not send a raw SQL statement, table name or column expression for the device to execute.

Instead, register query definitions in the device's approved query catalog. Each query definition declares:

- Query ID and version.
- Owning service/module.
- Approved table(s) and selected columns.
- Parameter names and data types.
- Parameterized filters and allowed date/range limits.
- Mandatory tenant/branch/device scope.
- Maximum rows, response bytes and execution time.
- Data sensitivity and redaction rules.
- Required role/function permission and request purpose.
- Whether a second approval is required.
- Result expiry/retention.

The device resolves the query ID to code-owned SQL/query-builder logic. It uses bound parameters and a read-only database transaction. Unknown query IDs, unsupported versions, invalid parameters or excessive limits are rejected.

### 12.5 Authorization and privacy

Before executing a request, the device and API both validate:

- Authenticated requester and permitted Admin/support role.
- Request purpose and audit reason.
- Exact target device/installation.
- Verified tenant and active branch.
- Current device status and applicable license/policy.
- Query ID and policy version.
- Requested fields, sensitivity and row/byte/time limits.
- Request expiry and replay protection.

Never expose password hashes, credential references, access tokens, refresh tokens, license keys, private signing keys, wrapped SQLCipher keys, biometric data, PIN/QR secrets or OS device secrets.

HR/payroll, customer personal data, payment references and other sensitive records require their own explicit field-level permissions and redaction. A support/diagnostic role must not gain unrestricted access to business records.

The device must enforce the active branch locally. A request for another branch must be rejected; the device must never widen its local query scope because the API asked it to.

### 12.6 Response and Hosting retention

The device response should contain:

- Request UID and command UID.
- Device/installation and branch identity.
- Query ID and query version.
- Policy revision.
- Execution timestamp.
- Result schema/field names.
- Row count and whether the result was truncated.
- Approved result data or a stable error code.
- Integrity/correlation metadata.

The API verifies the response against the pending request and authenticated device. Store results in a short-lived request-result store/cache with a defined TTL by default. Retain the request/audit metadata according to policy. Do not copy the result into permanent business tables unless a separate, explicitly approved business workflow requires it.

### 12.7 Remote read must not become sync

A successful on-demand read must not:

- Insert an outbound event into syn_queue.
- Create a syn_replica_commands business command.
- Change last_updated, sync_status, row_version or deleted_at_ms.
- Advance page or general business checkpoints.
- Mark the record as synchronized.
- Modify the original business record.
- Turn on automatic sync for the table.

This is a read-only request/response capability.

### 12.8 Example use cases

- Request a particular device's local diagnostic summary without continuously uploading all device diagnostics.
- Request a specific, approved local report from a selected branch device.
- Retrieve a local-only record needed for a support investigation, subject to the appropriate role and redaction.
- Check a device-local setting or operational state only when an authorized Admin explicitly requests it.
- Request a specific branch-local data extract from the active device without making the whole source table part of automatic sync.

A device-specific query returns only that device's available local data. If multiple devices must be queried, create separate targeted requests and show partial/offline results per device. Do not silently combine data from different branches.

---

## 13. API architecture proposal

**Proposal only.** The API repository is not changed by this document task. Any later API implementation requires explicit approval for the designated API repository and branch: App_api.kallah.in / Publish.

The API should be organized conceptually into separate planes so a system metadata check does not compete with business transaction processing.

### 13.1 API planes

| API plane | Responsibilities |
|---|---|
| Activation and identity | Device activation, token validation/refresh, installation identity, tenant/branch binding and device status |
| System/control | License, plan, module/feature catalog, branch roster, notices, app compatibility and signed policy leases |
| Business replication | Capability negotiation, aggregate commands, receipts, change streams, checkpoints, snapshots and conflict responses |
| Device command/data access | Durable request queue, device command inbox, read-only local query result submission and requester status |
| Infrastructure/health | Heartbeat, API health, client/schema compatibility, maintenance and sanitized sync diagnostics |
| Admin-facing management | Authenticated policy/device/conflict/request services; Admin must not connect directly to local SQLite |

### 13.2 Existing contracts to preserve

Preserve the existing activation/status, token, secret-access/recovery, system-sync, app-update, operational read/bootstrap/policy and published legacy sync routes.

Do not change the meaning of existing v1 routes while old clients may still use them.

### 13.3 Proposed business replication contracts

These are proposed contracts based on the existing architecture document. Final route names and payloads must be reconciled against the API source before implementation.

- GET /api/v1/sync/v2/capabilities — supported schema ranges, domains, verbs, batch/byte limits, snapshot format and epoch.
- POST /api/v1/sync/v2/commands — bounded aggregate command batch with operation UID, installation sequence, aggregate UID, base revision, function key, policy revision, dependencies and child changes/tombstones.
- GET /api/v1/sync/v2/changes — ordered branch/stream changes after a cursor and epoch.
- POST /api/v1/sync/v2/checkpoints — acknowledge a monotonically advancing applied cursor for the authenticated installation and stream.
- GET /api/v1/sync/v2/snapshot — obtain a stable, signed and paginated branch snapshot when incremental recovery is no longer possible.

Per-command result statuses should include APPLIED, CONFLICT and REJECTED with stable reason codes. APPLIED is returned only after the Hosting transaction commits. Replays with the same operation UID and payload hash return the original receipt.

### 13.4 Proposed on-demand device data contracts

- POST /api/v1/device-data/requests — authorized requester creates a request for a selected device/query ID.
- GET /api/v1/devices/commands — authenticated device retrieves pending commands for its installation.
- POST /api/v1/devices/commands/{command_uid}/result — device submits the correlated query result or rejection.
- GET /api/v1/device-data/requests/{request_uid} — authorized requester checks status and retrieves the temporary result.

The final API design may reuse an existing heartbeat/command route if its semantics fit. Do not create duplicate endpoints before inspecting the current API route/service structure.

### 13.5 API security and transaction rules

- Derive tenant, branch, installation and device from the authenticated bearer/session and verified installation proof.
- Do not trust a client-supplied branch/device identifier without comparing it to the authenticated session.
- Reject contradictory request-body identifiers.
- Validate role, license, plan, module, submodule, canonical function key, requested verb and policy revision.
- Use idempotency keys and canonical payload hashes.
- Use transactional aggregate writes, revision audit and replica receipt/change insertion.
- Never insert v2 changes into the legacy v1 cursor stream unless a reviewed adapter preserves the old stream contract.
- Apply branch-qualified foreign keys and verify all parent references within the same tenant/branch.
- Rate-limit device command checks and remote query requests.
- Log request identity, decision, result status, timing and redacted metadata; do not log secrets or unrestricted business payloads.

---

## 14. Hosting MariaDB proposal

The supplied post-DDL export verifies 81 physical tables plus one view. The user reports that the approved CREATE and ALTER scripts were run without errors. This document does not request rerunning those scripts.

### 14.1 Reuse before adding tables

Before adding any Hosting table:

1. Inspect the current API schema and the 81-table export.
2. Identify whether an existing table already owns the same business or operational responsibility.
3. Reuse existing Hosting tables and canonical adapters where their semantics match.
4. Do not force unrelated data into an existing table merely to avoid a new table.
5. If a new table is genuinely required, document why reuse is unsuitable, its owner, PK/FK, retention, indexes, security and API relationship before seeking approval.

All new application-owned physical tables must follow the approved three-letter prefix rule. Candidate request/result storage names, if no suitable existing owner exists, are ops_device_data_requests and ops_device_data_results. These are names for review only, not approved DDL and not instructions to create them now.

### 14.2 Business replication transaction

For a v2 business command, Hosting should authenticate scope, lock the affected aggregate roots, verify base revisions and business invariants, apply the current aggregate and journal legs, append immutable revision audit, advance the dedicated branch sequence and insert the durable receipt/change record in one transaction.

Do not return APPLIED before commit. Do not make v2 events break the published v1 pull stream.

### 14.3 Device data request storage

The API must retain enough durable state to route, expire, deduplicate and audit a request. Large results should not be stored indefinitely in a general business table.

First inspect existing operations/command/replication tables and API service patterns. Reuse them only if the lifecycle and access controls genuinely match. Otherwise propose a separate request/result store with TTL and approved indexes. No schema change is authorized by this document.

### 14.4 Retention and recovery

- Keep active unresolved commands, durable receipts and required audit evidence.
- Compact change payloads only below safe acknowledged recovery watermarks.
- Page cursors do not replace the general recovery checkpoint.
- Use verified snapshots for long-offline or retired devices.
- Preserve pending local commands before a device replacement/restore.
- No automatic deletion of accounting, audit or unresolved business evidence.
- On-demand query results expire under their own TTL and do not become permanent business history by default.

---

## 15. Admin architecture proposal

**Proposal only.** No Admin repository or branch is changed here. Any later implementation requires explicit approval for App_Kallah_Admin / Dev_v01.

Admin should be the authorized operator interface to API services. It must not open or directly query a device's SQLite database.

### 15.1 Proposed Admin areas

| Admin area | Information and actions |
|---|---|
| Device & Installation Monitor | Device, installation, branch, assigned user, platform, app version, schema version, last seen, online/expired/revoked status |
| Sync Overview | System, active-page and general recovery status; last successful sync; pending/failed/conflict counts; queue age; current checkpoints |
| Table/Domain Policy | Classification, ownership, sync direction, channel, remote-read eligibility, sensitivity, dependencies and policy version |
| Device Data Requests | Select device, select approved query, provide purpose/filters, request data, view Pending/Delivered/Completed/Expired/Rejected and inspect authorized result |
| Conflict Review | Aggregate UID, expected/actual revision, local proposal, server state, dependent commands and approved resolution/compensation |
| Recovery & Snapshots | Device checkpoint, epoch, snapshot readiness, restore/retirement workflow and pending-command preservation |
| Migration & Compatibility | Minimum app version, supported database schema range, API capabilities, staged rollout, maintenance and blocked-client status |
| Audit & Security | Who requested data, who approved it, which device answered, which query/fields were returned, policy revision, result status and retention |

### 15.2 Admin policy safety

- Only authorized roles may change policy.
- Every policy update has a revision and audit record.
- Unknown tables, queries, fields and function keys remain denied.
- Enabling sync for a domain requires compatible API/client capability.
- Enabling remote read requires an approved query definition and sensitivity review.
- High-risk reads may require maker/checker approval.
- Admin must show when a device is offline and when a request has expired.
- Manual retry must reuse the same idempotency identity where it is the same operation.

---

## 16. Branch isolation and authorization

Branch isolation is a hard security boundary, not a UI filter.

### 16.1 POS device

- Active tenant and branch come from the verified activation/session and local system roster.
- All business queries use the active branch.
- Child rows without their own branch column must join through a branch-scoped parent.
- Cross-branch transfer messages expose only the counterparty reference and quantities addressed to this branch.
- Device-local remote queries must use the same active branch restriction.
- A UI-hidden module or row is not sufficient authorization; local services recheck effective role/function policy.

### 16.2 Hosting API

- Derive tenant, branch and device from authenticated server-side identity.
- Reject mismatched body scope.
- Resolve every parent/child reference inside the same branch.
- Verify actor assignment, device status, license, plan and function policy.
- Do not let a tenant-level supplier/staff relationship grant access to every branch.
- Cross-branch operations must use explicit owner-approved request/decision workflows.

### 16.3 Required negative tests

- Device A cannot push into branch B.
- Device A cannot pull branch B records.
- A forged branch UID in the request body is rejected.
- A parent UID from another branch cannot be attached to a local child.
- A remote query cannot override the local active branch.
- A revoked or unassigned device cannot execute queued commands.
- A device cannot submit a result for a request addressed to another installation.
- An unauthorized role cannot retrieve HR/payroll or sensitive customer data.

---

## 17. API and Admin implementation order

API and Admin work should not start by copying POS logic into those repositories. First settle the exact shared contract.

### API order

1. Inspect current Publish route/service/schema and record the existing v1 contracts.
2. Freeze the v1 behavior for already released clients.
3. Design capability negotiation and v2 request/response schemas.
4. Implement branch/device authentication and command receipts.
5. Implement aggregate command transaction and v2 change log/checkpoints.
6. Implement snapshot/recovery.
7. Implement the device command inbox and on-demand data request/result lifecycle.
8. Add rate limits, audit, TTL, monitoring and compatibility behavior.
9. Run API tests and staging integration with a test POS client.
10. Enable one pilot domain/branch only after end-to-end acceptance.

### Admin order

1. Inspect existing Admin Dev_v01 patterns and existing device/license/permission screens.
2. Reuse the existing Admin API client and authorization flow.
3. Add read-only device/sync status.
4. Add conflict and recovery views.
5. Add approved table/query policy controls with versioning.
6. Add on-demand device data request UI and status/result view.
7. Add migration/client compatibility rollout controls.
8. Verify role restrictions and audit.

No API or Admin code, branch or deployment is changed by this POS documentation commit.

---

## 18. Implementation phases

Implementation should proceed one phase at a time. Each phase must have its own exact file proposal, purpose, dependencies, risks and verification plan before code changes.

| Phase | Work | Completion gate |
|---|---|---|
| 0. Baseline freeze | Recheck POS v1.0.1 source, schema v7, Hosting export, current API v1 contract and existing tests | Exact current behavior and blockers documented; no assumption based on table count |
| 1. Policy matrix | Declare all 60 tables as System, Business, Infrastructure or Local Audit; add sync and remote-read dimensions, ownership, direction, scope and dependencies | 60/60 tables classified; all mixed-purpose row policies declared; default deny verified |
| 2. Folder and ownership refactor | Move existing SystemSync/SyncEngine into approved folders; create only approved engine/controller/manager paths; update imports | One implementation per engine; no stale duplicate workers; Android/Windows imports compile |
| 3. Migration Manager | Move migration implementation ownership out of AppDatabase; keep AppDatabase as connection/transaction coordinator | Fresh install and all supported upgrades preserve data, keys, queue and FKs |
| 4. Controlling Engine | Centralize startup, resume, reconnect, post-commit wake-up, page trigger, hourly timer and manual request | app.dart calls controller only; duplicate/in-flight requests prevented |
| 5. System Sync hardening | Reuse existing SystemSync; enforce policy snapshot validation, atomic apply, lease checks and no business echo | Existing activation/catalog/roster/plan/notice/update behavior remains green |
| 6. Infrastructure Engine | Connectivity/API compatibility, heartbeat, queue health, device diagnostics and bounded retry | No noisy polling; health and compatibility status observable |
| 7. Business Transaction Engine | Resolve API v1 mismatch; implement versioned aggregate commands, active-page stream, hourly general recovery, receipts and independent checkpoints | End-to-end test passes for one approved domain with replay, dependency and branch tests |
| 8. On-demand Device Data Access | Query catalog, request queue, device command delivery, read-only local executor and temporary result store | Sync-disabled but remote-read-approved query returns only authorized local data; no business mutation/queue event |
| 9. API production services | Implement v2 replication, device command inbox, request/result, audit, rate limit, recovery and compatibility | API tests and staging integration pass |
| 10. Admin controls | Device/sync dashboard, policy versioning, conflict/recovery and on-demand data request UI | Role-gated Admin workflows pass against staging API |
| 11. Full verification | Android and Windows SQLCipher, migrations, offline/online, branch isolation, conflict, restore, performance and security | All acceptance criteria below pass; no unresolved critical issue |
| 12. Pilot and rollout | One tenant/branch/domain, monitor, reconcile and gradually enable | Verified operational evidence and rollback path before wider enablement |

---

## 19. Performance and reliability targets

These are design targets to validate, not claims that current code already meets them.

- Local business save and UI refresh should not wait for network; target normal local commit and refresh below one second.
- No fixed two-second global business polling.
- No repeated PUSH request when the durable queue is empty.
- One bounded command-inbox/heartbeat mechanism; no extra high-frequency worker for remote reads.
- Bounded push/pull batch sizes and response bytes, negotiated by API capabilities.
- Bounded concurrency and retry with exponential backoff/jitter.
- Active-page sync should fetch only its required aggregates and dependencies.
- Hourly recovery should be incremental and paginated, not a full-table reload on every run.
- Large initial recovery should use a verified snapshot and subsequent incremental changes.
- A slow system/control request must not block local financial transactions or starve business recovery.
- Device data query must have row, byte and execution-time limits.
- Diagnostics must not upload full databases or unrestricted personal/business records.

Measure API calls per active device, empty-queue calls, queue age, push/pull batch size, sync duration, retry count, conflict rate, result size and local transaction latency during staging.

---

## 20. Verification and acceptance checklist

### Database and migration

- [ ] Fresh install creates schema v7 correctly.
- [ ] Every supported older schema upgrades in order.
- [ ] Existing business rows and stable UIDs survive.
- [ ] Existing pending queue and command records survive.
- [ ] SQLCipher key and application identity are not reset.
- [ ] Integrity check passes and foreign-key violations are zero.
- [ ] Migration failure does not silently reset or delete the database.
- [ ] AppDatabase remains the only connection owner.
- [ ] Migration Manager does not create a second database handle.

### Table policy

- [ ] All 60 tables have one classification.
- [ ] All 60 tables have explicit sync and remote-read defaults.
- [ ] No infrastructure table enters the business queue.
- [ ] Local audit is not generically row-synchronized.
- [ ] Hosting-owned control data cannot be client-PUSHed.
- [ ] app_settings row/key-level rules separate shared control values from local preferences.
- [ ] Every enabled business table has an owner, direction, dependency and conflict policy.
- [ ] Every remote-readable table has at least one explicit query ID and field-level policy.

### System and infrastructure

- [ ] Startup, hourly, reconnect, resume and manual System Sync work.
- [ ] Partial/invalid control response does not grant access.
- [ ] System data does not echo into business PUSH.
- [ ] Device heartbeat and compatibility checks are authenticated and bounded.
- [ ] No unnecessary high-frequency polling remains.

### Business replication

- [ ] Local save works offline and refreshes from SQLite.
- [ ] A committed outbox event wakes the engine immediately.
- [ ] Empty queue does not cause repeated PUSH requests.
- [ ] Active-page dependencies are complete and branch scoped.
- [ ] Hourly recovery catches closed-page changes.
- [ ] Page and general checkpoints are independent.
- [ ] Apply and checkpoint are atomic.
- [ ] Duplicate command replay is idempotent.
- [ ] Conflicting financial/inventory/HR operations are not silently overwritten.
- [ ] API v1 mismatch is resolved through a tested compatible contract before enablement.

### On-demand device data

- [ ] Hosting can queue a request for one exact device.
- [ ] An online device receives the request through its authenticated outbound command channel.
- [ ] An offline device leaves the request pending and it expires correctly.
- [ ] Unknown query IDs and raw SQL are rejected.
- [ ] Query parameters are bound, and row/byte/time limits are enforced.
- [ ] Active tenant/branch scope is enforced on the device.
- [ ] Sensitive columns are denied/redacted without explicit permission.
- [ ] Result is correlated to the exact request and authenticated device.
- [ ] Result is temporary by default and has a defined TTL.
- [ ] A successful remote read does not change the source row, sync flags, revision, queue or checkpoints.
- [ ] A sync-disabled but remote-read-approved table can be read only through its approved query.
- [ ] A table with no remote-read policy remains inaccessible.

### Admin and security

- [ ] Admin cannot bypass API authorization or query a device directly.
- [ ] Policy changes are versioned and audited.
- [ ] Sensitive data requests require the appropriate permission/approval.
- [ ] Revoked/unassigned devices cannot execute commands or return accepted results.
- [ ] Cross-branch push, pull, query and result submission tests are rejected.
- [ ] Audit and diagnostic data are redacted.

### Platform

- [ ] Android SQLCipher open/migration and sync tests pass.
- [ ] Windows SQLCipher open/migration and sync tests pass.
- [ ] Background/resume behavior is verified separately on Android and Windows.
- [ ] Offline, reconnect, app termination and restart recovery tests pass.
- [ ] Performance measurements are recorded on representative devices.

---

## 21. Explicit non-goals and safeguards

This architecture does not authorize:

- Replacing SQLite with document/JSON storage for business transactions.
- Removing the existing SQLCipher database or changing its key policy without a separate proposal.
- Dropping or recreating existing user tables as a migration shortcut.
- Sending all 60 tables to Hosting.
- Treating every business table as generic row-level replication.
- Sending all device data to Hosting continuously.
- Executing arbitrary SQL supplied by Hosting/Admin.
- Exposing credentials, secrets, biometric material or unrestricted HR/customer data.
- Allowing a device to query another branch.
- Allowing API/Admin code to directly open a device database.
- Modifying API/Admin repositories or branches in this documentation task.
- Executing SQL against live Hosting.
- Starting UI implementation before the backend contracts and test gates are accepted.

---

## 22. Final decisions recorded for the next implementation approval

1. Use three independent sync engines: System Sync, Business Transaction and Infrastructure.
2. Use one Controlling Engine as the application-level orchestration entry point.
3. Use one Migration Manager for migration ownership; AppDatabase remains the database connection, transaction and migration coordinator.
4. Replace the fixed global two-second business poll with post-commit queue wake-up, active-page triggers, reconnect/resume catch-up and hourly general recovery. Do not call the API repeatedly while the queue is empty.
5. Declare an explicit policy for all 60 SQLite tables.
6. Keep System/Business/Infrastructure/Local Audit ownership distinct.
7. Keep automatic sync eligibility separate from remote-read eligibility.
8. Support Hosting-initiated, authenticated, read-only, allowlisted requests against a selected device's local SQLite database.
9. Deliver remote device requests through a device-initiated authenticated command inbox; offline requests remain pending and expire.
10. Preserve existing v1 API behavior and resolve the observed POS/API contract mismatch before enabling business replication.
11. Keep API and Admin work as proposals until separately approved.
12. Keep all POS implementation work within mani-baskar/App_Kallah_POS / v1.0.1 and follow the exact-path approval rule.

## 23. Source documents and evidence

- .ai/AGENT_RULES.md — strict repository, folder, approval, reuse and commit rules.
- .ai/PROJECT_CONTEXT.md — current project history and implementation checkpoints.
- .ai/Database Sync & Control Architecture.md — SQLite v7 ownership classification, local-to-host mapping, API v1 mismatch, v2 replication proposal, conflict/recovery and migration evidence.
- .ai/Function Backend & Database Mapping.md — 460 owner function keys, 105 visibility keys, module data bindings and transaction modes.
- docs/FOLDER_STRUCTURE_TAMIL.md — approved current direct 15-module folder layout.
- lib/core/database/app_database.dart — current database connection, migration callbacks, queue and apply behavior.
- lib/core/database/database_tables.dart — current schema definitions, table specifications and sync capture trigger declarations.
- lib/core/common/sync_engine.dart — current global business push/pull worker.
- lib/core/system_sync/system_sync.dart — current SystemSync implementation.
- lib/app.dart — current app lifecycle and direct worker wiring.
- User-supplied post-DDL Hosting export — 81 physical tables plus one view; schema only, no business row data.

**Implementation status:** Not started by this document. No API/Admin repository, Hosting database, Dart source, existing folder or existing file was changed.
