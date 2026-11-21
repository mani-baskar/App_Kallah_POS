# KALLAH POS — Assets & Maintenance Module Functional Expectation

> **Repository:** `mani-baskar/App_Kallah_POS` · **Branch:** `v1.0.1`  
> **Document path:** `lib/features/assets/Functional Expectation.md`  
> **Research date:** 21 November 2026  
> **Scope:** Documentation and canonical feature-ownership reference only. This document does not authorize UI, Dart source, local/hosting database, API, system catalog, other-file or folder changes.

## A. Module Overview

**Module name:** Assets & Maintenance. **Verified existing module ID and canonical namespace:** `assets`. **Verified module folder:** `lib/features/assets/`. **Module visibility:** local activated `modules` configuration (`app_modules` in existing code), where 0 = hidden and 1 = visible. The bundled `lib/core/database/Data Inject/Modules/Assets & Maintenance.json` declares `id: "assets"`, title `Assets & Maintenance`, menu group `BUSINESS MANAGEMENT`, icon `handyman`, order 13 and `status: "enable"`. Bundled JSON is seed/preview metadata, **not** proof of local effective permission.

**Purpose:** Register and account for the physical lifecycle of durable store assets—grinders, refrigerators, ovens, AC units, computers, printers, furniture and other non-resale equipment—along with condition, custody, preventive/corrective maintenance, warranty/AMC, repair cost evidence, retirement and operational reminders. Prevent duplicated inventory, purchasing, expense, payment, employee, supplier, branch and reporting functions.

**Short description:** A simple, offline-first, Flutter/Dart module for Android and Windows, operating exclusively on the **single activated and authorized branch**. It must use existing shared UI/provider/local SQLCipher services when implementation is later approved, not create a second local database or additional service architecture by default.

**Total planned submodules:** **7**. **Implemented Assets-specific submodules:** **0**. **Planned Assets-owned functional entries:** **100**. **Cross-module dependency entries:** **33**. **Unresolved/Needs Verification items:** **20**.

**Verified implementation boundary (Implemented shared platform, not Assets business functionality):** The target branch contains `lib/features/assets/.gitkeep`; direct checks for the module's expected page/service file names and this expectation document found no Assets-specific implementation. `lib/app.dart` resolves the selected `assets` module through the generic `Module screen placeholder · functionality later` branch, while other implemented modules have explicit page routes. The activated local navigation is supplied through `AppDataProvider.read('modules')`; `AppDataProvider.read('features')` and `AppDatabase.readSystemFeatures()` exist. No Assets-specific tab, work-order flow, registration UI, runtime function gate or tested role access has been verified. The shared shell, module discovery and SQLite infrastructure are not counted as implemented Assets functions.

**Submodule inventory (fixed proposal order; Overview first):**

| # | Submodule | Proposed submodule visibility key | Displayed information | Assets-specific status |
| --- | --- | --- | --- | --- |
| 1 | Overview | `assets.overview` | Active branch label; total registered assets; working/under-repair/out-of-service counts; assigned asset count; maintenance due; expiring warranty/AMC; recent events; cost preview; owner-module shortcuts. | Proposed (no Assets-owned UI verified) |
| 2 | Asset Register | `assets.asset_register` | Asset cards; name/type; unique asset tag and serial/model; condition; installation/location; purchase reference; custodian; warranty badge; supporting media; QR code. | Proposed (no Assets-owned UI verified) |
| 3 | Maintenance | `assets.maintenance` | Fault queue; planned/overdue service; repair work orders; priority; technician/provider; parts evidence; labor and service charges; downtime; service timeline. | Proposed (no Assets-owned UI verified) |
| 4 | Asset Assignment | `assets.asset_assignment` | Current custodian; assigned/unassigned equipment; checkout/return history; asset condition checklist; within-branch location; transfer request and clearance status. | Proposed (no Assets-owned UI verified) |
| 5 | Warranty & AMC | `assets.warranty_amc` | Coverage dates and terms; coverage provider; warranty/AMC status; contract evidence; included services; claim history; expiry and renewal reminders. | Proposed (no Assets-owned UI verified) |
| 6 | Asset Lifecycle | `assets.asset_lifecycle` | Current condition; age/useful life; lifetime repair spend; total cost of ownership; repair-versus-replace guidance; proposed depreciation; disposition history. | Proposed (no Assets-owned UI verified) |
| 7 | Reports & Alerts | `assets.reports_alerts` | Service due/overdue queue; expiring warranties and AMC; out-of-service warnings; repeat failure/cost exceptions; alert acknowledgement; report drill-down. | Proposed (no Assets-owned UI verified) |

### Visibility, authorization and common architectural contract

1. The existing device-activated local SQLite module configuration is authoritative after activation. A module value of `0` hides Assets from every navigation entry, shortcut, menu and deep link; `1` makes it eligible for further checks, not automatically accessible.
2. The intended local `features` configuration provides submodule keys such as `assets.maintenance` and function keys such as `assets.maintenance.create_work_order`. A `0` at either level must hide/disable **all** associated buttons, menus, options, cards, charts, actions and entry points. No rendering, service call or imported intent can bypass effective role, plan, device, branch or per-function authorization. Unauthorized direct invocation must fail safely, optionally explaining a plan upgrade or access restriction. No unsupported feature is claimed implemented.
3. Every asset read, edit, summary, service event, cost source and alert must use the active `branch_id` resolved from authorized local device/activation identity. The app must not browse, query, sync into this branch view, report on, or infer another branch's assets, staff, finances or repairs. Cross-branch transfers are **Future Integration** only, requiring separately approved coordination and locally authorized handoffs.
4. All business decisions and writes are local-first via the existing approved SQLite/provider architecture, including durable local audit and eventual queued sync. Hosting may be used only for backup, synchronization and centrally managed configuration distribution, never as a mandatory real-time dependency for offline maintenance operations. Preserve separate system metadata sync versus business transaction sync.
5. Each business capability has exactly one owner and one canonical dot-separated lowercase snake_case key. An Assets overview or another module may display owner-produced data without cloning computations or posting side effects. A financial cost displayed in Assets, Expenses, Dashboard and Reports must retain its unique original source and recognized owner.
6. Distinguish capital acquisition, repair/service evidence, recognized operating cost, payable obligation and confirmed cash payout; never equate one with another. Inventory alone posts quantity changes; Employee owns staff lifecycle and payroll; Reports owns long-form analytics/export; Dashboard owns compact high-level KPI assembly.
7. Access and privacy requirements apply on both Android and Windows; use existing shared themes, tab navigation and provider contracts only after later implementation approval. Time-dependent maintenance/coverage behavior should use a consistent local IST business-date policy and preserve event timestamps without silently changing historical evidence.

## B. Submodule Functional Tables

### 1. Overview

**Purpose:** Provide a permission-safe, current-branch operational snapshot of owned equipment and maintenance attention items, not a general financial or multi-branch dashboard.  
**Displayed items:** Active branch label; total registered assets; working/under-repair/out-of-service counts; assigned asset count; maintenance due; expiring warranty/AMC; recent events; cost preview; owner-module shortcuts.  
**Submodule visibility key:** `assets.overview` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Overview workspace | Open the asset operational overview with local loading, empty, and error states. | `assets.overview.open` | Assets & Maintenance / Overview | Assets; Dashboard | Authorized active branch and asset-local summaries → read-only overview. | Proposed |
| Branch asset health | Expose working, attention-required and unavailable equipment health only for the activated branch; reuse this exact key in Branches. | `assets.overview.branch_asset_health` | Assets & Maintenance / Overview | Assets; Branches; Dashboard | Local asset condition and service status → authorized branch health summary. | Proposed |
| Registered asset total | Count registered equipment and distinguish active assets from disposed or retired records. | `assets.overview.asset_count` | Assets & Maintenance / Overview | Assets; Dashboard | Current-branch asset register and lifecycle flags → summary count. | Proposed |
| Condition status cards | Display working, under repair, out of service, missing and retired counts without changing status. | `assets.overview.condition_status_cards` | Assets & Maintenance / Overview | Assets; Reports & Analytics | Asset Register/Lifecycle conditions → status breakdown. | Proposed |
| Assigned asset count | Show current active custodian assignments without exposing another branch's employee records. | `assets.overview.assigned_asset_count` | Assets & Maintenance / Overview | Assets; Employees | Asset Assignment owner references → current-branch count. | Proposed |
| Maintenance due summary | Show overdue and upcoming service counts derived from Maintenance-owned schedules. | `assets.overview.maintenance_due_summary` | Assets & Maintenance / Overview | Assets; Dashboard | Maintenance scheduling/due queue → number and permitted link. | Proposed |
| Warranty and AMC alert summary | Show approaching expiry or renewal counts, including expired states. | `assets.overview.coverage_due_summary` | Assets & Maintenance / Overview | Assets; Dashboard | Warranty & AMC validity → branch-local summary. | Proposed |
| Unavailability summary | Show the number of currently unavailable assets and their verified downtime state. | `assets.overview.unavailable_asset_summary` | Assets & Maintenance / Overview | Assets; Orders & Tables | Maintenance downtime and lifecycle condition → operational tile. | Proposed |
| Recent asset events | Display recent creation, movement, service, claim and disposal events without duplicating owner history. | `assets.overview.recent_activity` | Assets & Maintenance / Overview | Assets | Owner-submodule event references → date-sorted short list. | Proposed |
| Lifecycle cost preview | Show a read-only preview sourced from `assets.asset_lifecycle.total_ownership_cost`, not a second cost calculator. | `assets.overview.lifecycle_cost_preview` | Assets & Maintenance / Overview | Assets; Dashboard | Lifecycle total ownership cost → masked/authorized overview card. | Proposed |
| Submodule quick links | Open only accessible Asset Register, Maintenance, Assignment, Warranty, Lifecycle and Alerts destinations. | `assets.overview.quick_navigation` | Assets & Maintenance / Overview | All Assets submodules | Local policy and authorized selected tab → owner workspace. | Proposed |
| Permission-filtered overview | Hide every prohibited card, action, count and navigation affordance; enforce authorization again on data access. | `assets.overview.permission_filtered_overview` | Assets & Maintenance / Overview | Assets; Administration | Effective module/submodule/function/role/plan/device/branch decisions → filtered view. | Proposed |

### 2. Asset Register

**Purpose:** Maintain canonical physical equipment identity and evidence for capital and durable business assets; exclude stock-for-resale and consumables owned by Inventory.  
**Displayed items:** Asset cards; name/type; unique asset tag and serial/model; condition; installation/location; purchase reference; custodian; warranty badge; supporting media; QR code.  
**Submodule visibility key:** `assets.asset_register` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Asset directory | List permitted equipment using branch-scoped pagination/empty states, preserving retired history. | `assets.asset_register.list_assets` | Assets & Maintenance / Asset Register | Assets; Administration | Local active-branch asset master → directory. | Proposed |
| Search assets | Search by asset tag, name, model, serial and QR text without accessing unpermitted branches. | `assets.asset_register.search_assets` | Assets & Maintenance / Asset Register | Assets; Maintenance | Entered local search → allowed asset matches. | Proposed |
| Filter and sort | Filter by category, location, condition, service need and assignment; sort by name or date. | `assets.asset_register.filter_sort` | Assets & Maintenance / Asset Register | Assets; Reports & Analytics | Register conditions and user selection → local ordered results. | Proposed |
| Register asset | Create an authorized durable equipment record with required identity, category, acquisition source and initial condition. | `assets.asset_register.register_asset` | Assets & Maintenance / Asset Register | Assets; Purchase; Administration | Validated equipment form and optional Purchase document reference → one asset identity. | Proposed |
| Edit asset metadata | Change allowed descriptive values with traceable actor/time while preserving stable identity and linked history. | `assets.asset_register.edit_asset` | Assets & Maintenance / Asset Register | Assets; Maintenance | Validated authorized edit → asset-specific history. | Proposed |
| Asset detail page | Display non-financial details, status, custodian, service schedule, warranty and authorized reference links. | `assets.asset_register.asset_details` | Assets & Maintenance / Asset Register | All Assets submodules; Employees | Asset identity + existing owner-module summaries → detail screen. | Proposed |
| Unique tag and serial check | Reject duplicate internal asset tags; flag serial conflicts for approval rather than silently merging equipment. | `assets.asset_register.identity_duplicate_guard` | Assets & Maintenance / Asset Register | Assets; Administration | Local active-branch lookup → validation/error before save. | Proposed |
| Asset category and type | Classify fridge, AC, grinder, oven, computer, printer, furnishings and other durable items separately from saleable stock. | `assets.asset_register.classify_asset` | Assets & Maintenance / Asset Register | Assets; Inventory | Business classification → register category without Inventory product mutation. | Proposed |
| Location and installation details | Record verified physical location within the authorized branch and installation/use information. | `assets.asset_register.installation_location` | Assets & Maintenance / Asset Register | Assets; Branches | Current branch and permitted in-branch location → register location reference. | Proposed |
| Purchase document reference | Link a Purchase-owned acquisition source or approved legacy purchase evidence; never create Purchase orders here. | `assets.asset_register.purchase_reference` | Assets & Maintenance / Asset Register | Assets; Purchase; Expenses | Purchase source identity/receipt and acquisition amount → read-only linked origin. | Proposed |
| Supplier and service provider reference | Select an eligible Supplier-owned party or record an explicitly approved independent technician label; never duplicate supplier master edits. | `assets.asset_register.supplier_reference` | Assets & Maintenance / Asset Register | Assets; Suppliers; Maintenance | Supplier canonical identity → equipment/vendor association. | Proposed |
| Attach asset evidence | Associate approved photo, invoice, manual and safety evidence with controlled local access and retention. | `assets.asset_register.evidence_attachments` | Assets & Maintenance / Asset Register | Assets; Warranty & AMC | User-selected protected local evidence → asset reference. | Future |
| Create asset QR label | Generate a stable, non-sensitive asset tag/QR label for printing or sharing; it must not embed a license or secret. | `assets.asset_register.qr_label` | Assets & Maintenance / Asset Register | Assets; Administration | Canonical asset identity → readable label/QR content. | Proposed |
| QR scan lookup | Use an approved Android/Windows scanner adapter to resolve an authorized asset; manual code entry remains available. | `assets.asset_register.qr_scan_lookup` | Assets & Maintenance / Asset Register | Assets; Maintenance | Device scanner/manual code → authorized lookup → asset detail. | Future |
| Asset history timeline | Show registration, edits and owner-linked service, handover, incident and lifecycle events without second ledgers. | `assets.asset_register.asset_history` | Assets & Maintenance / Asset Register | Assets; Reports & Analytics | Referenced canonical events → current-branch audit timeline. | Proposed |
| Register export handoff | Request a detailed, permission-filtered asset export from Reports or Administration rather than building another exporter. | `assets.asset_register.export_handoff` | Assets & Maintenance / Asset Register | Reports & Analytics; Administration | Asset filters and role approval → existing/future canonical export owner. | Future |

### 3. Maintenance

**Purpose:** Own equipment fault, work order, service completion, preventive schedule, downtime and maintenance-source evidence, while delegating money and inventory movements to their owners.  
**Displayed items:** Fault queue; planned/overdue service; repair work orders; priority; technician/provider; parts evidence; labor and service charges; downtime; service timeline.  
**Submodule visibility key:** `assets.maintenance` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Maintenance workspace | Show local open, scheduled, overdue, in-progress and recently completed service jobs. | `assets.maintenance.open` | Assets & Maintenance / Maintenance | Assets; Dashboard | Current-branch work orders and schedules → work queue. | Proposed |
| Report fault | Record observed equipment failure, description, severity and reporter with a link to its canonical asset. | `assets.maintenance.report_fault` | Assets & Maintenance / Maintenance | Assets; Employees; Orders & Tables | Authorized actor + selected asset + incident evidence → local fault. | Proposed |
| Create repair work order | Create one traceable planned or corrective maintenance job linked to an asset and optional fault. | `assets.maintenance.create_work_order` | Assets & Maintenance / Maintenance | Assets; Suppliers | Maintenance request → validated branch-scoped job. | Proposed |
| Service priority | Classify safety-critical, urgent and routine work and surface the correct attention order. | `assets.maintenance.service_priority` | Assets & Maintenance / Maintenance | Assets; Dashboard | Fault risk and manual approval → queued priority. | Proposed |
| Assign technician | Assign a branch-eligible employee or linked external service provider without modifying Employee/Supplier masters. | `assets.maintenance.assign_technician` | Assets & Maintenance / Maintenance | Assets; Employees; Suppliers | Verified local roster or supplier reference → service responsibility. | Proposed |
| Work-order state transitions | Move an authorized job through requested, approved, scheduled, in progress, paused, completed or cancelled, preserving audit. | `assets.maintenance.work_order_status` | Assets & Maintenance / Maintenance | Assets; Reports & Analytics | Actor authorization and prior state → validated local transition. | Proposed |
| Preventive maintenance plan | Set approved service frequency and rules based on calendar or measured usage where supported. | `assets.maintenance.preventive_plan` | Assets & Maintenance / Maintenance | Assets; Dashboard | Asset model/manual and manager policy → local preventive schedule. | Proposed |
| Generate scheduled work | Create a deduplicated due service job from an approved preventive plan; never generate duplicate jobs after restart. | `assets.maintenance.scheduled_work_generation` | Assets & Maintenance / Maintenance | Assets; Reports & Analytics | Preventive plan + local due date + job existence check → pending job. | Future |
| Next service date | Calculate/display next due date from actual completion and approved frequency, with timezone and missed-service logic. | `assets.maintenance.next_service_due` | Assets & Maintenance / Maintenance | Assets; Dashboard | Service plan and completion event → next due indicator. | Proposed |
| Record service details | Capture labor performed, diagnosis, technician notes, tested result and service completion evidence. | `assets.maintenance.service_log` | Assets & Maintenance / Maintenance | Assets; Suppliers | Authorized completed work → maintenance history linked to asset. | Proposed |
| Record parts requirements | List required/used spare-part identities without creating/editing Inventory product or balance. | `assets.maintenance.spare_parts_reference` | Assets & Maintenance / Maintenance | Assets; Inventory; Purchase | Inventory-owned item lookup and local work job → service parts specification. | Proposed |
| Request stock movement for parts | Invoke an approved Inventory-owned stock posting contract exactly once when spare parts are consumed. | `assets.maintenance.parts_inventory_handoff` | Assets & Maintenance / Maintenance | Inventory; Purchase; Assets | Service part-use authorization → Inventory ledger owner → accepted movement reference. | Future |
| Capture maintenance charge evidence | Record technician labor, parts invoice and approved charge evidence as maintenance-source costs; do not recognize an expense or pay cash here. | `assets.maintenance.maintenance_charge_source` | Assets & Maintenance / Maintenance | Assets; Expenses; Cash Handling | Service bill and charge breakdown → owner-linked cost source; Expenses decides recognition. | Proposed |
| Expense recognition handoff | Submit eligible finalized service charge source to `expenses.expense_entry.source_cost_link`; no second expense record. | `assets.maintenance.expense_source_handoff` | Assets & Maintenance / Maintenance | Expenses; Reports & Analytics | Approved service cost and source identity → future Expenses cross-owner recognition. | Future |
| Downtime tracking | Record actual unavailable start/end and calculate elapsed downtime without treating service status as proof of complete outage. | `assets.maintenance.downtime_tracking` | Assets & Maintenance / Maintenance | Assets; Orders & Tables; Reports & Analytics | Fault/return-to-service confirmations → measured unavailable interval. | Proposed |
| Service completion inspection | Require authorized condition/test verification before a critical asset returns to available status. | `assets.maintenance.completion_inspection` | Assets & Maintenance / Maintenance | Assets; Employees | Inspection results and actor → asset condition and work-order closure. | Proposed |
| Repeat-fault detection | Flag repeated faults and recurring repair spend for review without automatically replacing equipment. | `assets.maintenance.repeat_fault_review` | Assets & Maintenance / Maintenance | Assets; Lifecycle; Reports & Analytics | Asset-linked fault/service history → repeat incident indicator. | Future |
| Maintenance service history | View chronological corrective/preventive actions with linked parts, provider, cost source and downtime, filtered locally. | `assets.maintenance.service_history` | Assets & Maintenance / Maintenance | Assets; Warranty & AMC; Reports & Analytics | Canonical work-order events → immutable/annotated service timeline. | Proposed |

### 4. Asset Assignment

**Purpose:** Track physical custody, same-branch location and return evidence; link Employee offboarding to authoritative asset clearance without editing staff master data.  
**Displayed items:** Current custodian; assigned/unassigned equipment; checkout/return history; asset condition checklist; within-branch location; transfer request and clearance status.  
**Submodule visibility key:** `assets.asset_assignment` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Assignment workspace | Show available, assigned, pending-return and missing assets for the authorized branch. | `assets.asset_assignment.open` | Assets & Maintenance / Asset Assignment | Assets; Employees | Asset status and valid employee references → custody queue. | Proposed |
| Assign asset to staff | Assign an eligible registered asset to an authorized current-branch employee after availability/conflict checks. | `assets.asset_assignment.assign_custodian` | Assets & Maintenance / Asset Assignment | Employees; Assets | Branch-eligible employee lookup + asset → one current custody assignment. | Proposed |
| Assignment handover | Record issue date, asset condition, accessories and custodian acknowledgement; never edit Employee attendance/payroll. | `assets.asset_assignment.handover_acknowledgement` | Assets & Maintenance / Asset Assignment | Employees; Assets | Asset and actor confirmation → dated custody evidence. | Proposed |
| Current custodian view | Show current holder and permissible role-safe contact summary, excluding other branches and sensitive staff fields. | `assets.asset_assignment.custodian_status` | Assets & Maintenance / Asset Assignment | Assets; Employees | Asset custody reference + Employee-owned roster → authorized display. | Proposed |
| Return asset | Accept a returned device/equipment item with custodian confirmation and final condition, updating custody once. | `assets.asset_assignment.return_asset` | Assets & Maintenance / Asset Assignment | Assets; Employees | Open custody and return checklist → closed custody evidence. | Proposed |
| Return condition inspection | Document damage, missing accessory or fault and hand off a fault to Maintenance, not Cash payroll deductions. | `assets.asset_assignment.return_condition_check` | Assets & Maintenance / Asset Assignment | Assets; Maintenance; Employees | Return evidence → condition decision and optional Maintenance fault. | Proposed |
| Within-branch relocation | Record an approved change of room, counter or work area without cross-branch master imports. | `assets.asset_assignment.relocate_within_branch` | Assets & Maintenance / Asset Assignment | Assets; Branches | Current branch location and authorization → updated asset location history. | Proposed |
| Movement chronology | Present assignment, returns and location movement in time order with actor and supporting acknowledgement. | `assets.asset_assignment.assignment_history` | Assets & Maintenance / Asset Assignment | Assets; Reports & Analytics | Custody and location events → read-only history. | Proposed |
| Missing or lost asset case | Mark a suspected loss for manager review, retaining custody evidence until investigation is settled. | `assets.asset_assignment.missing_asset_case` | Assets & Maintenance / Asset Assignment | Assets; Employees; Lifecycle | Unreturned item and investigation decision → exception status. | Proposed |
| Employee offboarding clearance | Provide authoritative assigned/returned/damaged asset status to the Employees offboarding checklist; do not complete HR exit itself. | `assets.asset_assignment.offboarding_asset_clearance` | Assets & Maintenance / Asset Assignment | Employees; Administration | Employee-linked asset custody status → `employees.documents_history.exit_clearance_status`. | Proposed |
| Inter-branch asset transfer request | Support a permissioned transfer intent only with separate future approval; do not read destination branch operations in this POS. | `assets.asset_assignment.inter_branch_transfer_request` | Assets & Maintenance / Asset Assignment | Branches; Assets | Current branch asset + approved coordination request → local outbound request only. | Future |
| Transfer receipt confirmation | Accept verified handover evidence when an authorized transfer protocol exists; no cross-branch operational browsing. | `assets.asset_assignment.inter_branch_transfer_receipt` | Assets & Maintenance / Asset Assignment | Branches; Assets | Approved transfer protocol and authorized local receipt → branch-scoped custody history. | Future |
| Assignment access guard | Reject custody changes without matching activated branch, eligible actor/employee and required feature authorization. | `assets.asset_assignment.assignment_access_guard` | Assets & Maintenance / Asset Assignment | Employees; Administration | Local effective permissions and branch identity → allow/deny with audit. | Proposed |

### 5. Warranty & AMC

**Purpose:** Manage asset-specific warranty coverage, annual maintenance contracts (AMC), service eligibility and claim follow-up without duplicating Supplier records, Purchase evidence or payment processing.  
**Displayed items:** Coverage dates and terms; coverage provider; warranty/AMC status; contract evidence; included services; claim history; expiry and renewal reminders.  
**Submodule visibility key:** `assets.warranty_amc` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Coverage workspace | List warranty and AMC status for current-branch assets, including no-coverage and unknown states. | `assets.warranty_amc.open` | Assets & Maintenance / Warranty & AMC | Assets; Maintenance | Asset-linked coverage records → eligible local coverage list. | Proposed |
| Record warranty terms | Capture vendor/manufacturer warranty period, exclusions and proof linked to asset acquisition. | `assets.warranty_amc.warranty_terms` | Assets & Maintenance / Warranty & AMC | Assets; Purchase; Suppliers | Acquisition evidence and approved coverage terms → asset warranty reference. | Proposed |
| Coverage eligibility check | Verify valid period, component/service type and available proof before suggesting covered repair; unknown is not free. | `assets.warranty_amc.coverage_eligibility` | Assets & Maintenance / Warranty & AMC | Maintenance; Expenses | Warranty terms and repair context → covered/partial/not-covered/unknown indicator. | Proposed |
| Warranty expiration status | Show upcoming, expired and active states using approved local date interpretation. | `assets.warranty_amc.warranty_expiry_status` | Assets & Maintenance / Warranty & AMC | Overview; Reports & Alerts | Coverage dates and local business date → expiry flags. | Proposed |
| Raise warranty claim | Create a traceable asset-specific claim with fault/job reference and protected evidence. | `assets.warranty_amc.create_warranty_claim` | Assets & Maintenance / Warranty & AMC | Maintenance; Suppliers | Existing repair fault + eligible coverage → local claim request. | Proposed |
| Warranty claim tracking | Track requested, submitted, acknowledged, approved, rejected, repaired and closed outcomes with dates. | `assets.warranty_amc.claim_status` | Assets & Maintenance / Warranty & AMC | Maintenance; Assets | Claim acknowledgment and work-order evidence → local claim history. | Proposed |
| Warranty claim evidence | Link invoice, coverage document, photos and vendor response to protected claim history. | `assets.warranty_amc.claim_evidence` | Assets & Maintenance / Warranty & AMC | Assets; Suppliers | Authorized evidence references → claim timeline. | Future |
| Record AMC contract | Record contract term, service frequency, provider and asset coverage with effective date and scope. | `assets.warranty_amc.amc_contract` | Assets & Maintenance / Warranty & AMC | Assets; Suppliers; Expenses | Signed service agreement/approved terms → contract reference. | Proposed |
| AMC planned service entitlement | Show remaining scheduled covered visits based on contract terms and performed jobs. | `assets.warranty_amc.amc_service_entitlement` | Assets & Maintenance / Warranty & AMC | Maintenance; Assets | AMC service schedule and completed services → eligible visit summary. | Proposed |
| AMC renewal due | Present renewal window, expired contracts and approval-needed state without recording automatic payment. | `assets.warranty_amc.amc_renewal_due` | Assets & Maintenance / Warranty & AMC | Overview; Reports & Alerts | Contract validity and local date → renewal queue. | Proposed |
| AMC renewal decision | Record renewal intent/approval; route any actual bill to Expenses/Credit and payment to Cash owner. | `assets.warranty_amc.amc_renewal_decision` | Assets & Maintenance / Warranty & AMC | Expenses; Credit & Dues; Cash Handling | Contract renewal decision → future owner financial source references. | Future |
| Provider reference | Display the eligible Supplier-owned or approved external service provider contact; delegate supplier master changes. | `assets.warranty_amc.service_provider_reference` | Assets & Maintenance / Warranty & AMC | Suppliers; Maintenance | Supplier directory/approved external provider → read-only coverage contact. | Proposed |
| Coverage cost avoidance | Compare billed service with substantiated warranty/AMC coverage to flag avoidable charge, not automatic refund. | `assets.warranty_amc.covered_charge_review` | Assets & Maintenance / Warranty & AMC | Expenses; Maintenance | Actual work and coverage response → exception review before expense approval. | Future |

### 6. Asset Lifecycle

**Purpose:** Own equipment condition evolution, cost-to-own analysis and controlled retirement/disposal events; keep accounting recognition, money movement and stock quantities with their respective domains.  
**Displayed items:** Current condition; age/useful life; lifetime repair spend; total cost of ownership; repair-versus-replace guidance; proposed depreciation; disposition history.  
**Submodule visibility key:** `assets.asset_lifecycle` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Lifecycle workspace | Present current lifecycle stage and important condition/age/cost markers of authorized assets. | `assets.asset_lifecycle.open` | Assets & Maintenance / Asset Lifecycle | Assets; Overview | Asset master + maintenance/custody state → lifecycle view. | Proposed |
| Condition inspection history | Record condition changes with reason, evidence and approving actor; never erase historic condition. | `assets.asset_lifecycle.condition_history` | Assets & Maintenance / Asset Lifecycle | Assets; Maintenance; Employees | Local condition inspection → versioned asset state history. | Proposed |
| Useful life estimate | Record approved expected service life and compare remaining estimated life without asserting guaranteed failure. | `assets.asset_lifecycle.useful_life_estimate` | Assets & Maintenance / Asset Lifecycle | Assets; Reports & Analytics | Acquisition/commissioning date and approved estimate → lifetime indicator. | Proposed |
| Total ownership cost | Calculate source-linked acquisition amount plus accepted service and maintenance cost once per unique source, with clear exclusions. | `assets.asset_lifecycle.total_ownership_cost` | Assets & Maintenance / Asset Lifecycle | Assets Overview; Reports & Analytics; Dashboard | Purchase acquisition source + maintenance-source history + exclusions → non-ledger lifetime cost. | Proposed |
| Repair-to-purchase ratio | Present repair cost relative to reliable acquisition cost and explain missing source limitations. | `assets.asset_lifecycle.repair_cost_ratio` | Assets & Maintenance / Asset Lifecycle | Assets; Reports & Analytics | Owned maintenance cost and Purchase reference → comparison indicator. | Proposed |
| Repair versus replacement guidance | Show evidence-based age, downtime, recurrence and cost tradeoffs; decision remains with authorized user. | `assets.asset_lifecycle.repair_replace_assessment` | Assets & Maintenance / Asset Lifecycle | Assets; Purchase; Administration | Maintenance history, condition and purchase estimate → advisory comparison. | Proposed |
| Replacement request | Raise replacement recommendation and hand over acquisition to Purchase; do not create an invoice/order here. | `assets.asset_lifecycle.replacement_request` | Assets & Maintenance / Asset Lifecycle | Purchase; Assets | Approved lifecycle recommendation → Purchase-owner intake reference. | Future |
| Depreciation policy display | Display an approved estimation method if configured; no statutory/accounting policy is assumed by this document. | `assets.asset_lifecycle.depreciation_policy` | Assets & Maintenance / Asset Lifecycle | Reports & Analytics; Administration | Approved accounting method and eligibility → read-only explanation. | Future |
| Depreciation estimate | Calculate a clearly labelled estimate only after policy, acquisition value and salvage conventions are approved. | `assets.asset_lifecycle.depreciation_estimate` | Assets & Maintenance / Asset Lifecycle | Reports & Analytics; Administration | Approved depreciation policy and local asset source → provisional estimate. | Future |
| Retirement request | Mark an asset for approved retirement review while preserving assignment, repair and audit history. | `assets.asset_lifecycle.retirement_request` | Assets & Maintenance / Asset Lifecycle | Assets; Employees | Asset condition and custodian clearance → manager review. | Proposed |
| Scrap or disposal decision | Record authorized scrap/disposal outcome and evidence; do not silently remove historical equipment. | `assets.asset_lifecycle.disposal_decision` | Assets & Maintenance / Asset Lifecycle | Assets; Expenses; Reports & Analytics | Approved retirement evidence → terminal lifecycle state. | Future |
| Asset sale handoff | Request a Sales-owned or separately approved disposal-sale transaction; Asset lifecycle tracks disposition only. | `assets.asset_lifecycle.asset_sale_handoff` | Assets & Maintenance / Asset Lifecycle | Sales & Billing; Cash Handling; Credit & Dues | Approved sale decision → future canonical sale/payments owner reference. | Future |
| Loss/damage review | Record final loss or irreparable damage decisions after investigation; Employee penalties are not automatic. | `assets.asset_lifecycle.loss_damage_resolution` | Assets & Maintenance / Asset Lifecycle | Employees; Expenses; Cash Handling | Approved missing/damage case → lifecycle exception state. | Future |
| Replacement linkage | Relate the old asset to a separately registered replacement without merging tags or losing service history. | `assets.asset_lifecycle.replacement_link` | Assets & Maintenance / Asset Lifecycle | Asset Register; Purchase | Authorized replacement acquisition and retired asset → traceable relation. | Future |

### 7. Reports & Alerts

**Purpose:** Provide immediate operational worklists, notifications and review actions; delegate longitudinal analytics, formal financial statements and exports to Reports & Analytics.  
**Displayed items:** Service due/overdue queue; expiring warranties and AMC; out-of-service warnings; repeat failure/cost exceptions; alert acknowledgement; report drill-down.  
**Submodule visibility key:** `assets.reports_alerts` (proposed; validate in locally effective feature catalog before runtime use). **Existing Assets implementation:** none verified.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Operational alerts workspace | Show current-branch action queues and a status/priority filter, not long-term accounting reports. | `assets.reports_alerts.open` | Assets & Maintenance / Reports & Alerts | Assets; Dashboard | Local owner events and thresholds → actionable alert list. | Proposed |
| Maintenance due queue | List service tasks due soon or overdue, linking to Maintenance job rather than generating a duplicate schedule. | `assets.reports_alerts.maintenance_due_queue` | Assets & Maintenance / Reports & Alerts | Maintenance; Dashboard | Maintenance next due and work status → task queue. | Proposed |
| Warranty expiry alerts | List only locally verified upcoming/expired coverage and link to canonical warranty records. | `assets.reports_alerts.warranty_expiry_alert` | Assets & Maintenance / Reports & Alerts | Warranty & AMC; Overview | Warranty status → permitted notification card. | Proposed |
| AMC renewal alerts | Surface service contract renewal deadlines while distinguishing renewal intent from a paid renewal. | `assets.reports_alerts.amc_renewal_alert` | Assets & Maintenance / Reports & Alerts | Warranty & AMC; Expenses | AMC renewal status → actionable review list. | Proposed |
| Out-of-service alert | Warn on verified equipment unavailability and surface the current fault/job owner link. | `assets.reports_alerts.out_of_service_alert` | Assets & Maintenance / Reports & Alerts | Orders & Tables; Dashboard | Maintenance downtime and lifecycle state → operational warning. | Proposed |
| Repeat failure warning | Flag recurrence based on approved thresholds and actual service history; no auto-disposal. | `assets.reports_alerts.repeat_failure_alert` | Assets & Maintenance / Reports & Alerts | Maintenance; Lifecycle | Repeated fault evidence → exception review queue. | Future |
| Repair-cost threshold warning | Flag unusually high authorized maintenance source charges based on configured local policy. | `assets.reports_alerts.cost_threshold_alert` | Assets & Maintenance / Reports & Alerts | Lifecycle; Expenses | Maintenance source costs + approved alert threshold → warning. | Future |
| Overdue work-order escalation | Highlight assigned overdue work and notify only authorized local personnel. | `assets.reports_alerts.overdue_work_escalation` | Assets & Maintenance / Reports & Alerts | Maintenance; Employees | Job due/status and responsibility → escalation queue. | Future |
| Alert acknowledgement | Mark an eligible alert reviewed, with actor/time, without falsely completing underlying service or claim. | `assets.reports_alerts.acknowledge_alert` | Assets & Maintenance / Reports & Alerts | Assets; Employees | Read acknowledgement → alert state; source event unchanged. | Proposed |
| Alert dismissal controls | Allow safe dismissal/snooze under policy with reason and reactivation on material source changes. | `assets.reports_alerts.alert_snooze` | Assets & Maintenance / Reports & Alerts | Assets; Administration | Local policy and source status → deferred review state. | Future |
| Local notification handoff | Use approved OS notification capability, where available, without requiring server response to show local due tasks. | `assets.reports_alerts.local_notification_handoff` | Assets & Maintenance / Reports & Alerts | Assets; Administration | Local due queue + permission/system capability → optional device reminder. | Future |
| Alert date and clock rules | Handle IST business date, timezone changes, overdue cutoffs and clock anomalies without silently missing critical alerts. | `assets.reports_alerts.date_time_rules` | Assets & Maintenance / Reports & Alerts | All Assets submodules | Local authorized timestamps and policy → deterministic due state. | Proposed |
| Detailed reports handoff | Open Reports & Analytics for historical repair spend, cost trend, downtime analysis and exports under Reports-owned permission. | `assets.reports_alerts.reports_navigation` | Assets & Maintenance / Reports & Alerts | Reports & Analytics; Administration | Asset-local filters and allowed context → Reports-owned detailed view. | Future |
| Alert audit history | Show who raised, reviewed, snoozed or resolved alerts, retaining links to authoritative work records. | `assets.reports_alerts.alert_history` | Assets & Maintenance / Reports & Alerts | Assets; Reports & Analytics | Source events and acknowledgements → read-only audit trail. | Proposed |

## C. Functional Behavior, Guardrails and Acceptance Criteria

**Local-first and branch isolation**

- Assets listing, service work, warranty checks, assignment, history and alerts can be used without a successful hosting request after authorized device activation and local data readiness. Reject writes if the local active branch, device assignment, role or required function authorization is not valid.
- Records and counts are strictly scoped to current authorized active `branch_id`; no all-branches selector, cross-branch comparison, foreign staff list or globally aggregated financial data appears in Assets or any Assets-linked tile.
- Repeated work-order submission, service completion, expense handoff and inventory consumption must not silently duplicate business effects. Data preserved locally must remain usable during network loss; sync failures must remain distinguishable from local save failures.

**Feature-key and permission enforcement**

- When `assets` is 0, no Assets navigation entry or direct action is usable. When `assets.maintenance` is 0, the maintenance tab, quick links, notification actions and direct service dispatch are inaccessible. When `assets.maintenance.report_fault` is 0, all fault-report entry points are hidden/disabled and a direct call is rejected even if the parent tab is visible.
- Evaluate the effective local module/submodule/function catalog together with logged-in role, local plan ceiling, active device and branch scope. Inform an authorized user of any restriction or upgrade requirement without leaking hidden sensitive values.
- If a function is consumed elsewhere, the consumer must gate the **owner's canonical key** and avoid inventing a duplicate consumer namespace. If the owner function is disabled, every consumer affordance must be disabled as well.

**Domain ownership and integrity**

- Asset identity changes retain history and must reject tag conflicts. Equipment used in the business is not automatically an Inventory saleable stock item. Initial acquisition details must remain linked to Purchase evidence where present.
- Maintenance owns physical fault/work-order/service evidence; supplier contact records remain Supplier-owned; technician employment data remains Employee-owned; consumable part movements remain Inventory-owned; approved operating expense recognition remains Expenses-owned; actual cash outflow remains Cash Handling-owned; supplier dues remain Credit-owned.
- Warranty and AMC checks distinguish eligible, not eligible and unknown. Completion does not imply payment, warranty settlement or confirmed return-to-service without explicit approved evidence.
- Asset custody acknowledgement and return remain Assets-owned and are merely read by Employee offboarding; do not auto-deduct missing assets from salary.
- Proposed total cost of ownership is a source-linked, non-accounting equipment decision indicator, not net profit, tax depreciation or an independent financial ledger. Detailed trend reporting and exports are delegated to Reports & Analytics.

**Operational user experience**

- Keep Overview first and preserve seven named submodules. Provide consistent empty, loading, error and permission-denied states; do not show fabricated zero counts when data is missing.
- Offer manual asset identifier entry even if a future camera or label printer is unavailable. Protect photos, serials, staff identities, supplier contacts and documents under appropriate local access controls.
- On Android mobile and Windows desktop, use existing common theme, navigation and screen patterns rather than adding a separate unrelated UI implementation.

**Acceptance gate:** All seven submodules and their intended visibility keys, canonical owner functions, branch isolation, direct-call authorization, no-duplicate source rules, no-network business operation, and cross-module handoff tests must be explicitly approved and verified before any Assets function is reclassified from Proposed/Future to Implemented.

## D. Cross-Module Dependency Matrix

**Interpretation:** The key is always the owning function's canonical key, even when a different module displays it. `Future Integration` denotes an unimplemented or unapproved workflow, not proof of a working link.

| Canonical Function Key | Function Owner | Consumers | Expected Interaction |
| --- | --- | --- | --- |
| `assets.overview.branch_asset_health` | Assets & Maintenance / Overview | Branches; Dashboard | Expose read-only current-branch equipment health; the documented Branches consumer reuses this key. |
| `assets.overview.maintenance_due_summary` | Assets & Maintenance / Overview | Dashboard | Present immediate count and deep link, without creating Dashboard-owned historical analytics. |
| `assets.asset_register.purchase_reference` | Assets & Maintenance / Asset Register | Purchase; Expenses | Link capital acquisition evidence; Purchase retains invoice/order authority and Expenses excludes capital purchases from ordinary operating expense. |
| `assets.asset_register.supplier_reference` | Assets & Maintenance / Asset Register | Suppliers; Maintenance | Reference Supplier-owned identity and provider details; avoid a second Supplier directory. |
| `assets.asset_register.qr_label` | Assets & Maintenance / Asset Register | Maintenance; Administration | Resolve a stable asset identity without exposing confidential or license values. |
| `assets.maintenance.report_fault` | Assets & Maintenance / Maintenance | Employees; Orders & Tables | Use equipment condition for branch operations and work-order handoff; do not change kitchen orders. |
| `assets.maintenance.assign_technician` | Assets & Maintenance / Maintenance | Employees; Suppliers | Lookup locally eligible employee/provider; roster and supplier masters stay with owners. |
| `assets.maintenance.parts_inventory_handoff` | Assets & Maintenance / Maintenance | Inventory; Purchase | Future Integration: request a single Inventory-owned consumption movement, preserving stock ledger idempotency. |
| `inventory.products.product_lookup` | Inventory & Stock / Products | Assets & Maintenance / Maintenance | Use one catalog lookup for genuine stocked repair parts; not a separate spare-part master. |
| `inventory.stock_ledger.idempotent_posting` | Inventory & Stock / Stock Ledger | Assets & Maintenance / Maintenance | Future Integration: reuse Inventory's canonical duplicate-post protection for consumed parts. |
| `assets.maintenance.maintenance_charge_source` | Assets & Maintenance / Maintenance | Expenses; Cash Handling; Reports & Analytics | Provide canonical service-source evidence; do not auto-recognize OPEX or post cash. |
| `assets.maintenance.expense_source_handoff` | Assets & Maintenance / Maintenance | Expenses / Expense Entry | Future Integration: hand over approved maintenance charges exactly once. |
| `expenses.expense_entry.source_cost_link` | Expenses / Expense Entry | Assets & Maintenance; Reports & Analytics | Future Integration: Expenses decides whether a finalized service-source charge is recognized operating cost. |
| `expenses.expense_entry.ownership_classification` | Expenses / Expense Entry | Assets & Maintenance; Purchase | Exclude asset capital acquisition and route genuine eligible maintenance to Expenses. |
| `expenses.budget_reports.operating_scope` | Expenses / Budget & Reports | Assets & Maintenance; Reports & Analytics | Do not represent a capital asset acquisition as regular operating cost. |
| `cash.payments.record_expense_cash_payment` | Cash Handling / Cash In & Out / Payments | Assets & Maintenance; Expenses | Only Cash Handling posts a confirmed cash payout linked to authorized Expense source. |
| `credit.supplier_dues.supplier_outstanding` | Credit & Dues / Supplier Dues | Assets & Maintenance; Suppliers; Purchase | Future Integration: payable display references Credit; service invoice is not automatically settled. |
| `assets.asset_assignment.assign_custodian` | Assets & Maintenance / Asset Assignment | Employees; Branches | Track physical equipment custody; Employees owns staff master and HR records. |
| `assets.asset_assignment.offboarding_asset_clearance` | Assets & Maintenance / Asset Assignment | Employees / Staff Documents & History | Supply asset-return fact for employee offboarding; no HR offboarding state duplication. |
| `employees.documents_history.offboarding_checklist` | Employees / Staff Documents & History | Assets & Maintenance / Asset Assignment | Employee owns overall exit checklist; Assets supplies only its custody clearance. |
| `employees.documents_history.exit_clearance_status` | Employees / Staff Documents & History | Assets & Maintenance / Asset Assignment | Show joined clearance progress without Assets finalizing HR departure. |
| `assets.asset_assignment.inter_branch_transfer_request` | Assets & Maintenance / Asset Assignment | Branches | Future Integration: outbound intent only; destination branch records never become readable in current POS. |
| `branches.overview.current_branch_identity` | Branches / Overview | All Assets & Maintenance submodules | Reuse the device-activated branch context; do not add a branch picker. |
| `assets.warranty_amc.coverage_eligibility` | Assets & Maintenance / Warranty & AMC | Maintenance; Expenses | Coverage conditions inform bill review; cannot independently approve expense/refund. |
| `assets.warranty_amc.amc_renewal_decision` | Assets & Maintenance / Warranty & AMC | Expenses; Credit & Dues; Cash Handling | Future Integration: renewal decision is separate from bill recognition/payable/payment. |
| `assets.asset_lifecycle.total_ownership_cost` | Assets & Maintenance / Asset Lifecycle | Assets Overview; Dashboard; Reports & Analytics | Canonical non-ledger lifetime cost calculation; viewers reuse source, no duplicate computation. |
| `assets.asset_lifecycle.replacement_request` | Assets & Maintenance / Asset Lifecycle | Purchase | Future Integration: Purchase owns subsequent procurement; Assets owns recommendation. |
| `assets.asset_lifecycle.asset_sale_handoff` | Assets & Maintenance / Asset Lifecycle | Sales & Billing; Cash Handling | Future Integration: Sales/payment owner decides transaction pathway; Assets records physical disposition only. |
| `assets.reports_alerts.out_of_service_alert` | Assets & Maintenance / Reports & Alerts | Orders & Tables; Dashboard | Read-only equipment availability notice; Orders owns kitchen/table state. |
| `assets.reports_alerts.reports_navigation` | Assets & Maintenance / Reports & Alerts | Reports & Analytics | Future Integration: longitudinal reporting, analytics and exports owned by Reports. |
| `admin.system_maintenance.feature_catalog_status` | Administration / System & Maintenance | All Assets & Maintenance submodules | Inspect effective local feature policy; Assets does not define its own permission registry. |
| `admin.data_management.v2_onboarding_mapping` | Administration / Data Management | Assets & Maintenance | Future Integration: unapproved onboarding v2 extension delegates asset identity to Assets rather than duplicating importer. |
| `assets.reports_alerts.local_notification_handoff` | Assets & Maintenance / Reports & Alerts | Administration; shared OS adapter | Future Integration: optional permissioned local reminder; background delivery not presumed operational. |

## E. Open Decisions / Conflicts

| ID | Topic | Decision, conflict or unresolved reference |
| --- | --- | --- |
| NV-01 | Assets module UI and services | **Needs Verification.** No Assets-specific Dart page/service was found in inspected candidate locations; the module currently renders the shared shell placeholder. Full directory listing or future implementation must verify new implementation files. |
| NV-02 | Canonical function catalog | **Needs Verification.** The 100 assets.* keys below are proposed contracts, not verified deployed `app_features` records; reconcile against centrally supplied feature keys and avoid changing configuration in this task. |
| NV-03 | Permission precedence | **Needs Verification.** Effective module, submodule, function, role, plan and device precedence; stale catalog and offline fail-closed behavior require testable implementation policy. |
| NV-04 | Capitalization boundary | **Needs Verification.** Criteria distinguishing capital asset, small tool, consumable, saleable Inventory item and normal Expenses item need business approval. |
| NV-05 | Acquisition source linkage | **Needs Verification.** Purchase-derived versus legacy/manual asset creation, amount provenance, tax, freight and ownership proof are not finalized. |
| NV-06 | Service cost accounting | **Needs Verification.** Maintenance source, capital improvements, warranty credits, expense timing and single-recognition reconciliation with Expenses remain unapproved. |
| NV-07 | Spare-part posting | **Needs Verification.** Inventory consumption ownership is clear; the exact approved stock issue flow and any special maintenance reason/category remain Future Integration. |
| NV-08 | External service parties | **Needs Verification.** When a technician is not a registered Supplier or Employee, identity and provider privacy/approval rules are unresolved. |
| NV-09 | QR and hardware support | **Needs Verification.** Printable tag contents, QR collision policy, label printing and scanning adapter support on Android/Windows require device-specific approval. |
| NV-10 | Service calendar | **Needs Verification.** Date conventions, operating hours, usage counters, recurrence, clock changes and notification scheduling semantics need confirmation. |
| NV-11 | Warranty/AMC obligations | **Needs Verification.** Evidence requirements, contract ownership, included services, claim timing, renewal/partial coverage and provider acknowledgement require confirmation. |
| NV-12 | Depreciation and disposal policy | **Needs Verification.** Accounting method, salvage, asset sale recognition, taxation and manager approval are not approved; estimates remain Future. |
| NV-13 | Cross-branch physical transfer | **Needs Verification.** Requester/approver/receiving branch protocol is not defined. This POS cannot reveal or import another branch's operational records. |
| NV-14 | Asset clearance | **Needs Verification.** Staff offboarding/assignment acknowledgement, missing-item penalties and user visibility must be finalized without duplicating Employee payroll. |
| NV-15 | Reports and Dashboard owner references | **Needs Verification.** `lib/features/reports/Functional Expectation.md` and `lib/features/dashboard/Functional Expectation.md` were absent on inspected branch; do not invent their feature keys or detailed behaviors. |
| NV-16 | Other-module history completeness | **Needs Verification.** Full transcripts for the other module conversations and their explicit approvals were not independently accessible; repository documents provide partial verification. |
| NV-17 | Service downtime and safety | **Needs Verification.** Which equipment is operationally critical, who confirms restoration, and alert thresholds/escalation must be approved. |
| NV-18 | Data retention and audit | **Needs Verification.** Document/photo privacy, warranty attachments, immutable service history, purge rules and offline/sync conflict resolution need approval. |
| NV-19 | Role and plan limits | **Needs Verification.** Which plans include Assets, maximum asset counts and which of the four fixed staff roles can create/approve/repair/retire are not verified. |
| NV-20 | Inter-domain financial corrections | **Needs Verification.** Refunds, supplier credits, cancelled service, reversed payment and asset disposal adjustments must be explicitly owned before automation. |

### Status and approval decisions

- **Implemented:** Shared application navigation, activated module metadata access and generic module placeholder are visible in inspected source; they are not Assets business implementation. Assets module-specific Implemented function count is **0**.
- **Proposed:** All business features explicitly marked Proposed in the tables are design expectations derived from the current Assets & Maintenance discussion and reviewed ownership boundaries, **not** an instruction to create screens, services, tables or data.
- **Future:** Hardware scanning, automated jobs/notifications, accounting depreciation, inter-branch asset transfers, disposal sale, source-cost recognition, exact spare-part posting, and Reports integrations remain Future Integration until separately approved and coded.
- **Conflict handling:** Reusing `assets.overview.branch_asset_health` from Branches avoids a second branch equipment-health key. Total ownership cost is owned once by `assets.asset_lifecycle.total_ownership_cost`; Overview only previews it. Warranty renewal does not own Expenses/Credit/Cash settlement. Inventory remains the sole owner of stock movement.

## F. Source References

### Verified repository sources (branch `v1.0.1`, inspected 21 November 2026)

- [`.ai/AGENT_RULES.md`](../../../.ai/AGENT_RULES.md) — strict repository-only scope, 15 direct module folders, reuse-first and approval rules.
- [`.ai/PROJECT_CONTEXT.md`](../../../.ai/PROJECT_CONTEXT.md) — historical project architecture, incremental decisions; older initial snapshot descriptions must not override current code.
- [`lib/core/database/Data Inject/Modules/Assets & Maintenance.json`](../../core/database/Data%20Inject/Modules/Assets%20%26%20Maintenance.json) — verified module ID `assets` and bundled menu metadata.
- [`lib/features/assets/.gitkeep`](./.gitkeep) — reserved module folder; no Assets-specific implementation in the checked candidate page/service locations.
- [`lib/app.dart`](../../app.dart) — shared navigation; Assets currently resolves to generic module placeholder.
- [`lib/core/common/app_data_provider.dart`](../../core/common/app_data_provider.dart) — module/feature read provider.
- [`lib/core/database/app_database.dart`](../../core/database/app_database.dart) — active branch, module/feature sync storage and existing authorized local DB access; no schema changes are requested.

### Related functional expectation documents read on the same branch

| Owner module | Verified document |
| --- | --- |
| administration | [`lib/features/administration/Functional Expectation.md`](../administration/Functional%20Expectation.md) |
| branches | [`lib/features/branches/Functional Expectation.md`](../branches/Functional%20Expectation.md) |
| cash | [`lib/features/cash/Functional Expectation.md`](../cash/Functional%20Expectation.md) |
| credit_dues | [`lib/features/credit_dues/Functional Expectation.md`](../credit_dues/Functional%20Expectation.md) |
| customers | [`lib/features/customers/Functional Expectation.md`](../customers/Functional%20Expectation.md) |
| employees | [`lib/features/employees/Functional Expectation.md`](../employees/Functional%20Expectation.md) |
| expenses | [`lib/features/expenses/Functional Expectation.md`](../expenses/Functional%20Expectation.md) |
| inventory | [`lib/features/inventory/Functional Expectation.md`](../inventory/Functional%20Expectation.md) |
| orders | [`lib/features/orders/Functional Expectation.md`](../orders/Functional%20Expectation.md) |
| purchase | [`lib/features/purchase/Functional Expectation.md`](../purchase/Functional%20Expectation.md) |
| returns | [`lib/features/returns/Functional Expectation.md`](../returns/Functional%20Expectation.md) |
| sales | [`lib/features/sales/Functional Expectation.md`](../sales/Functional%20Expectation.md) |
| suppliers | [`lib/features/suppliers/Functional Expectation.md`](../suppliers/Functional%20Expectation.md) |

**Unavailable peer owner documents:** `lib/features/dashboard/Functional Expectation.md` and `lib/features/reports/Functional Expectation.md` were not found on the inspected branch (**Needs Verification**). The current source code for Dashboard was inspected separately; this does not establish a completed Reports owner specification.

**Discussion references:** This conversation's *Assets & Maintenance Module Development* scope proposed the seven submodules, QR tag, preventive servicing, maintenance cost tracking and total cost of ownership. Relevant November 2026 project conversations addressed Inventory, Suppliers, Purchase, Sales & Billing, Orders & Tables, Cash Handling, Expenses, Returns & Refunds, Employees, Branches, Administration, Customers, Credit & Dues, Dashboard and Reports & Analytics. Full direct conversation URLs and exhaustive transcripts were not all available; these are contextual references only and need verification before claiming implementation approval.

**Documentation-only change boundary:** This file is the sole authorized change for this task. It makes no claim to have updated or implemented local feature flags, data models, service code, database, hosting, API, app navigation or tests.
