# KALLAH POS — Cash Handling Module Functional Expectation

**Repository:** [mani-baskar/App_Kallah_POS](https://github.com/mani-baskar/App_Kallah_POS), branch `v1.0.1`  
**Output file:** `lib/features/cash/Functional Expectation.md`  
**Document type:** Functional expectation only; no approval to modify code, folders, configuration, schemas, API, or hosting.  
**Evidence baseline:** Reviewed target branch on November 21, 2026; branch state at document preparation was `d0233d975234b6131a8f4fa8650f80ed1b6e4d0e`.

## A. Module Overview

**Module name:** Cash Handling. **Existing module ID/folder:** `cash` / `lib/features/cash/`. **Purpose:** Establish complete accountability for physical money received, held, counted, handed over, transferred, deposited and disbursed by the activated branch. A cash movement is not itself a sale, purchase, expense, salary calculation, customer receivable allocation or return entitlement.

**Total submodules: 7 (Proposed); implemented Cash-specific submodules: 0.** The repository's Cash folder exists but contains only `.gitkeep`; no Cash page, Cash service or Cash-specific function permissions were verified. The seven submodule names below follow this conversation's Cash Handling scope. The older broader Cash & Payment Management discussion proposed ten sections, including digital settlement; those are historical reference, not approval to add tabs or code.

| # | Submodule | Proposed `module.submodule` visibility key | Verified Cash-specific implementation |
| --- | --- | --- | --- |
| 1 | Overview | `cash.overview` | None; Proposed or Future |
| 2 | Cash Register | `cash.register` | None; Proposed or Future |
| 3 | Cash In / Out | `cash.payments` | None; Proposed or Future |
| 4 | Shift & Handover | `cash.shifts` | None; Proposed or Future |
| 5 | Cash Reconciliation | `cash.reconciliation` | None; Proposed or Future |
| 6 | Cash Transfer & Deposit | `cash.transfers` | None; Proposed or Future |
| 7 | Reports & Audit | `cash.audit` | None; Proposed or Future |

**Existing shared / adjacent implementation verified:** `lib/core/database/Data Inject/Modules/Cash Handling.json` identifies enabled seed/preview module `cash`; `AppDataProvider.read('modules')` reads activated local `app_modules` when available, and `read('features')` exposes local feature snapshots; `AppDatabase` manages the encrypted local database and verified branch/device roster; `SystemSync` distributes system configuration while offline failures do not block billing. `SalesService` implements locally posted invoices and source-linked CASH `CONFIRMED` payment events, with UPI/CARD/BANK marked `PENDING`; `SalesPaymentsPage` provides collection UI. **These shared/external capabilities do not constitute implemented Cash pages, register counts, bank settlement, approval policies or Cash feature-level enforcement.**

### Status and namespace rules

- **Implemented:** exact capability was located in existing Dart code; any Implemented consumer item is still owned by its external module, not Cash.
- **Proposed:** agreed or necessary Cash workflow with no verified end-to-end Cash implementation or activation/permission wiring.
- **Future:** advanced function requiring a separate implementation decision, service contract, verified external evidence or shared integration.
- **Needs Verification:** uncertainty about an external reference, policy, key catalog or approval; not a fourth function-table status.
- The `cash` module ID is verified. The seven `cash.*` submodule keys and function keys are **proposed policy identifiers**, not evidence that current locally synchronized `app_features` already contains them. `cash.payments` is deliberately the **Cash In / Out** submodule's policy namespace because existing Sales, Credit, Purchase and Suppliers documents already cite `cash.payments.record_sale_collection` and `cash.payments.make_supplier_payment`. It is **not** an eighth Payments tab. The prior `cash.overview.current_shift_status` reference in Branches is preserved.
- Historical peer specifications sometimes label a logical `Cash Handling / Payments` owner. In this document that logical owner is reconciled as **Cash Handling / Cash In / Out** (policy namespace `cash.payments`); do not generate consumer-specific aliases for it. Final feature-catalog approval remains pending.

### Global visibility, authorization, custody and architecture contract

1. **Module visibility:** Activated local SQLite `app_modules` configuration for module `cash` is authoritative: `0` hides the module (drawer, shortcuts, routes and actions); `1` merely allows lower-level checks. Bundled JSON is seed/preview metadata, not the effective activated authority.
2. **Submodule visibility:** `cash.<submodule> = 0` hides/disables its tab, dashboard cards, direct navigation, quick actions and other entry points. `1` never overrides a denied function key or role/plan restriction.
3. **Function visibility:** Each `cash.<submodule>.<function>` key controls **all** buttons, menus, options, charts, actions and entry points for that same business function across every consumer. A `0` blocks both UI and direct/service invocation; `1` still requires actor, role, plan, device, tenant, active branch and business-state checks. Missing or unverified grants fail closed; display appropriate access-restriction/upgrade guidance.
4. **One canonical owner:** A consumer renders or calls the owner function using the **same canonical key**, not `sales.*` / `expenses.*` / `returns.*` duplicates. Sales owns invoice issue and its existing confirmed sale-linked collection source; Cash's future `cash.payments.record_sale_collection` consumes that source to update till custody **once**, not collect a second payment. Credit owns receivable/payable balances and allocations, Returns owns refund eligibility and approval, Employees owns payroll and attendance, Expenses owns expense recognition, Purchase owns supplier invoice, Suppliers owns supplier identity, and Reports owns long-period analytics.
5. **Local offline-first:** All operational reads, calculations, custody actions, approvals, exceptions and writes use the shared local encrypted SQLite and succeed without live hosting. Hosting may provide backup, synchronization/relay and centrally managed configuration distribution only; it must never be a live operational processing dependency. Never create a separate Cash database or independent local store.
6. **Strict single-branch scope:** Resolve the activated, authorized `branch_id` and tenant/device binding from local identity before every Cash view, report, lookup, movement, approval, export, reference and sync item. **Never** display, join, import or replicate another branch's sales, cash, stock, staff, payments or financial operations; no cross-branch filter or overview. Exceptional inter-branch physical-cash transfer needs a separately approved addressed handoff contract (Future Integration) and must not become multi-branch reporting.
7. **Physical versus digital money:** The register contains **only physical cash**. A pending UPI/card/bank claim, bank deposit intention, supplier collection-person claim, or customer promise is **not** confirmed cash or bank settlement. An accepted cash receipt changes drawer custody once; transferring that same cash from drawer to safe must not count as new income or expense.
8. **Lifecycle and integrity:** Prevent duplicate/negative/over-amount movements, double taps, overlapping custodians, closed-session posting, approval bypass and sync replay. Keep source IDs, register/session/custodian identity, time, reason and immutable audit history. Correct posted events through approved compensating actions, not destructive edits.
9. **Reuse-first boundary:** A future implementation must reuse `AppDataProvider`, `AppDatabase`, existing `SalesService` collection events, approved shared navigation/permissions, common UI and shared sync. No new file or folder is authorized by this expectation document.
10. **Sensitive money and people:** Show only what the current role/plan may access; mask amounts where required, protect cashier identity, require approvals for high-risk adjustments and retain accountability independently of staff attendance.
11. **No schema design here:** This document intentionally excludes SQLite/hosting table assumptions, column design, SQL, CREATE/ALTER statements, migration plans and API implementation contracts. Those belong to a separate approved planning phase.

## B. Submodule Functional Tables

### 1. Overview

**Purpose:** Present a controlled, current-branch operational picture of physical cash custody without re-calculating invoice revenue, credit balances or full historical analytics.  
**Display items:** Opening cash, confirmed cash received, confirmed cash paid out, expected cash, counted cash, variance, drawer/shift status, pending approvals, recent cash movement and alerts.  
**Submodule visibility key:** `cash.overview` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash overview | Load the current branch's permitted cash snapshot with an appropriate masking policy. | `cash.overview.open` | Cash Handling / Overview | Dashboard; Branches | Authorized active branch and register/session summaries -> read-only cash cards. | Proposed |
| Opening cash total | Show signed-off opening float from current open session(s), not sales revenue. | `cash.overview.opening_cash` | Cash Handling / Overview | Cash Register; Dashboard | Confirmed opening count -> aggregate opening cash. | Proposed |
| Confirmed cash in | Aggregate physical receipts actually acknowledged by a permitted drawer or safe. | `cash.overview.cash_in_summary` | Cash Handling / Overview | Sales; Credit & Dues; Reports | Source-linked confirmed CASH movements -> cash-in total; pending UPI excluded. | Proposed |
| Confirmed cash out | Aggregate physically disbursed money separately from incurred expenses or authorized-but-unpaid obligations. | `cash.overview.cash_out_summary` | Cash Handling / Overview | Expenses; Returns & Refunds; Purchase | Source-linked cash payments -> outflow total. | Proposed |
| Expected cash balance | Show locally derived opening float plus accepted cash in minus accepted cash out and custody transfers, without double counting. | `cash.overview.expected_balance` | Cash Handling / Overview | Reconciliation; Dashboard | Opening count + committed physical movements -> expected custody balance. | Proposed |
| Last accepted physical count | Show the latest authorized counted amount and its timestamp; never fabricate a count from sales. | `cash.overview.actual_balance` | Cash Handling / Overview | Reconciliation; Branches | Accepted denomination count -> counted cash display. | Proposed |
| Cash shortage or excess | Show expected versus counted difference with status, not an automatic write-off. | `cash.overview.variance_summary` | Cash Handling / Overview | Reconciliation; Reports | Expected and counted amounts -> short/excess indicator; approvals remain separate. | Proposed |
| Current cash shift status | Show the register's open, counting, handover or closed state as an owner-gated summary. | `cash.overview.current_shift_status` | Cash Handling / Overview | Branches / Branch Performance; Employees; Dashboard | Local current-branch cash session -> read-only shift state. | Proposed |
| Pending cash approvals | Show exceptional payout, correction, variance and reopen decisions awaiting authorized reviewers. | `cash.overview.pending_approvals` | Cash Handling / Overview | Administration; Cash Register | Local pending approval requests -> filtered queue; no automatic approval. | Proposed |
| Recent cash activity | Show source-linked time, cashier, register, direction and amount for recent authorized local movements. | `cash.overview.recent_movements` | Cash Handling / Overview | Sales; Expenses; Returns & Refunds | Accepted local cash movement sources -> compact timeline. | Proposed |
| Drawer cash threshold warning | Warn when expected or confirmed cash in a drawer crosses a configured limit; warning does not move cash. | `cash.overview.cash_limit_alert` | Cash Handling / Overview | Cash Register; Administration | Locally approved drawer threshold + expected cash -> action alert. | Proposed |
| Multi-drawer overview | Show totals by currently authorized register without mixing cash across different branches. | `cash.overview.multi_register_snapshot` | Cash Handling / Overview | Cash Register; Reports | Future multiple-drawer sessions -> grouped current-branch figures. | Future |

### 2. Cash Register

**Purpose:** Control the physical till/drawer lifecycle, opening float, cashier accountability and one active custodian at a time.  
**Display items:** Register name, cashier, opening amount, denomination check, current shift, custody location, expected balance, opening/closing history, drawer warnings and lock state.  
**Submodule visibility key:** `cash.register` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash register workspace | Show permitted register(s), current custody and available open/close actions for this branch. | `cash.register.open` | Cash Handling / Cash Register | Cash Overview; Employees | Current branch register/session state -> drawer list and controls. | Proposed |
| Register list | Identify only the active branch's logical drawers or tills; avoid an all-branches picker. | `cash.register.register_list` | Cash Handling / Cash Register | Cash Overview; Administration | Authorized local register identities -> filtered drawer selector. | Proposed |
| Assign register cashier | Associate an eligible on-duty staff member to a cash session without editing the Employees roster. | `cash.register.assign_cashier` | Cash Handling / Cash Register | Employees / Staff Directory; Shift & Handover | Employees' branch-authorized roster -> cash custody assignment. | Proposed |
| Open drawer session | Start a uniquely attributable cash session after checking role, prior state and approved opening count. | `cash.register.open_register` | Cash Handling / Cash Register | Sales / New Billing; Shift & Handover | Authorized cashier + register + opening float -> locally active session. | Proposed |
| Record opening float | Capture a signed-off physical amount, optionally with denomination detail, before cash movements. | `cash.register.set_opening_float` | Cash Handling / Cash Register | Cash Reconciliation; Cash Overview | Counted opening money -> opening session amount and audit. | Proposed |
| Register availability status | Show open, temporarily suspended, counting, handover or closed states distinctly. | `cash.register.register_status` | Cash Handling / Cash Register | Sales; Branches | Local state transitions -> enabled/disabled controls. | Proposed |
| Drawer expected cash | Read the single canonical expected-balance calculation, not a second sales total. | `cash.register.register_expected_balance` | Cash Handling / Cash Register | Overview; Reconciliation | Current session accepted movement references -> displayed expected drawer cash. | Proposed |
| Prevent conflicting active custodians | Reject duplicate starts, concurrent ownership or ambiguous physical drawer assignments. | `cash.register.prevent_concurrent_custody` | Cash Handling / Cash Register | Employees; Administration | Open-session validation + identity -> reject or allow atomic transition. | Proposed |
| Temporarily suspend drawer | Prevent new till movements without presenting a suspended till as closed and counted. | `cash.register.suspend_register` | Cash Handling / Cash Register | Sales; Shift & Handover | Authorized suspension and reason -> session gate and audit. | Proposed |
| Close register after count | Require a valid reconciliation and authorized handover/closure before finalizing a session. | `cash.register.close_register` | Cash Handling / Cash Register | Shift & Handover; Reconciliation | Completed count + variance decision -> state closure. | Proposed |
| Register lifecycle history | Read each register's opening, changes of custody, suspensions and closures. | `cash.register.register_history` | Cash Handling / Cash Register | Reports & Audit; Administration | Source-linked session audit -> timeline. | Proposed |
| Multiple cash drawers | Permit distinct drawer identities/custodians within one branch when configuration is approved. | `cash.register.multiple_drawers` | Cash Handling / Cash Register | Cash Overview; Employees | Future drawer configuration + concurrent session policy -> drawer-specific custody. | Future |
| Physical drawer control | Connect supported receipt-printer or hardware drawer controls without allowing hardware events to bypass accounting. | `cash.register.drawer_hardware_integration` | Cash Handling / Cash Register | Administration / Business Settings | Future approved hardware adapter -> open pulse; audit remains local. | Future |

### 3. Cash In / Out

**Purpose:** Maintain the auditable custody-movement interface for money actually received or paid, with source-linked integrations. Preserve the existing provisional `cash.payments` namespace cited by other module specifications.  
**Display items:** Cash In, Cash Out, amount, cash source/destination, reason, cashier, linked invoice/refund/expense/payroll/supplier payment, evidence, approval, verification state and movement history.  
**Submodule visibility key:** `cash.payments` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash movement workspace | Display permitted new cash in/out and owner-linked money movements, separated from noncash claims. | `cash.payments.open` | Cash Handling / Cash In / Out | Overview; Reports & Audit | Active branch register and verified source references -> movement form and list. | Proposed |
| Manual cash addition | Accept a justified physical cash top-up with source, amount and authorization; never invent a sale. | `cash.payments.manual_cash_in` | Cash Handling / Cash In / Out | Cash Register; Overview | Validated external/personal cash source + count -> register movement and audit. | Proposed |
| Manual cash removal | Record physically removed cash with reason, destination, sufficient available cash and required approval. | `cash.payments.manual_cash_out` | Cash Handling / Cash In / Out | Cash Register; Overview | Approved withdrawal intent + real disbursement -> single cash-out movement. | Proposed |
| Petty cash withdrawal | Link petty cash disbursement to the Expense owner's business reason without duplicating the expense document. | `cash.payments.petty_cash_payout` | Cash Handling / Cash In / Out | Expenses; Reports & Audit | Approved expense or cash-advance reference -> physical payout; Expenses owns classification. | Proposed |
| Owner cash withdrawal | Record owner drawings distinctly from operating expenses and supplier settlements. | `cash.payments.owner_withdrawal` | Cash Handling / Cash In / Out | Administration; Reports | Authorized owner request + physical payout -> auditable withdrawal. | Proposed |
| Sale cash collection custody bridge | Recognize already-confirmed Sales cash receipts in the assigned drawer exactly once; never re-run SalesService.collect or create a second sale payment. | `cash.payments.record_sale_collection` | Cash Handling / Cash In / Out | Sales / Payments & Credit; Dashboard | `sales.payments.record_cash_collection` confirmed source -> one Cash register movement/ref; idempotent replay. | Future |
| Supplier cash disbursement | Disburse approved supplier payments with evidence; Credit owns the payable allocation and Purchase owns supplier invoices. | `cash.payments.make_supplier_payment` | Cash Handling / Cash In / Out | Purchase / Purchase Invoices; Suppliers / Supplier Credit & Ledger; Credit & Dues | Supplier payable/source reference -> authorized physical payout -> single Credit allocation handoff. | Future |
| Expense cash payment | Record a real expense payout only after Expenses provides an approved, source-referenced payment intent. | `cash.payments.record_expense_cash_payment` | Cash Handling / Cash In / Out | Expenses; Reports & Audit | Expenses-approved document -> cash-out; expense recognition remains in Expenses. | Future |
| Payroll cash payout | Record cash salary/advance disbursement against finalized Employees payroll evidence; never calculate payroll here. | `cash.payments.record_salary_cash_payment` | Cash Handling / Cash In / Out | Employees / Salary & Payroll; Expenses | Approved payroll obligation -> cash movement; Employees owns payslip and deductions. | Future |
| Cash refund payout | Deduct physically returned cash only from an authorized Returns-owned refund case and never refund twice. | `cash.payments.record_refund_cash_payout` | Cash Handling / Cash In / Out | Returns & Refunds / Refund Management; Sales | `returns.refunds.process_refund` result + approved tender -> one outgoing custody event. | Future |
| Customer advance receipt | Hold genuinely received unapplied cash distinct from invoice revenue until Credit allocates it. | `cash.payments.record_customer_advance` | Cash Handling / Cash In / Out | Customers; Credit & Dues; Sales | Verified received cash -> unapplied receipt source; Credit owns later allocation. | Future |
| Reason and payout evidence | Require meaningful reason, actor and source/evidence for manual movements and sensitive payouts. | `cash.payments.payment_reason_evidence` | Cash Handling / Cash In / Out | Administration; Reports & Audit | Movement intent + actor + optional attachment reference -> auditable event. | Proposed |
| Prevent unsupported negative drawer | Require sufficient registered cash for payouts or an authorized, explicit exception; never silently overdraft a drawer. | `cash.payments.cash_availability_check` | Cash Handling / Cash In / Out | Cash Register; Reconciliation | Expected available custody + pending actions -> allow or reject payout. | Proposed |
| Exactly-once source posting | Deduplicate double taps, retries and later sync by source business event and cash direction. | `cash.payments.movement_idempotency` | Cash Handling / Cash In / Out | Sales; Returns & Refunds; Expenses; Credit & Dues | Immutable source identity -> at most one accepted custody movement. | Proposed |
| Keep pending digital payments out of cash | Never treat customer-entered UPI/card/bank references as physical drawer cash or confirmed bank funds. | `cash.payments.pending_noncash_separation` | Cash Handling / Cash In / Out | Sales / Payments & Credit; Credit & Dues | Pending/confirmed tender types -> separate payment status and physical cash aggregate. | Proposed |
| Compensating cash correction | Request a controlled correcting entry for an erroneous money movement without deleting history. | `cash.payments.reversal_request` | Cash Handling / Cash In / Out | Reconciliation; Reports & Audit | Original movement + reason + approval -> compensating transaction and audit. | Future |

### 4. Shift & Handover

**Purpose:** Track cashier-to-cashier/manager physical-cash custody, independently of Employees attendance or payroll shift calculation.  
**Display items:** Assigned cashier, shift start/end, register, expected and counted cash, handover amount, giver/receiver acknowledgements, discrepancies, outstanding approvals and finalized state.  
**Submodule visibility key:** `cash.shifts` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash shift workspace | Show active branch drawer shifts and permitted custody transitions. | `cash.shifts.open` | Cash Handling / Shift & Handover | Employees; Overview | Active cash sessions + authorized staff -> shift panel. | Proposed |
| Start cash shift | Establish responsible cashier, register, time and signed-off opening custody. | `cash.shifts.start_cash_shift` | Cash Handling / Shift & Handover | Cash Register; Employees | Verified staff identity + register open -> cash session start. | Proposed |
| End cash shift | Initiate counting/closing, not automatically end Employees attendance or book a payment. | `cash.shifts.end_cash_shift` | Cash Handling / Shift & Handover | Reconciliation; Employees | Active session -> counting state and pending handover. | Proposed |
| Cashier-to-register roster | Show which authorized cashier holds each current-branch drawer. | `cash.shifts.cashier_assignment_view` | Cash Handling / Shift & Handover | Employees / Attendance & Shifts; Administration | Employees staff roster + current cash-session custodian -> accountable assignment. | Proposed |
| Prepare custody handover | Freeze relevant movement window and calculate handover expectation; keep ownership with giver until accepted. | `cash.shifts.prepare_handover` | Cash Handling / Shift & Handover | Cash Register; Reconciliation | Current session and physical count -> handover draft. | Proposed |
| Count handover cash | Capture actual handed-over physical denominations, not just calculated sales payments. | `cash.shifts.handover_cash_count` | Cash Handling / Shift & Handover | Reconciliation; Reports & Audit | Outgoing cashier count + denomination breakdown -> handover amount. | Proposed |
| Receiver acknowledgement | Require eligible receiving cashier/manager to acknowledge amount or dispute it before custody transfers. | `cash.shifts.handover_receiver_acceptance` | Cash Handling / Shift & Handover | Employees; Cash Register | Giver evidence + receiver verification -> accepted custody transition. | Proposed |
| Handover difference resolution | Record rejected or short handovers, reason and reviewer before closing responsibility. | `cash.shifts.handover_discrepancy` | Cash Handling / Shift & Handover | Reconciliation; Administration | Count mismatch -> exception workflow; no silent balance rewrite. | Proposed |
| Unclosed cash shift alert | Warn on unexpected open sessions and block conflicting replacement ownership. | `cash.shifts.incomplete_shift_warning` | Cash Handling / Shift & Handover | Overview; Branches | Unfinished cash sessions -> warning and controlled recovery path. | Proposed |
| Close-boundary protection | Deny normal payments against closed sessions and route legitimate late events through approved audit adjustments. | `cash.shifts.restrict_post_close_movements` | Cash Handling / Shift & Handover | Sales; Expenses; Returns & Refunds | Session state + timestamp + actor -> deny or route approved exception. | Proposed |
| Cash shift history | Show handover participants, accepted cash and variance decisions with immutable references. | `cash.shifts.shift_handover_history` | Cash Handling / Shift & Handover | Reports & Audit; Employees | Current branch custody events -> read-only history. | Proposed |
| Emergency cashier reassignment | Allow exceptional documented reassignment when original cashier is unavailable, with elevated approval. | `cash.shifts.emergency_reassignment` | Cash Handling / Shift & Handover | Administration / Access & Security | Incomplete shift + manager validation -> supervised custody recovery. | Future |
| Cross-device custody conflict handling | Resolve late-sync conflicting handovers without silently transferring custody twice. | `cash.shifts.offline_handover_conflict_resolution` | Cash Handling / Shift & Handover | System Sync; Administration | Competing locally committed handover events -> audited exception resolution. | Future |

### 5. Cash Reconciliation

**Purpose:** Compare real physical cash against expected custody, document discrepancies and control close-out independently of sales posting.  
**Display items:** Denomination grid (₹500, ₹200, ₹100, ₹50, ₹20, ₹10 and locally applicable notes/coins), expected cash, actual count, shortage/excess, blind count status, reviewer, reason, approval and close-out evidence.  
**Submodule visibility key:** `cash.reconciliation` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash reconciliation workspace | Open only eligible current-branch sessions and show close-out steps based on permission. | `cash.reconciliation.open` | Cash Handling / Cash Reconciliation | Cash Register; Shift & Handover | Local open sessions -> reconciliation workflow. | Proposed |
| Denomination cash count | Calculate counted total from entered notes/coins; allow supported denominations without hardcoding only notes. | `cash.reconciliation.denomination_count` | Cash Handling / Cash Reconciliation | Shift & Handover; Reports & Audit | Cashier physical counts -> counted cash evidence. | Proposed |
| Blind cash closing | Optionally conceal expected balance from the counting cashier until a committed count is submitted. | `cash.reconciliation.blind_cash_closing` | Cash Handling / Cash Reconciliation | Cash Register; Administration | Authorized policy -> masked expectation -> sealed count. | Proposed |
| Expected cash at cut-off | Calculate a reproducible, one-time snapshot of opening float and accepted in/out movements up to an explicit cut-off. | `cash.reconciliation.expected_cash_calculation` | Cash Handling / Cash Reconciliation | Overview; Shift & Handover | Canonical session movements -> expected count at cut-off. | Proposed |
| Confirm actual count | Record signed physical count with actor and timestamp before showing variance or accepting it. | `cash.reconciliation.actual_count_confirmation` | Cash Handling / Cash Reconciliation | Overview; Shift & Handover | Denomination detail + cashier confirmation -> immutable count evidence. | Proposed |
| Shortage/excess detection | Compute actual minus expected; label short/excess/zero accurately. | `cash.reconciliation.variance_detection` | Cash Handling / Cash Reconciliation | Overview; Reports & Audit | Confirmed count - expected snapshot -> variance; no automatic adjustment. | Proposed |
| Variance explanation | Require a reason, affected session and responsible actor for any nonzero discrepancy. | `cash.reconciliation.variance_reason` | Cash Handling / Cash Reconciliation | Administration; Reports & Audit | Exception reason -> append-only variance case. | Proposed |
| Approve or reject variance | Route material discrepancy to authorized Manager/Owner review; prevent self-approval where required. | `cash.reconciliation.variance_approval` | Cash Handling / Cash Reconciliation | Administration / Access & Security; Reports & Audit | Pending variance + policy/role -> decision and audit. | Proposed |
| Request controlled recount | Support a documented second count without deleting the first sealed count. | `cash.reconciliation.recount_request` | Cash Handling / Cash Reconciliation | Cash Register; Shift & Handover | Reviewer request -> separate recount evidence and comparison. | Proposed |
| Seal reconciliation result | Finalize expected, actual, variance and reviewer result and block unaudited edits. | `cash.reconciliation.reconciliation_lock` | Cash Handling / Cash Reconciliation | Cash Register; Shift & Handover | Accepted count and approvals -> locked cash-session closure. | Proposed |
| End-of-day till closing | Confirm all eligible drawers are counted and closed; do not imply that supplier dues or pending digital receipts are settled. | `cash.reconciliation.end_of_day_cash_close` | Cash Handling / Cash Reconciliation | Overview; Reports & Audit | Current branch register closure states -> local daily cash close status. | Proposed |
| Post-close correction request | Use explicit correction/approval workflow for later discovered count errors rather than editing sealed totals. | `cash.reconciliation.adjustment_after_close` | Cash Handling / Cash Reconciliation | Administration; Reports & Audit | Sealed reconciliation + documented error -> proposed compensating adjustment. | Future |
| Reconciliation exceptions | Surface missing count, disputed handover, negative drawer or unexplained variance for review. | `cash.reconciliation.reconciliation_exception_queue` | Cash Handling / Cash Reconciliation | Overview; Administration | Local session validations -> open exception queue. | Proposed |
| Prevent duplicate close-out | Reject duplicate and late-synced reconciliation submissions for an already sealed session. | `cash.reconciliation.reconciliation_replay_guard` | Cash Handling / Cash Reconciliation | System Sync; Cash Register | Stable session/reconciliation identity -> idempotent close status. | Proposed |

### 6. Cash Transfer & Deposit

**Purpose:** Track intra-branch physical cash custody between drawer, manager, safe and bank deposit stages while separating intended deposits from confirmed deposits.  
**Display items:** Source location, destination location, transfer amount, handover parties, reason, vault/safe balance, bank/deposit reference, submitted/confirmed states, receipt evidence and exceptions.  
**Submodule visibility key:** `cash.transfers` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash transfer workspace | Display current branch's drawer-to-safe and bank-deposit custody workflows. | `cash.transfers.open` | Cash Handling / Cash Transfer & Deposit | Cash Register; Overview | Authorized location/session custody -> transfer list and actions. | Proposed |
| Cashier-to-manager pickup | Record sealed cash pickup with giver/receiver acknowledgement and supporting count. | `cash.transfers.drawer_to_manager` | Cash Handling / Cash Transfer & Deposit | Shift & Handover; Reports & Audit | Drawer custody -> manager custody; one paired transfer. | Proposed |
| Manager-to-safe transfer | Move confirmed physical custody from authorized staff to branch safe without creating income or expense. | `cash.transfers.manager_to_safe` | Cash Handling / Cash Transfer & Deposit | Reconciliation; Overview | Verified pickup + safe receipt -> custody reclassification. | Proposed |
| Safe-to-register float replenishment | Transfer previously accounted money back into an open register without creating sale income. | `cash.transfers.safe_to_drawer` | Cash Handling / Cash Transfer & Deposit | Cash Register; Overview | Safe custody + drawer receipt -> balanced physical transfer. | Proposed |
| Approve sensitive custody transfer | Require permitted Manager/Owner decision for threshold or exceptional transfers. | `cash.transfers.transfer_approval` | Cash Handling / Cash Transfer & Deposit | Administration; Reports & Audit | Transfer request + local role/policy -> decision. | Proposed |
| Two-party transfer confirmation | Require both sender and receiver to accept amount before marking physical handover complete. | `cash.transfers.transfer_dual_confirmation` | Cash Handling / Cash Transfer & Deposit | Shift & Handover; Cash Register | Transfer intent + two acknowledgements -> accepted custody transfer. | Proposed |
| Safe balance visibility | Show controlled safe-on-hand amount separately from drawer cash and deposited bank funds. | `cash.transfers.safe_cash_balance` | Cash Handling / Cash Transfer & Deposit | Overview; Reconciliation | Accepted branch safe movements -> current safe custody. | Proposed |
| Prepare bank deposit | Reserve a verified amount for bank deposit while leaving bank-cleared status unconfirmed. | `cash.transfers.bank_deposit_request` | Cash Handling / Cash Transfer & Deposit | Overview; Reports & Audit | Safe/manager custody + deposit intent -> pending deposit reference. | Proposed |
| Confirm bank deposit evidence | Mark physical handover at bank and retain slip/reference; do not assert bank clearing from manual text alone. | `cash.transfers.bank_deposit_confirmation` | Cash Handling / Cash Transfer & Deposit | Reports & Audit; Administration | Slip/hand-over evidence -> deposited-pending-verification state. | Proposed |
| Bank-cleared deposit verification | Only a separately authorized bank evidence source may establish final bank-cleared status. | `cash.transfers.bank_settlement_verification` | Cash Handling / Cash Transfer & Deposit | Reports & Analytics; Administration | Future bank statement or verified provider evidence -> confirmed settlement. | Future |
| Deposit status timeline | Distinguish prepared, in transit, submitted, rejected and verified stages and associated cash custody. | `cash.transfers.deposit_tracking` | Cash Handling / Cash Transfer & Deposit | Overview; Reports & Audit | Deposit state changes -> traceable timeline. | Proposed |
| Failed/missing deposit exception | Route rejected, missing or short deposits to supervised investigation; never silently create revenue. | `cash.transfers.deposit_reversal_or_loss` | Cash Handling / Cash Transfer & Deposit | Administration; Reconciliation | Deposit discrepancy + original references -> controlled incident and correction. | Future |
| Exceptional inter-branch cash handoff | Represent a separately approved physical cash handoff only through an addressed, authorized transfer contract; no viewing or importing another branch's operations. | `cash.transfers.interbranch_cash_handoff` | Cash Handling / Cash Transfer & Deposit | Branches; Future Integration | Future minimal transfer envelope -> authorized destination acknowledgement; no foreign branch financial data. | Future |

### 7. Reports & Audit

**Purpose:** Provide transaction-level accountability, cash book and operational exception review; leave broad historical trend analytics, profitability and enterprise reporting to Reports & Analytics.  
**Display items:** Daily cash book, drawer/cashier movement list, daily custody opening/closing, shortages, overages, deposit chain, approval changes, actor, timestamps, source references, filters and authorized exports.  
**Submodule visibility key:** `cash.audit` (Proposed). A `0` must hide/disable this section and every related entry point; a `1` still requires each canonical function's individual permission and underlying role, plan and branch checks.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Cash audit workspace | Show operational cash logs for only the device's activated branch. | `cash.audit.open` | Cash Handling / Reports & Audit | Administration; Reports & Analytics | Local branch cash events -> permission-scoped audit view. | Proposed |
| Daily cash book | Show opening balance, physical in/out by source, internal custody transfers and closing balance without treating internal moves as net revenue. | `cash.audit.daily_cash_book` | Cash Handling / Reports & Audit | Reports & Analytics; Dashboard | Local source-linked cash movements -> date-specific cash book. | Proposed |
| Cash movement history | List original source, reason, amount, direction, actor, session and current status with no destructive editing. | `cash.audit.movement_history` | Cash Handling / Reports & Audit | Sales; Expenses; Purchase; Returns & Refunds | Cash custody events -> auditable search results. | Proposed |
| Cashier accountability statement | Show cash handled per cashier/session, including accepted handovers, shortages and approvals. | `cash.audit.cashier_statement` | Cash Handling / Reports & Audit | Employees; Administration | Shift custody + movements + counts -> cashier statement. | Proposed |
| Cash shortage/excess history | List variance cases and approval state without booking shortages as Expenses automatically. | `cash.audit.shortage_history` | Cash Handling / Reports & Audit | Reconciliation; Reports & Analytics | Sealed reconciliation + variance decisions -> exception history. | Proposed |
| Drawer lifecycle audit | Inspect a drawer's opening float, custodian changes, close-out and related transfers. | `cash.audit.register_history` | Cash Handling / Reports & Audit | Cash Register; Administration | Local session transitions -> register timeline. | Proposed |
| Approval and exception audit | Show who requested, approved, rejected or corrected sensitive cash movements. | `cash.audit.payout_approval_history` | Cash Handling / Reports & Audit | Administration; Reports & Analytics | Authorization events -> immutable chronological evidence. | Proposed |
| Open originating business document | Navigate to the owner module's permitted invoice, expense, refund, supplier payment or payroll record; do not duplicate edits. | `cash.audit.source_link_navigation` | Cash Handling / Reports & Audit | Sales; Expenses; Returns & Refunds; Purchase; Employees | Cash source reference -> owner-gated detail screen. | Proposed |
| Operational cash filters | Filter by session, cashier, register, movement type, status and local date range. | `cash.audit.operational_filters` | Cash Handling / Reports & Audit | Reports & Analytics; Cash Register | Branch-scoped cash log -> read-only filtered view. | Proposed |
| Export cash book | Generate access-controlled branch-only cash book or register log after privacy masking and export permission checks. | `cash.audit.cash_record_export` | Cash Handling / Reports & Audit | Administration; Reports & Analytics | Local audited rows -> optional customer-controlled export. | Future |
| Audit integrity warnings | Flag missing source references, mismatched custody handoffs or duplicated cash-event identity for investigation. | `cash.audit.audit_integrity_checks` | Cash Handling / Reports & Audit | Reconciliation; System Sync | Local source/custody consistency review -> exceptions, not silent auto-fixes. | Proposed |
| Financial privacy protection | Mask sensitive cash amounts until authorized unlock and re-mask on timeout/background, reusing Dashboard's privacy policy when available. | `cash.audit.protected_financial_view` | Cash Handling / Reports & Audit | Dashboard; Administration | Common privacy/access state -> masked cards and exports. | Future |
| History retention and correction | Preserve documented corrections, legal/audit retention and event linkage instead of deleting posted cash records. | `cash.audit.retention_and_correction` | Cash Handling / Reports & Audit | Administration; Reports & Analytics | Original events + compensating entries -> durable audit trail. | Future |
| Detailed analytics handoff | Send scoped audited cash-book evidence to Reports & Analytics without implementing independent P&L, multi-branch reports or cash forecasts here. | `cash.audit.report_handoff` | Cash Handling / Reports & Audit | Reports & Analytics | Cash-owned local report facts -> Reports-owned analytical presentation. | Future |

### Cross-owned functions displayed or invoked by Cash Handling

The following are **not new Cash-owned functions**, and they retain the owner-module keys already present in related documents. They are external references, not additional Cash submodules. Their status describes the identified owner capability, not a working Cash integration.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Sales cash receipt source | Reuse the existing verified posted-sale cash collection source rather than creating a second sale payment. | `sales.payments.record_cash_collection` | Sales & Billing / Payments & Credit | Cash In / Out; Overview; Reconciliation | `SalesService.collect` / sale posting -> confirmed Sales payment -> future Cash custody bridge. | Implemented |
| Noncash sale claim source | Display unverified UPI/card/bank intent distinctly from cash, following existing Sales semantics. | `sales.payments.record_pending_non_cash` | Sales & Billing / Payments & Credit | Cash In / Out; Overview | Existing Sales pending claim -> pending noncash presentation; no cash movement. | Implemented |
| Verify external payment | Reuse Sales' owner-approved verification contract before an external sale claim is counted as confirmed payment. | `sales.payments.verify_external_payment` | Sales & Billing / Payments & Credit | Cash In / Out; Credit & Dues | Approved future evidence -> confirmed source; not automatically drawer cash. | Future |
| Customer payment allocation | Display Credit's allocation status; Cash supplies receipt evidence but cannot independently settle dues. | `credit.collections.allocate_customer_payment` | Credit & Dues / Collections & Payments | Cash In / Out; Customers; Reports | Verified receipt -> Credit allocation exactly once. | Proposed |
| Customer advance allocation | Route a verified advance to Credit for later invoice allocation. | `credit.collections.allocate_customer_advance` | Credit & Dues / Collections & Payments | Cash In / Out; Customers | Cash receipt evidence -> future Credit allocation, not a new sale. | Future |
| Supplier payment allocation | Consume Credit's single accepted supplier-payable allocation after Cash confirms disbursement. | `credit.settlements.allocate_supplier_payment` | Credit & Dues / Adjustments & Recovery | Cash In / Out; Purchase; Suppliers | Confirmed cash payout -> Credit allocation once. | Future |
| Refund approval and processing | Use the Returns-owned refund lifecycle to authorize payment; Cash only controls physical payout. | `returns.refunds.process_refund` | Returns & Refunds / Refund Management | Cash In / Out; Reconciliation | Approved return entitlement -> refund execution -> cash movement evidence. | Proposed |
| Original permitted payment methods | Read the branch's permitted tender methods without copying its branch-configuration function. | `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Cash In / Out; Sales | Local authorized payment-method policy -> display/validation. | Proposed |
| Sensitive finance masking | Reuse Dashboard's privacy gating rather than creating a competing privacy-unlock contract. | `dashboard.overview.financial_privacy_guard` | Dashboard / Overview | Overview; Reports & Audit | Shared privacy/unlock state -> masked monetary widgets. | Future |

## C. Cross-Module Dependency Matrix

The matrix documents unique owner-to-consumer interaction contracts, **not** new module keys. A listed `cash.*` key always keeps its one Cash owner, even where displayed elsewhere.

| Canonical Function Key | Function Owner | Consumers | Expected Interaction |
| --- | --- | --- | --- |
| `cash.overview.current_shift_status` | Cash / Overview | Branches / Branch Performance; Dashboard | Current-branch drawer status only; no closing from consumer. |
| `cash.overview.expected_balance` | Cash / Overview | Dashboard; Reconciliation | Physical expected cash figure; not invoiced revenue or bank balance. |
| `cash.overview.cash_in_summary` | Cash / Overview | Dashboard; Reports | Confirmed physical cash in, excluding pending digital payments. |
| `cash.overview.cash_out_summary` | Cash / Overview | Dashboard; Reports | Physical payouts only; not all Expense records. |
| `cash.overview.variance_summary` | Cash / Overview | Dashboard; Administration | Read-only shortage/excess indicator and review state. |
| `cash.register.assign_cashier` | Cash / Cash Register | Employees; Administration | Consume authorized staff roster; do not edit employment/attendance. |
| `cash.register.open_register` | Cash / Cash Register | Sales; Employees | Open a controlled drawer session before cash custody actions. |
| `cash.register.close_register` | Cash / Cash Register | Shift & Handover; Reconciliation | Requires sealed count and approvals; do not rewrite Sales. |
| `cash.payments.record_sale_collection` | Cash / Cash In / Out | Sales / Payments & Credit; Reports | Once-only Cash custody projection from already-confirmed Sales receipt. |
| `sales.payments.record_cash_collection` | Sales / Payments & Credit | Cash In / Out; Credit & Dues | Existing Sales source; do not collect again in Cash. |
| `sales.payments.record_pending_non_cash` | Sales / Payments & Credit | Cash In / Out; Credit & Dues | Keep pending external tender outside physical drawer. |
| `sales.payments.verify_external_payment` | Sales / Payments & Credit | Cash In / Out; Credit & Dues | Future confirmation evidence; does not itself imply bank clearing. |
| `cash.payments.make_supplier_payment` | Cash / Cash In / Out | Purchase; Suppliers; Credit & Dues | Payout evidence after authorized supplier payment; Credit allocates due. |
| `credit.settlements.allocate_supplier_payment` | Credit & Dues / Adjustments & Recovery | Cash In / Out; Purchase; Suppliers | Credit consumes one confirmed supplier payout; no double allocation. |
| `credit.collections.allocate_customer_payment` | Credit & Dues / Collections & Payments | Cash In / Out; Customers; Sales | Credit allocates confirmed receipt to dues once. |
| `credit.collections.allocate_customer_advance` | Credit & Dues / Collections & Payments | Cash In / Out; Customers | Future advance allocation, no sale creation. |
| `cash.payments.record_refund_cash_payout` | Cash / Cash In / Out | Returns / Refund Management; Sales | Drawer payout only for approved Returns entitlement. |
| `returns.refunds.process_refund` | Returns / Refund Management | Cash In / Out; Customers | Authoritative refund case and duplicate-refund protection. |
| `cash.payments.record_expense_cash_payment` | Cash / Cash In / Out | Expenses; Reports | Physical payout linked to Expenses source, not expense recreation. |
| `cash.payments.record_salary_cash_payment` | Cash / Cash In / Out | Employees; Expenses | Physical cash salary disbursement, not payroll computation. |
| `cash.shifts.cashier_assignment_view` | Cash / Shift & Handover | Employees; Administration | Cash custody assignment distinct from attendance. |
| `cash.shifts.handover_receiver_acceptance` | Cash / Shift & Handover | Employees; Cash Register | Explicit two-sided custody acceptance. |
| `cash.reconciliation.variance_approval` | Cash / Cash Reconciliation | Administration; Reports | Manager/Owner exception decision with audit. |
| `cash.reconciliation.blind_cash_closing` | Cash / Cash Reconciliation | Cash Register; Administration | Mask expected count until cashier commits physical count. |
| `cash.transfers.drawer_to_manager` | Cash / Cash Transfer & Deposit | Cash Register; Reports | Transfer custody without net income/outflow double counting. |
| `cash.transfers.manager_to_safe` | Cash / Cash Transfer & Deposit | Reconciliation; Reports | Safe receipt only after manager custody acceptance. |
| `cash.transfers.bank_deposit_request` | Cash / Cash Transfer & Deposit | Reports; Administration | Deposit intent is not bank-cleared funds. |
| `cash.transfers.bank_settlement_verification` | Cash / Cash Transfer & Deposit | Reports & Analytics | Future verified bank evidence; never trust manual reference alone. |
| `cash.transfers.interbranch_cash_handoff` | Cash / Cash Transfer & Deposit | Branches; Future Integration | Future addressed exception only, without other-branch operational access. |
| `cash.audit.daily_cash_book` | Cash / Reports & Audit | Reports & Analytics; Dashboard | Source-linked daily cash book; Reports owns long-period analytics. |
| `cash.audit.cashier_statement` | Cash / Reports & Audit | Employees; Administration | Cash accountability without duplicating payroll/attendance. |
| `cash.audit.source_link_navigation` | Cash / Reports & Audit | Sales; Purchase; Expenses; Returns; Employees | Owner-gated navigation to original business document. |
| `cash.audit.report_handoff` | Cash / Reports & Audit | Reports & Analytics | Provide current-branch local cash facts, not separate P&L analytics. |
| `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Cash In / Out; Sales | Read allowed tender choices; no payment posting. |
| `dashboard.overview.financial_privacy_guard` | Dashboard / Overview | Cash Overview; Reports & Audit | Reuse sensitive money masking/unlock policy. |

### Financial ownership and Future Integration boundaries

- **Sales & Billing:** Creates/holds/posts invoices and currently records sale-linked CASH collections via `SalesService`. Cash must not create or edit a Sales invoice, re-insert `fin_payments` for the same receipt or mark pending digital claims confirmed. A Cash drawer projection is future integrated and source-idempotent.
- **Credit & Dues, Customers and Suppliers:** Credit owns receivable/payable balances, allocation, ageing, due management and settlement; Customers and Suppliers own party records. Cash owns the receipt/payout's **physical custody** and evidence. An unallocated cash receipt is not an automatically closed due.
- **Purchase:** Owns purchase orders, receipts and supplier invoice lifecycle. A PO by itself does not book a payment; supplier payout only after a permitted obligation and Cash payment verification.
- **Returns & Refunds:** Owns return eligibility, refund entitlement, approval, refund method and refund processing. Cash consumes authorized payout outcome and handles drawer custody once. No second independent refund approval.
- **Expenses:** Owns expense classification and recognition. Cash owns real physical petty-cash/payout execution, so an unpaid expense is not cash out and a custody transfer is not an expense.
- **Employees:** Owns attendance shifts, roster, salary, advances, incentives and payroll. Cash shifts establish till accountability only. Cash payouts consume finalized obligations; they do not calculate salary.
- **Branches and Administration:** Branches supplies the current-branch identity/configuration and approved payment methods. Administration supplies plan, security, device and approval policy infrastructure. Neither module may view or transfer another branch's operational finances through this POS.
- **Dashboard and Reports & Analytics:** Dashboard provides compact active-branch KPIs; Cash owns granular operational cash book and reconciliation; Reports owns detailed multi-period analytics **within the same branch only**. Never show cross-branch or all-branches financial figures.
- **System Sync and future bank integrations:** Sync only approved local events/settings without duplicate financial effects. Digital-payment verification and bank-clearing require a separately approved trustworthy evidence mechanism; a customer screenshot, manual UPI reference or bank deposit slip is insufficient evidence of cleared funds by itself.
- **Physical cash branch transfer:** Suggested earlier, but **Future Integration only**, and only via explicitly authorized addressed custody handoff that does not expose foreign branch ledger data; not a permission to build multi-branch queries or UI.

## D. Functional and Security Acceptance Criteria (future implementation, not evidence of completion)

1. A `cash` module setting of `0` eliminates all Cash UI/shortcuts/routes and denies direct calls; `1` still enforces submodule and function toggles.
2. Each `cash.<submodule>` and `cash.<submodule>.<function>` setting of `0` hides or disables all manifestations, including embedded Sales/Branches/Dashboard actions; direct calls fail closed with a suitable permission/plan message.
3. Every read/write uses the device's activated tenant and authorized `branch_id`; attempts to pass any foreign branch ID, or include foreign records in an export/sync, are rejected.
4. Cash in/out, counting, handover and local settlement-state processing remain possible offline through the existing shared encrypted local database. No hosting query is needed to complete a Cash action.
5. A confirmed Sales CASH payment appears once in the Cash register after approved integration. Retrying the action or replaying a sync cannot create a second receipt or duplicate Credit allocation.
6. Pending UPI/card/bank claims never increase physical cash, and bank deposit request/submission is visibly different from verified bank settlement.
7. Internal drawer-to-manager-to-safe transfers update custody locations without changing the branch's total physical cash or duplicating income/expense.
8. Opening floats and actual closing counts require accountable actors, denomination/physical evidence as appropriate, and a clear cut-off timestamp. Expected cash is based on accepted physical movements rather than issued invoices alone.
9. Blind closing, when enabled, prevents the cashier from reading expected cash before submitting a sealed count; administrators may access it only under approved privacy and audit controls.
10. A nonzero variance requires an explanation and any configured authorization. Closing/reopening/compensating adjustments retain original evidence; sealed sessions are immutable in ordinary workflows.
11. Two cashiers cannot own one active drawer simultaneously. Every handover identifies outgoing and accepting custodians and distinguishes rejected transfers from accepted ones.
12. Purchases, Expenses, Payroll, Returns, Suppliers and Credit can display Cash-owned payment functions under the **same owner keys**; none creates a duplicate local financial posting or business document.
13. An owner withdrawal is not classified as a routine Expense without an approved accounting policy; salary cash payout does not change Employees payroll calculation.
14. Every transfer, payout, approval, variance and correction is traceable to its source, actor, reason, state, timestamp and original reference; correction preserves history.
15. Cash Overview, Cash Audit and any exported statements contain **only current-branch** records and never enable cross-branch comparisons, branch selection or another branch's staff/financial insights.
16. Future hardware integration, multi-register support, bank reconciliation or exceptional inter-branch cash movement is **not** treated as existing until separately approved and verified.
17. Implementations must reuse the project `.ai/` agent constraints, central SQLite/service/UI infrastructure and established existing owner functions. A new folder or code file needs its own explicit approval.
18. Before claiming implementation, verify per-feature gates, device activation, approved plan limits, offline outcomes, duplicate-source protection and focused Android/Windows compatibility checks. No runtime test or build is claimed for this documentation-only task.

## E. Open Decisions / Conflicts / Needs Verification

| ID | Item | Resolution or remaining verification |
| --- | --- | --- |
| NV-01 | Exact system feature registry | `cash` module ID is verified; seven proposed submodule/function keys are **not** proven present in centrally distributed `app_features`. Verify catalog/permissions before runtime implementation. |
| NV-02 | Cash vs broader historic Cash & Payment blueprint | This conversation establishes seven Cash Handling submodules; October broader ten-section proposal includes customer advances, digital payment verification and payment settings. Treat nonmatching sections as Future Integration, not extra tabs. |
| NV-03 | `cash.payments` namespace versus UI label | Preserve peer-document references `cash.payments.record_sale_collection` and `cash.payments.make_supplier_payment`; map to Cash In / Out. Final owner-signoff on policy namespace is pending. Do not register aliases. |
| NV-04 | Sale collection source versus Cash drawer projection | Sales currently creates confirmed CASH receipts. Cash must create only a source-linked custody projection, not duplicate Sales payment; exact shared-service contract is not implemented. |
| NV-05 | Credit ownership and feature module ID | Credit & Dues is documented in `lib/features/credit_dues/`, but independent `credit` module registration, activation and implementation are not verified. Cross-module `credit.*` keys remain Proposed/Future. |
| NV-06 | Cash register/session persistence | No verified Cash-specific UI/service exists. Opening/closing, till movement, safe custody, handover, bank deposit and approval behavior require a separately approved implementation plan; no data-model assumptions here. |
| NV-07 | Branch and functional access enforcement | Shared activated module/feature snapshots exist, but full Cash service-level function gates, plan/role-specific permissions, self-approval prevention and direct-invocation checks are unimplemented/unverified. |
| NV-08 | Expense, supplier and payroll source contracts | Expenses and Cash folders are placeholders; Purchase and Suppliers contracts exist but have no verified supplier payout engine. Salary/expense/supplier cash handoff evidence and ownership contracts require integration approval. |
| NV-09 | Refund money movement and return decision | Returns contract exists, but no approved Cash refund payout integration or confirmed refund processor was found. Duplicate payout/reversal policy requires owner alignment. |
| NV-10 | Blind close / denomination / variance policy | Supported denominations, optional blind counting, materiality thresholds, variance tolerance, reviewer roles, dual approvals and cash limit thresholds need business policy approval. |
| NV-11 | Bank evidence and deposit settlement | Deposit slip/manual reference alone cannot prove bank-cleared settlement. Provider evidence contract, exception states and cash-in-transit policy remain pending approval. |
| NV-12 | Exceptional branch-to-branch physical cash | Earlier outline mentions inter-branch cash transfers, but this POS is strictly single-branch scoped. Such handoff is future, requires explicit authorization and a minimal addressed envelope; foreign branch operations remain prohibited. |
| NV-13 | Dashboard privacy policy reuse | Privacy lock behavior is discussed but not independently verified as a complete Cash-compatible implementation; exact common policy key/timeout integration is Future. |
| NV-14 | Reporting and historical period ownership | Cash operational daily cash book vs Reports detailed analytics boundary is specified; `reports.*` finalized keys and exact export policy require owner-module verification. |
| NV-15 | Reconciliation timing and shared funds | Multi-drawer cash custody, safe acceptance, cut-off/time-zone behavior and offline conflicts across devices require a single approved business rule set. |
| NV-16 | Cross-module version drift | Peer documents can predate newer Credit/Sales/Returns changes and cite provisional Cash owners. Reconcile documented keys against the feature catalog before changing code or configuration. |
| NV-17 | Future business interface links | Physical drawer hardware, digital verification, bank clearing and inter-branch relay have no verified implemented shared interfaces or approved external integration in the target branch. |

## F. Source References and Verification Scope

### Verified project instructions, current branch and code (read-only)

- [AI development rules](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/AGENT_RULES.md) — branch-only scope, no unapproved file/folder changes, reuse first.
- [Project context](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/PROJECT_CONTEXT.md) — staged historical decisions; earlier status snapshots are not current implementation proof.
- [Cash module folder](https://github.com/mani-baskar/App_Kallah_POS/tree/v1.0.1/lib/features/cash) — existing `.gitkeep` only before this document.
- [Cash Handling JSON metadata](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/Data%20Inject/Modules/Cash%20Handling.json) — verified `id: cash`, bundled preview status.
- [Shared AppDataProvider](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/app_data_provider.dart) — local module, feature, business and UI resource access.
- [Local AppDatabase](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/app_database.dart) — activated branch/device and module/feature catalog infrastructure; schema not reproduced here.
- [SystemSync](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/system_sync/system_sync.dart) — centrally managed configuration distribution, with local-first error handling.
- [SalesService](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_service.dart) and [SalesPaymentsPage](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_payments_page.dart) — existing local sale payment events and UI.

### Related expectation documents inspected on `v1.0.1` (read-only)

- [Sales & Billing](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/Functional%20Expectation.md)
- [Credit & Dues](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/credit_dues/Functional%20Expectation.md)
- [Returns & Refunds](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/returns/Functional%20Expectation.md)
- [Purchase](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/purchase/Functional%20Expectation.md)
- [Suppliers](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/suppliers/Functional%20Expectation.md)
- [Customers](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/customers/Functional%20Expectation.md)
- [Employees](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/employees/Functional%20Expectation.md)
- [Branches](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/branches/Functional%20Expectation.md)
- [Inventory & Stock](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/Functional%20Expectation.md)
- [Orders & Tables](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/Functional%20Expectation.md)
- [Administration](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/Functional%20Expectation.md)

**Unavailable current expectation references:** No `Functional Expectation.md` was present in `lib/features/expenses/`, `lib/features/reports/`, `lib/features/assets/` or `lib/features/dashboard/` at inspection; Cash-specific document did not yet exist. These links and canonical keys are **Needs Verification**, not fabricated.
 
### Project conversation topics consulted

- **Current conversation:** Cash Handling module scope — Overview, Cash Register, Cash In / Out, Shift & Handover, Cash Reconciliation, Cash Transfer & Deposit, Reports & Audit; blind closing, cash thresholds, dual approval and cross-module nonduplicating payment handoffs.
- **Historical KALLAH POS Cash & Payment Management blueprint (October 22, 2026):** Payment Dashboard; Cash Drawer; Payment Collection; Customer Collections & Advances; Outgoing Payments; Shift/Cashier; Cash Reconciliation; UPI/Card/Digital; Payment History/Ledger/Audit; Settings/Security. This historical draft does not override the seven submodules of the current conversation.
- **Related November 21, 2026 module discussions:** Sales & Billing, Orders & Tables, Returns & Refunds, Inventory, Suppliers, Purchase, Credit & Dues, Customers, Employees, Branches, Dashboard, Reports & Analytics, Expenses and Administration shared policies. Direct per-conversation URLs were not independently verified, so none is invented.
- **Project-wide active-branch design decision:** Operational and financial POS data must remain exclusively within the device's verified current `branch_id`; a different future app, not this POS, would be used for multi-branch management.

### Documentation coverage and change boundary

- **Seven Cash submodules:** Overview; Cash Register; Cash In / Out; Shift & Handover; Cash Reconciliation; Cash Transfer & Deposit; Reports & Audit.
- **Cash-owned function rows:** 95; **externally owned function rows:** 9; **all detailed function rows:** 104; **unique documented function keys:** 104.
- **Cross-module dependency matrix interactions:** 35.
- **Explicit unresolved / Needs Verification items:** 17 (NV-01 to NV-17).
- **Status:** Cash-owned rows are Proposed or Future; no Cash-specific implementation or feature registry activation is claimed. Two externally owned existing Sales source functions are Implemented, as verified in Dart; other external functions are Proposed/Future.
- **Authorized repository change:** create/update this one `Functional Expectation.md` file in the existing Cash folder. No code, schema, metadata, other document, existing `.gitkeep`, folder structure or other repository may change.
