# KALLAH POS — Branches Module: Functional Expectations

**Document type:** Functional requirements and ownership contract, not authorization to implement code, APIs, feature configuration, or database schemas.  
**Repository:** `mani-baskar/App_Kallah_POS`  
**Branch:** `v1.0.1`  
**File:** `lib/features/branches/Functional Expectation.md`  
**Research date:** November 21, 2026  
**Coverage:** 7 submodules, 67 functional entries, 21 cross-module dependency entries, and 12 unresolved items.

## A. Module Overview

**Module:** Branches (Branch Management).  
**Module visibility key:** `branches` — verified against the existing module JSON identity; after activation, local SQLite `app_modules` is authoritative for module display.  
**Purpose:** Coordinate the **single active branch authorized for the device**: identity, branch-level preferences, permitted device and staff assignment summaries, and future inter-branch transfer requests under strict isolation.  
**Scope:** Branch-specific orchestration, read-only administrative views, local configuration, and permission-aware navigation. Do not duplicate sales processing, inventory stock movements, payroll, licenses, credits, analytics, or dues logic owned elsewhere.  
**Submodule count:** **7**.  
**Submodules:** Overview; Branch Management; Device Management; Staff Allocation; Branch Configuration; Stock Transfer; Branch Performance.

### Verified Existing Implementation vs. Planned Work

| Status | Verified observation / functional expectation |
|---|---|
| Implemented | The `lib/features/branches/` folder already exists. Before this document was created it contained only `.gitkeep`; there is no Branches-specific page, service, or functioning set of seven tabs. |
| Implemented | `lib/core/database/Data Inject/Modules/Branches.json` defines the stable preview ID `branches`, its label, icon, display order and seed status. Activated navigation reads module configuration from local SQLite `app_modules`. |
| Implemented | `lib/app.dart` loads the module registry. Branches currently reaches a generic placeholder rather than a dedicated `BranchesPage`. |
| Implemented | `AppDatabase` stores active tenant/branch context and exposes branch-scoped roster and feature reads; `AppDataProvider` exposes `branch.roster`, `branch.devices`, `branch.users`, and `features`. These are shared foundations, **not** Branches feature implementations. |
| Implemented | `SystemSync` can apply centrally managed module, feature, plan, and active-branch roster snapshots to local SQLite. Its system interval is currently one hour. No independent branch-management write workflow is established by this capability. |
| Implemented | Shared `UiSubModuleNavigation` supports Overview-first ordering, tracking selected swipe tabs, scrolling the active tab into view, and hiding tab navigation after five idle seconds. Branches has not yet integrated this UI component. |
| Proposed | The current-branch views, guarded controls, preference screens, and module navigation described in the tables below. |
| Future | Centrally approved create/deactivate/reassign requests, robust cross-branch transfer handoff, Credit integration, and a separate authorized multi-branch administration application. |

**Binding scope decision:** An earlier discussion considered totals across branches, cross-branch sales/profit comparisons, rankings, and an all-branches filter. Those suggestions **conflict with the later approved strict single-branch POS boundary** and therefore must **not** be implemented in this app. Any organization-wide analytics or branch comparison belongs to a future, separate authorized application.

### Shared Functional, Visibility, and Security Requirements

1. **Strict offline-first:** Every business read/write must use **local SQLCipher SQLite** within the activated, authorized `branch_id` and tenant context. Never accept a different branch identifier from navigation parameters, user input, QR content, or deep links as authority.
2. **Server boundary:** Hosting is only for backups, approved synchronization/relay, and centrally owned configuration distribution. No POS business action should depend on live hosting-side business queries or the operational records of another branch.
3. **Module visibility:** Activated local `app_modules` entry `branches`: `0` = Hide, `1` = Show. Submodule and function visibility are expected to use locally synchronized `app_features`. Branches-specific enforcement is **not implemented** yet.
4. **Submodule/function visibility:** Example keys `branches.staff_allocation` and `branches.staff_allocation.temporary_transfer_request`. If the corresponding visibility/entitlement value is `0`, hide or disable **all** related screens, buttons, menu items, cards, charts, actions, shortcuts, and deep-link entry points. Value `1` does not bypass role/plan/access validation.
5. **Direct invocation security:** Validate authorized tenant, branch, user session, role, plan, module, submodule, and function on every action, even when invoked directly. Show an appropriate access-denied or plan-upgrade notice without returning protected data. Deny safely when required cached policy is invalid or missing.
6. **Canonical ownership:** A single business function has only **one canonical feature key**, even when displayed in multiple modules. Consumers reuse the owner's key and service rather than adding a duplicate consumer-owned toggle. External-module keys in this document are provisional until checked against their finalized owners (**Needs Verification**).
7. **Key convention:** Lowercase `snake_case`, dot-separated `<owner_module>.<owner_submodule>.<function>`. The actual Branches folder and registered module key are `branches`. Administration currently uses the module ID `administration`; the example namespace `admin.*` has not been verified.
8. **Business ownership boundaries:** Employees owns salaries, incentives and attendance; Credit owns dues; Sales/Cash owns payment posting and reconciliation; Purchase owns procurement; Inventory owns stock ledgers; Reports owns detailed analytics; Administration owns licenses, access policy and security.
9. **Independent limits:** Plan device limits and plan staff limits are separate. Read approved per-plan limits from verified local policy; do not hardcode an assumed number for Mini, Silver, Gold, or Diamond.
10. **No foreign operational data:** Never import, synchronize, or display another branch's sales, profits, stock, staff, customers, cash, expenses, or reports. Future inter-branch transfers may use only a separately authorized **minimal destination identity** and **transfer-specific addressed messages**; this requires explicit approval.
11. **Shared tab UX:** Reuse the existing navigation template. Overview stays first and is not reorderable. Any other reordering requires separate approval; active swipe tabs must remain visible, idle navigation can auto-hide after five seconds, and navigation should return on user activity without truncating labels unnecessarily.
12. **Offline persistence and central ownership:** Save locally authorized operations to SQLite first and synchronize when available. Do not let network loss block a legitimate local operation. Do not overwrite centrally owned branch identity/configuration from an unapproved local edit.

## B. Submodule Functional Tables

### 1. Overview

**Purpose:** Provide the authorized active branch's identity, readiness indicators, policy-safe summaries, and entry points without exposing any other branch.

**Display items:** Branch name and code, status, contact details, opening-hours summary, device/staff indicators, synchronization notice, and permission-aware shortcuts.

**Submodule visibility key:** `branches.overview`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Active Branch Identity Card | Display only the branch name and code bound to the activated device; no switch-to-another-branch picker. | `branches.overview.current_branch_identity` | Branches / Overview | Dashboard, Administration, Branches | Activation session → authorized local branch identity → read-only UI | Proposed |
| Branch Isolation Notice | Explain that all business views and actions are restricted to this authorized branch. | `branches.overview.branch_scope_notice` | Branches / Overview | All business modules | Active branch context → shared scope verification → notice | Proposed |
| Active Branch Status | Show active, inactive, or metadata-outdated state and prevent unsafe operations if the branch is inactive. | `branches.overview.branch_status` | Branches / Overview | Dashboard, Administration, Activation | Authorized local branch metadata → status presentation | Proposed |
| Branch Contact Summary | Show only the current branch's address, contact information, and business type. | `branches.overview.contact_summary` | Branches / Overview | Customers, Suppliers | Current-branch profile → read-only contact summary | Proposed |
| Today's Opening Hours | Display the planned local schedule for today; do not infer real-time open status without a verified schedule and current clock. | `branches.overview.today_schedule` | Branches / Overview | Orders, Sales | Branch Configuration → local calendar/time interpretation → display | Proposed |
| Branch Device Summary | Reuse the Administration-owned device count and status for this branch; never change licensing from the summary. | `administration.license_devices.branch_device_summary` | Administration / License & Devices | Branches / Overview, Device Management | SystemSync device roster → local SQLite → owner-provided summary | Proposed |
| Current Branch Staff Count | Show only an authorized count of staff assigned to this branch; no payroll or other-branch roster. | `employees.overview.branch_staff_count` | Employees / Overview | Branches / Overview, Staff Allocation | Authorized staff roster → local SQLite → aggregate count | Proposed |
| Permission-Aware Quick Links | Open only accessible configuration, device, staff, and transfer pages after all access checks. | `branches.overview.quick_navigation` | Branches / Overview | Other six Branches submodules | Module, submodule, function, role, and plan policy → eligible destinations | Proposed |

### 2. Branch Management

**Purpose:** Present verified details for the current branch and define future centrally approved change requests without allowing local rewriting of server-owned identity.

**Display items:** Branch code, name, business type, address, contact, logo, activation status, and requested-change status.

**Submodule visibility key:** `branches.branch_management`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Current Branch Profile | Display the full permitted profile of the currently activated branch only. | `branches.branch_management.profile_view` | Branches / Branch Management | Administration, Dashboard | Local, authorized branch metadata → branch profile | Proposed |
| Read-Only Branch Code | Display the activation-bound branch code without supporting arbitrary creation or modification. | `branches.branch_management.branch_code_readonly` | Branches / Branch Management | Sales, Data Import, Administration | Activation binding → local branch code → read-only field | Proposed |
| Contact and Address Details | Present the phone, address, and other permitted profile fields for the active branch. | `branches.branch_management.contact_address_view` | Branches / Branch Management | Customers, Suppliers, Invoicing | Local branch profile → authorized display | Proposed |
| Business Type and Identity | Show this branch's business category and display identity without pulling another branch's information. | `branches.branch_management.business_identity` | Branches / Branch Management | Orders, Inventory, Dashboard | Authorized branch metadata → identity card | Proposed |
| Branch Logo Preview | Preview only the branding linked to this branch; do not fetch other-branch branding. | `branches.branch_management.logo_preview` | Branches / Branch Management | Sales, Administration | Local branch branding reference → preview | Proposed |
| Branch Lifecycle Status | Provide read-only active/inactive status and explain restrictions caused by a deactivated branch. | `branches.branch_management.status_details` | Branches / Branch Management | Administration, Activation | Centrally issued status → local SQLite → status details | Proposed |
| Profile Change Request | Allow authorized users to prepare a local request for centralized approval; never directly overwrite server-owned branch identity. | `branches.branch_management.profile_change_request` | Branches / Branch Management | Future Integration: Admin Application | Offline draft → authorized approval workflow → verified central response → SystemSync | Future |
| New Branch Request | Support a future central application request for a new branch; no branch switching or cross-branch management inside POS. | `branches.branch_management.new_branch_request` | Branches / Branch Management | Future Integration: Admin Application | Separate central approval process → authorized configuration distribution, not other-branch operations | Future |
| Branch Deactivation Request | Require owner-level approval and safe-session checks before centrally deactivating the branch; avoid silent reassignment to another branch. | `branches.branch_management.deactivation_request` | Branches / Branch Management | Future Integration: Administration, Activation | Approval request → centrally managed status → branch-scoped local policy refresh | Future |

### 3. Device Management

**Purpose:** Provide the current branch's device-assignment view while retaining activation, license limits, revocation, and device security ownership in Administration.

**Display items:** Device label, platform, active/disabled state, assigned user/role, plan policy status, and access guidance.

**Submodule visibility key:** `branches.device_management`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Assigned Devices List | Show Android/Windows devices assigned to the currently authorized branch only. | `administration.license_devices.assigned_device_list` | Administration / License & Devices | Branches / Device Management | SystemSync branch.devices → local SQLite device roster → shared list | Proposed |
| Device Platform and Status | Display each authorized device's label, platform, and active/disabled state. | `administration.license_devices.device_status` | Administration / License & Devices | Branches / Device Management | Branch-scoped roster → device status item | Proposed |
| Assigned Device User | Display only permitted current-branch user and role assignments linked to each device. | `administration.license_devices.device_user_binding` | Administration / License & Devices | Branches / Device Management, Employees | Branch-scoped roster → assigned user label and role | Proposed |
| Plan Device Limit | Show the organization-level device cap and policy-permitted current-branch usage summary without exposing other branches' devices. | `administration.license_devices.device_limit_view` | Administration / License & Devices | Branches / Device Management | Locally synchronized plan snapshot → policy-safe limit summary | Proposed |
| Device Activation Entry Point | Delegate activation to the existing Activation/Administration-owned workflow; never create duplicate activation logic. | `administration.license_devices.device_activation` | Administration / License & Devices | Branches / Device Management | Activation credentials and policy → validated device/branch binding | Future |
| Device Replacement or Reassignment | Allow only future centrally approved replace/reassign requests; do not change the active POS branch implicitly. | `administration.license_devices.device_reassignment` | Administration / License & Devices | Branches / Device Management | Authorized request → central approval → session revalidation → SystemSync | Future |
| Revoke Device Access | Reflect central revocation through local session and permission refresh; this screen must not revoke foreign-branch devices. | `administration.license_devices.device_revoke` | Administration / License & Devices | Branches / Device Management | Central authorization decision → secure local session invalidation | Future |
| Device Assignment Audit View | Show access-controlled device assignment and revocation audit events relevant to this branch. | `administration.access_security.device_audit_view` | Administration / Access & Security | Branches / Device Management | Authorized audit metadata → scoped read-only view | Future |

### 4. Staff Allocation

**Purpose:** Own branch-assignment orchestration and transfer requests, not employee identity, salary, attendance, incentives, or payroll.

**Display items:** Current branch roster, assigned role, active status, effective dates, temporary/permanent allocation type, approval state, and allowed staff count.

**Submodule visibility key:** `branches.staff_allocation`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Current Branch Staff Roster | List only users assigned to the active branch, using the locally synchronized authorized roster. | `branches.staff_allocation.current_roster` | Branches / Staff Allocation | Employees, Administration | SystemSync branch.users → local SQLite → assignment list | Proposed |
| Assignment Status | Display each employee's current branch allocation and active/inactive state. | `branches.staff_allocation.assignment_status` | Branches / Staff Allocation | Employees, Administration | Local branch allocation metadata → status view | Proposed |
| Employee Profile Link | Open the Employee module's canonical authorized profile; do not duplicate payroll, attendance, or employee master changes. | `employees.staff_management.employee_profile_view` | Employees / Staff Management | Branches / Staff Allocation | Current-branch employee reference → Employees-owned profile view | Proposed |
| New Branch Assignment Request | Request allocation of an eligible user to this branch after role, policy, and staff-cap checks. | `branches.staff_allocation.assignment_request` | Branches / Staff Allocation | Employees, Administration | Local request → access and plan validation → authorized roster update | Future |
| Permanent Staff Transfer Request | Define a permanent reassignment with effective date and required approvals without displaying the other branch's staff directory. | `branches.staff_allocation.permanent_transfer_request` | Branches / Staff Allocation | Future Integration: Employees, Administration | Request → central approvals → effective-dated authorized branch roster | Future |
| Temporary Staff Transfer Request | Request bounded start/end dates for temporary branch access; revalidate permissions when the assignment expires. | `branches.staff_allocation.temporary_transfer_request` | Branches / Staff Allocation | Future Integration: Employees, Administration | Date-bound request → approval → per-branch access snapshot | Future |
| Assignment Date and Scope Validation | Check current date, overlaps, effective periods, authorized branch, and eligibility before granting access. | `branches.staff_allocation.assignment_validity_check` | Branches / Staff Allocation | Administration / Access & Security | Local effective-dated assignment and role policy → allow or deny | Future |
| Staff Count Limit Validation | Check an independent staff cap; do not confuse staff limits with device limits or hardcode unverified plan values. | `administration.license_devices.staff_limit_validation` | Administration / License & Devices | Branches / Staff Allocation, Employees | Verified local plan policy → allocation eligibility | Future |
| Role and Branch Access Validation | Delegate Employee, Senior Employee, Manager, and Owner role checks to the single Administration-owned permission service. | `administration.access_security.branch_role_permission` | Administration / Access & Security | Branches / Staff Allocation | Local role + feature + branch entitlement → authorization decision | Future |

### 5. Branch Configuration

**Purpose:** Define active-branch business preferences and overrides; leave transactional execution and calculation with the owning business modules.

**Display items:** Opening hours, receipt identity, invoice prefix, tax-policy summary, printer binding, supported payment modes, footer, locale, and order modes.

**Submodule visibility key:** `branches.branch_configuration`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Operating Hours Configuration | Maintain current-branch weekly, holiday, and exceptional opening-hours preferences. | `branches.branch_configuration.opening_hours` | Branches / Branch Configuration | Orders, Dashboard | Local branch settings → schedule consumers | Proposed |
| Receipt Branding Defaults | Maintain branch logo, name, and footer references; Sales remains responsible for generating and rendering invoices. | `branches.branch_configuration.receipt_branding` | Branches / Branch Configuration | Sales & Billing | Current-branch branding preference → Sales receipt renderer | Proposed |
| Invoice Prefix Policy | Configure the branch-level prefix preference only; sequence generation and collision handling remain owned by Sales. | `branches.branch_configuration.invoice_prefix` | Branches / Branch Configuration | Sales & Billing | Local branch preference → Sales-owned invoice numbering checks | Proposed |
| Tax Default Summary | Read centrally authorized GST/tax settings through Administration's canonical control; never implement a second tax engine. | `administration.business_settings.tax_policy` | Administration / Business Settings | Branches / Branch Configuration, Sales | Locally verified central tax policy → read-only summary | Future |
| Receipt Printer Binding | Select and test this branch's configured receipt printer; the actual print action belongs to the consuming module. | `branches.branch_configuration.printer_binding` | Branches / Branch Configuration | Sales, Orders | Local peripheral preference → authorized print consumer | Proposed |
| Permitted Payment Methods | Configure current-branch Cash/UPI and other permitted tender choices without posting or settling transactions. | `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Sales, Cash Handling | Local payment preference → eligible checkout choices | Proposed |
| Receipt Footer Text | Maintain an authorized branch-specific legal/footer note without creating a duplicate invoice template. | `branches.branch_configuration.receipt_footer` | Branches / Branch Configuration | Sales & Billing | Local text preference → Sales receipt output | Proposed |
| Locale and Time Defaults | Maintain the branch's default language and time zone while preserving correct transaction timestamps. | `branches.branch_configuration.locale_time_defaults` | Branches / Branch Configuration | Orders, Employees, Sales | Local locale/time defaults → shared display behavior | Proposed |
| Order Service Modes | Specify whether this branch supports dine-in, takeaway, and related order modes; order execution stays with Orders. | `branches.branch_configuration.service_mode` | Branches / Branch Configuration | Orders & Tables | Current-branch service options → Orders selection | Proposed |
| Configuration Draft Validation | Validate active branch, user role, policy constraints, and incompatible settings before allowing changes. | `branches.branch_configuration.validate_draft` | Branches / Branch Configuration | Administration, Sales | Local draft + authorization rules → save eligibility | Proposed |
| Offline-First Preference Save | Persist approved branch-local preferences in SQLite before later synchronization, without overwriting centrally owned settings. | `branches.branch_configuration.save_local_preferences` | Branches / Branch Configuration | Administration, Sales, Orders | Validated local draft → SQLite → local consumers; sync precedence Needs Verification | Future |

### 6. Stock Transfer

**Purpose:** Orchestrate branch-to-branch transfer requests and acknowledgements while Inventory owns stock availability, movement, balance, and ledger posting.

**Display items:** Minimal destination identity, transfer drafts, items/quantities, approval, dispatch, inbound receipt, reconciliation, progress, and audit.

**Submodule visibility key:** `branches.stock_transfer`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Minimal Destination Branch Picker | Allow only approved destination names/codes; never reveal the destination's sales, finance, staff, or stock information. | `branches.stock_transfer.destination_directory` | Branches / Stock Transfer | Future Integration: Central Branch Directory | Approved destination identity metadata → destination picker | Future |
| Transfer Request Draft | Create an offline transfer draft under the current source branch context. | `branches.stock_transfer.create_draft` | Branches / Stock Transfer | Inventory | Authorized local branch context → local transfer draft | Future |
| Transfer Items and Quantities | Select items from the current branch catalog and enter quantities/units for the request. | `branches.stock_transfer.transfer_lines` | Branches / Stock Transfer | Inventory | Current-branch catalog references → transfer draft lines | Future |
| Source Stock Availability Check | Reuse Inventory's canonical available-stock check; do not read destination inventory or build another stock ledger. | `inventory.stock_balance.available_to_transfer` | Inventory / Stock Balance | Branches / Stock Transfer | Source-branch local SQLite stock → availability validation | Future |
| Transfer Approval | Require the authorized Manager/Owner role and relevant feature permissions before approving the transfer. | `branches.stock_transfer.approve_request` | Branches / Stock Transfer | Administration / Access & Security | Local draft → branch-scoped role/feature validation → approved state | Future |
| Dispatch Confirmation | Record authorized source-branch dispatch; create outbound stock movement only through Inventory-owned logic. | `branches.stock_transfer.confirm_dispatch` | Branches / Stock Transfer | Inventory, Administration | Approved transfer → source dispatch intent → Inventory posting → safe sync | Future |
| Transfer Status Timeline | Track permitted request-level states such as draft, pending, dispatched, received, and rejected. | `branches.stock_transfer.status_timeline` | Branches / Stock Transfer | Inventory | Current-branch transfer events → timeline | Future |
| Addressed Inbound Transfer Inbox | Show transfer envelopes specifically addressed to this branch; never import the sending branch's operational data. | `branches.stock_transfer.inbound_inbox` | Branches / Stock Transfer | Future Integration: Receiving Branch POS | Authorized addressed transfer message → current-branch local inbox | Future |
| Physical Receipt Verification | Compare items and quantities against the addressed dispatch envelope at the receiving branch. | `branches.stock_transfer.verify_receipt` | Branches / Stock Transfer | Inventory | Incoming envelope + physical count → receiving-branch validation | Future |
| Receipt Confirmation | Post inbound stock movement to the receiving branch's local Inventory only after authorized acceptance. | `branches.stock_transfer.confirm_receipt` | Branches / Stock Transfer | Inventory | Verified receipt → receiving-branch Inventory movement → acknowledgement | Future |
| Partial Receipt and Discrepancy | Record short, excess, or damaged quantities without altering the other branch's stock in the background. | `branches.stock_transfer.receipt_discrepancy` | Branches / Stock Transfer | Inventory, Returns & Refunds | Receiving-branch discrepancy → reconciliation request | Future |
| Cancel or Reject Transfer | Enforce state-dependent permissions; require compensating workflow rather than silently deleting existing stock movements. | `branches.stock_transfer.cancel_or_reject` | Branches / Stock Transfer | Inventory, Administration | Authorized cancellation/rejection → safe state transition | Future |
| Idempotent Cross-Branch Handoff | Ensure retries never duplicate a stock movement or receipt acknowledgement on either branch. | `branches.stock_transfer.idempotent_handoff` | Branches / Stock Transfer | Sync Engine, Inventory | Local outbox → authorized relay → addressed local apply → deduplication | Future |

### 7. Branch Performance

**Purpose:** Provide current-branch readiness and consumer summaries only; never introduce all-branch filters, branch rankings, or profit/sales comparisons.

**Display items:** Operational readiness, permitted current-branch KPIs, active orders, low-stock alerts, staff readiness, cash-session status, and gated reports.

**Submodule visibility key:** `branches.branch_performance`. If disabled (`0`), hide the tab, its contents, actions, and entry points. Even when enabled (`1`), every underlying function still requires its own authorization.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Branch Operational Readiness | Show safe, local operational-readiness indicators for the active branch only. | `branches.branch_performance.operational_readiness` | Branches / Branch Performance | Dashboard, Administration | Current-branch status and authorized readiness signals → UI | Proposed |
| Current Branch Sales KPI | Reuse Dashboard's current-branch KPI computation instead of calculating another sales aggregate. | `dashboard.overview.branch_sales_kpi` | Dashboard / Overview | Branches / Branch Performance | Dashboard owner → authorized local branch sales KPI | Proposed |
| Active Orders Count | Reuse Orders' count of open orders belonging exclusively to this branch. | `orders.overview.active_orders_count` | Orders & Tables / Overview | Branches / Branch Performance | Orders local branch aggregate → summary | Proposed |
| Low Stock Alert Summary | Reuse Inventory's low-stock count and alert state for the active branch only. | `inventory.reorder_alerts.low_stock_summary` | Inventory / Reorder Alerts | Branches / Branch Performance | Inventory local branch alerts → summary indicator | Proposed |
| Staff Availability Snapshot | Show an authorized staff-availability summary; attendance and payroll remain owned by Employees. | `employees.overview.staffing_availability` | Employees / Overview | Branches / Branch Performance | Employees current-branch availability summary → readiness | Proposed |
| Current Cash Shift Status | Display local cash-session status without owning settlement or daily cash closing. | `cash.overview.current_shift_status` | Cash Handling / Overview | Branches / Branch Performance | Current branch cash-session summary → read-only status | Proposed |
| Current Branch Expense Link | Navigate to the owner module's expense detail/summary rather than duplicating financial calculations. | `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance | Expenses-owned local branch summary → permission-gated link | Future |
| Detailed Reports Link | Open branch-scoped historical reports and exports through Reports & Analytics; never expose branch ranking. | `reports.overview.branch_reports_navigation` | Reports & Analytics / Overview | Branches / Branch Performance | Reports-owned current-branch view → gated navigation | Future |
| Sensitive KPI Privacy Guard | Apply the same masking/unlock policy as Dashboard before displaying sensitive financial values. | `dashboard.overview.financial_privacy_guard` | Dashboard / Overview | Branches / Branch Performance | Shared privacy state + feature authorization → masked or revealed KPI | Future |

## C. Cross-Module Dependency Matrix

**Interpretation:** This matrix records ownership and consumption, **not** automatic permission to create or register features. Several referenced owner-module keys are proposed identifiers pending their final owner documentation or deployed feature catalog (**Needs Verification**).

| Canonical Function Key | Function Owner | Consumers | Expected Interaction |
|---|---|---|---|
| `branches.overview.current_branch_identity` | Branches / Overview | Dashboard, Administration | Use the active device-bound branch only; no branch switcher. |
| `branches.branch_management.profile_view` | Branches / Branch Management | Administration, Sales, Customers, Suppliers | Consume only this branch's verified identity metadata. |
| `administration.license_devices.assigned_device_list` | Administration / License & Devices | Branches / Device Management | Display the current branch's authorized device roster from local SQLite. |
| `administration.license_devices.device_limit_view` | Administration / License & Devices | Branches, Employees | Keep device and staff caps independent; do not reveal foreign devices. |
| `administration.access_security.branch_role_permission` | Administration / Access & Security | Branches, Employees | Enforce role, branch, plan, and feature checks even for direct invocation. |
| `employees.staff_management.employee_profile_view` | Employees / Staff Management | Branches / Staff Allocation | Employee profile, payroll, and attendance remain with Employees. |
| `branches.staff_allocation.temporary_transfer_request` | Branches / Staff Allocation | Employees, Administration | Request effective-dated assignments without obtaining the other branch's roster. |
| `branches.branch_configuration.invoice_prefix` | Branches / Branch Configuration | Sales & Billing | Configure prefix only; Sales owns numbering and collision prevention. |
| `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Cash Handling, Sales | Provide allowed checkout methods; posting/settlement stays with consumers. |
| `branches.branch_configuration.service_mode` | Branches / Branch Configuration | Orders & Tables | Provide branch service-mode options; Orders owns order/table actions. |
| `inventory.stock_balance.available_to_transfer` | Inventory / Stock Balance | Branches / Stock Transfer | Check source-branch availability only; never query destination stock. |
| `branches.stock_transfer.confirm_receipt` | Branches / Stock Transfer | Inventory, Purchase, Suppliers | Record receiving-branch acceptance through Inventory; do not treat transfer as purchasing. |
| `branches.stock_transfer.receipt_discrepancy` | Branches / Stock Transfer | Returns & Refunds, Inventory | Route discrepancies safely without duplicating customer/supplier return logic. |
| `dashboard.overview.branch_sales_kpi` | Dashboard / Overview | Branches / Branch Performance | Reuse the local current-branch dashboard KPI, not multi-branch comparisons. |
| `reports.overview.branch_reports_navigation` | Reports & Analytics / Overview | Branches, Assets & Maintenance | Reports owns historical analysis and exports for the current branch. |
| `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance | Reuse Expenses' local branch aggregate; do not recalculate. |
| `customers.overview.branch_customer_summary` | Customers / Overview | Branches (Future Integration) | Keep customer identity and relationship logic in Customers, within this branch. |
| `credit.overview.branch_dues_summary` | Credit & Dues / Overview | Branches (Future Integration) | Credit owns balances, reminders, dues collection, and settlement; feature namespace requires verification. |
| `assets.overview.branch_asset_health` | Assets & Maintenance / Overview | Branches (Future Integration) | Assets owns branch equipment and maintenance details. |
| `suppliers.overview.branch_supplier_status` | Suppliers / Overview | Branches (Future Integration) | Suppliers/Credit own supplier data and dues; share permitted local branch summaries only. |
| `purchase.overview.branch_purchase_status` | Purchase / Overview | Branches (Future Integration) | Purchase owns resale/ingredient procurement; a transfer is not a purchase. |

### Ownership Clarifications

- **Stock Transfer:** `branches.stock_transfer.*` owns the transfer request lifecycle, authorization and addressed handoff. Inventory alone owns available stock, inbound/outbound stock movements, stock balances and ledger entries. A stock transfer is not a Purchase transaction.
- **Staff Allocation:** `branches.staff_allocation.*` owns branch placement and effective-dated transfer requests. Employees owns profiles, attendance, salary, incentives, and payroll.
- **Administration:** `administration.*` owns licensing, activation policy, device authorization, role/feature permissions, security/audit and centrally governed settings.
- **Dashboard and Reports:** Dashboard owns quick current-branch KPIs and privacy behavior; Reports owns deeper historical analysis and authorized exports. The POS never shows branch comparisons.
- **Credit & Dues:** `credit.*` is a *provisional future-owner namespace*. Customer/supplier dues, collection, reminders and settlement belong there, not in Branches; verify the final key and feature configuration first.
- **Other business modules:** Customers, Suppliers, Cash, Purchase, Orders, Expenses, Assets & Maintenance, and Returns & Refunds own their primary business logic. Branches consumes only permission-safe current-branch summaries or links.

## D. Open Decisions / Conflicts

1. Full verbatim text and final approved canonical feature names from all other 15 module conversations are not present in this repository. Their precise identifiers remain **Needs Verification**.
2. No `Functional Expectation.md` was present in other module folders when the v1.0.1 tree was inspected. Drafts in separate conversations, if any, remain **Needs Verification**.
3. The deployed module ID for Administration is `administration`. Whether older `admin.*` example keys were already registered remains **Needs Verification**; this document proposes `administration.*` consistently.
4. Canonical key names proposed for Dashboard, Employees, Inventory, Cash, Orders, Reports, and other consumer modules are not all confirmed against finalized owner documentation or the deployed feature catalog: **Needs Verification**.
5. The server-owned branch profile's create/edit/deactivate approval flow and supporting contract have not been confirmed for POS-originated requests: **Needs Verification**.
6. Safe central workflows for device reassignment, revocation, licensing updates, and activation rebind are not yet finalized: **Needs Verification**.
7. Exact staff limits for Mini/Silver/Gold/Diamond plans and effective-date handling for transfers need verification. Device limits and staff limits must not be conflated.
8. Cross-branch transfer message scope, offline handoff, receiving authorization, acknowledgements, conflict resolution, retries, and idempotency need separate approval: **Needs Verification**.
9. An early suggestion mentioned all-branch comparisons and rankings under Branch Performance. The later strict single-branch rule overrides this: comparison/ranking is **out of scope** for this POS; a future dedicated admin application is a separate project.
10. Precedence between centrally managed branch defaults and branch-local offline preferences has not been finalized: **Needs Verification**.
11. The exact shared privacy-lock contract for sensitive financial KPIs outside Dashboard is not yet verified: **Needs Verification**.
12. The hosted feature-group discussions include Credit, but the target branch currently has no `credit/` feature folder or confirmed matching screen. The final `credit.*` module/feature mapping remains **Needs Verification**.

**Decision status:** These items are not implicitly approved implementation choices. Schema, API contracts, permission precedence and inter-branch transfer data contracts belong to separate planning and approval phases.

## E. Source References and Verification Boundaries

### Files inspected on the existing `v1.0.1` branch

- [`.ai/AGENT_RULES.md`](../../../.ai/AGENT_RULES.md) — approved repository/branch restriction, reuse-first, file-change and commit rules.
- [`.ai/PROJECT_CONTEXT.md`](../../../.ai/PROJECT_CONTEXT.md) — project history and architectural decisions; its early implementation status is older than some current code, so the current source takes precedence.
- [`lib/app.dart`](../../app.dart) — module routing, SQLite-driven visibility and the absence of a dedicated Branches page.
- [`Branches.json`](../../core/database/Data%20Inject/Modules/Branches.json) — stable module ID `branches` and seed metadata.
- [`app_data_provider.dart`](../../core/common/app_data_provider.dart) — module, feature, and local branch-roster read paths.
- [`app_database.dart`](../../core/database/app_database.dart) — active tenant/branch context, branch-scoped roster/feature reads and server-owned branch identity.
- [`database_tables.dart`](../../core/database/database_tables.dart) — reviewed only to verify existing configuration naming; no SQL or schema definition is proposed here.
- [`system_sync.dart`](../../core/system_sync/system_sync.dart) — local application of centrally managed configuration and branch roster.
- [`sub_module_navigation.dart`](../../ui_kit/sub_module_navigation.dart) — reusable Overview-first and tab visibility/navigation behavior.
- [`administration_page.dart`](../administration/administration_page.dart), [`license_devices_page.dart`](../administration/license_devices_page.dart), [`access_security_page.dart`](../administration/access_security_page.dart) — Administration's existing UI ownership and pending controls.
- [`inventory_service.dart`](../inventory/inventory_service.dart) — local branch stock querying and Inventory ownership.
- [`activation_service.dart`](../../activation/activation_service.dart) — device/branch activation binding.

### Relevant project conversations

- **November 21, 2026 — Branches Module Development:** Seven initially discussed submodules: Overview, Branch Management, Device Management, Staff Allocation, Branch Configuration, Stock Transfer, and Branch Performance. Later single-branch isolation takes precedence over preliminary cross-branch ideas.
- **November 21, 2026 — Dashboard Module Overview:** One authorized device branch only; no cross-branch dashboards, reports or all-branches filters in POS.
- **November 21, 2026 — Shared Submodule Template:** Overview first, active tab scrolling, five-second inactivity behavior and proper title visibility.
- **November 19–21, 2026 — System Sync, Administration, Employees, Inventory & Stock, Reports & Analytics, Credit & Dues, Sales & Billing, Orders & Tables, Cash Handling, Returns & Refunds, Suppliers, Customers, Purchase, Expenses, and Assets & Maintenance:** Relevant module ownership discussions; unavailable complete transcripts and final deployed key names are marked **Needs Verification**, not treated as proven.
- [Previously shared Dashboard discussion link](https://chatgpt.com/s/t_6b012f4c23dc819195acb280e40001d0) — topic context only; full contents were not independently verified.
- **Target-branch tree inspection:** At the initial review there were no other module-level `Functional Expectation.md` documents in the checked branch; no other project files are modified by this document update.

## F. Document-Only Change Boundary

This file specifies **functional expectations only**. It does not authorize any change to Flutter/Dart code, tests, bundled JSON, SQLite or hosting schemas, API endpoints, feature flags, application structure, other branches or repositories. All future implementation work requires a separate explicit approval.
