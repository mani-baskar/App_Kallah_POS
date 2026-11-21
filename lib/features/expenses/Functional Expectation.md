# KALLAH POS — Expenses Module Functional Expectation

**Repository:** `mani-baskar/App_Kallah_POS`  
**Branch:** `v1.0.1`  
**Target:** `lib/features/expenses/Functional Expectation.md`  
**Source snapshot inspected:** `53672fa8c1a1ece1e78d89d75d2f2eae91b6f52b` on 21 November 2026.  
**Scope:** Functional expectations and owner contracts only; does not approve implementation or change code, folders, feature registry, SQLite design, API or Admin.

## A. Module Overview

**Module name:** Expenses. **Verified module ID:** `expenses`. **Verified existing folder:** `lib/features/expenses/`.

**Purpose:** Manage all authorized, branch-local business operating expenses not owned by a different POS module, including capture, classification, recurring bills, service-bill evidence, staff reimbursements, approval controls and budgets. Use one canonical expense source when a cost is displayed in multiple modules.

**Short description:** Offline-first operational cost management with independent payment, payable, payroll, purchase, asset and reporting ownership. Recording an approved expense must not by itself move cash or settle a liability.

**Expected submodule count: 7. Implemented Expenses-specific submodules: 0.** The existing folder contains only `.gitkeep`; there is no Expenses Dart page/service. `Expenses.json` declares the module ID and navigation metadata. Existing generic navigation and local configuration support do **not** implement these business functions.

| Order | Submodule | Proposed visibility key | Dedicated implementation |
| --- | --- | --- | --- |
| 1 | Overview | `expenses.overview` | Not implemented |
| 2 | Expense Entry | `expenses.expense_entry` | Not implemented |
| 3 | Recurring Expenses | `expenses.recurring_expenses` | Not implemented |
| 4 | Bills & Due Tracking | `expenses.bills_due_tracking` | Not implemented |
| 5 | Staff Reimbursements | `expenses.staff_reimbursements` | Not implemented |
| 6 | Approvals & Controls | `expenses.approvals_controls` | Not implemented |
| 7 | Budget & Reports | `expenses.budget_reports` | Not implemented |

### Status, naming and configuration contract

- **Implemented** means verified running source behavior, not an intended mock-up. No Expenses-owned function in the tables below is marked Implemented.
- **Proposed** means the business behavior is defined, but no corresponding Expenses implementation has been verified.
- **Future** means new owner-service, dataset, approval policy or integration is required. Future Integration does not authorize any new file or implementation.
- Canonical format is `<owner_module>.<owner_submodule>.<snake_case_function>`; module key `expenses` is verified. All `expenses.*` submodule and function keys in this document are **proposed** unless separately proven in the effective synced feature catalog.
- The existing Branches documentation references `expenses.overview.branch_expense_summary`; it is deliberately reused verbatim. Folder names and feature namespaces must be reconciled with current hosting catalog rather than renamed for cosmetics.
- **Module visibility:** Activated local SQLite `app_modules` (user-facing modules config) uses `0` = Hide, `1` = Show. Bundled JSON may preview/seed only; it is not the post-activation authority.
- **Submodule and function visibility:** Local current-branch `app_features` (user-facing features config) controls keys such as `expenses.bills_due_tracking` and `expenses.bills_due_tracking.register_bill`. For value `0`, hide/disable **all** tabs, actions, buttons, menus, charts, filters, report drill-down links, imports, shortcuts and consumer-module entry points implementing that owner function. Never create consumer aliases. Missing/invalid effective permission must fail closed.
- **Invocation security:** Even when UI is hidden, direct route calls, offline queue handlers, imports, sync replay and service calls must independently enforce effective module, submodule and function keys, assigned active device/user, role, plan and document access. For eligible denials show access restriction or plan upgrade without leaking private content. A visible key value `1` alone never grants role permission.
- **Strict branch isolation:** All processing is from the local authorized active `branch_id`, bound to its tenant/device identity. Never query or display other branch invoices, employees, payees, profits, stock, expenses or reports. No all-branches comparisons or filters in POS; future inter-branch stock transfer exception is separate and does not permit financial access.
- **Offline-first:** All business reads, writes, decisions, approvals, recognition and local presentation use the existing encrypted SQLite and shared database lifecycle. Hosting only supports backup, synchronization and centrally managed configuration distribution; ordinary business actions never await hosting. Source-linked transactions must be retry-safe and not post twice.
- **Financial separation:** One business cost can appear in Expenses, Cash, Dashboard and Reports but has one recognized expense source. Cash owns real physical custody/outflow; Credit owns eligible supplier payable allocations; Employees owns payroll; Purchase owns procurement/landed cost; Assets owns equipment events; Returns owns refunds; Reports owns full analytics. Pending digital claims, drafts, promises, owner drawings, loan principal, advances and capital goods are not ordinary recognized operating costs.
- **Reuse:** Use existing `AppDatabase`, `AppDataProvider`, local system sync, UI Kit, global theme and authorized owner services. No duplicated payment engine, standalone expense SQLite manager, importer, report engine, API endpoint or folder hierarchy is approved here.

## B. Submodule Functional Tables

### 1. Overview

**Purpose:** A branch-local, read-only expense summary and restricted shortcuts; never replace Dashboard or Reports.

**Display items:** Branch label, daily and monthly expense totals, due and pending bills, approval and reimbursement counts, upcoming charges, category and budget snapshots, recent activity.

**Submodule visibility key:** `expenses.overview` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Overview | Open expense summary only when local module and feature permissions allow it. | `expenses.overview.open` | Expenses / Overview | Expenses; Home; More | Activated branch and local access policy to overview. | Proposed |
| Current Branch Expense Summary | Provide the existing peer-referenced branch-local summary and gated drill-down. | `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance; Dashboard | One branch recognized costs to owner summary; never all-branches. | Proposed |
| Daily and Monthly Totals | Show date-bounded recognized operating expenses without drafts or unpaid future charges. | `expenses.overview.daily_monthly_totals` | Expenses / Overview | Dashboard; Reports & Analytics | Approved operating expense sources to local period aggregate. | Proposed |
| Pending Operating Bills | Show unpaid and part-paid operating bills separately from confirmed cash out. | `expenses.overview.pending_bills` | Expenses / Overview | Bills & Due Tracking; Credit & Dues | Service bills and accepted settlement references to remaining balance preview. | Proposed |
| Approval Queue Counter | Count pending, rejected and returned review items based on actor authority. | `expenses.overview.pending_approvals` | Expenses / Overview | Approvals & Controls | Local approval cases to permitted review link. | Proposed |
| Upcoming Recurring Commitments | Show next scheduled payments as estimates rather than paid or posted expenses. | `expenses.overview.recurring_preview` | Expenses / Overview | Recurring Expenses; Dashboard | Recurrence schedule to forecast-only preview. | Proposed |
| Employee Reimbursements Preview | Display submitted, approved and paid claim counts distinctly. | `expenses.overview.reimbursements_preview` | Expenses / Overview | Staff Reimbursements; Employees | Branch-valid claims and verified payout references to privacy-filtered summary. | Proposed |
| Category Distribution Preview | Show a compact category split; defer detailed historical charts to Reports. | `expenses.overview.category_preview` | Expenses / Overview | Dashboard; Budget & Reports | One canonical categorized expense aggregate to short preview. | Proposed |
| Budget Utilization Preview | Show current budget usage and exceeded categories without treating promises as spent money. | `expenses.overview.budget_preview` | Expenses / Overview | Budget & Reports | Approved budgets and posted expenses to variance indicators. | Proposed |
| Recent Expenses | List latest authorized expenses and their approval and paid states. | `expenses.overview.recent_expenses` | Expenses / Overview | Expenses; Administration | Current branch expense source history to redacted list. | Proposed |
| Quick Actions | Offer Add Expense, Bills, Claims, Approval and Budget links only if all owner gates pass. | `expenses.overview.quick_actions` | Expenses / Overview | Expenses; Dashboard | Individual enabled function keys and local role to permitted navigation. | Proposed |

### 2. Expense Entry

**Purpose:** Capture non-procurement operating business costs once, with evidence and controlled recognition; avoid duplicates of other owners.

**Display items:** New expense, category, payee, date, notes, amount, payment route, attached receipt, drafts, approval, source links, import and history.

**Submodule visibility key:** `expenses.expense_entry` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Expense Entry | Search permitted current-branch entries by date, category, state and payee. | `expenses.expense_entry.open` | Expenses / Expense Entry | Expenses; Overview | Local expense records to filtered list. | Proposed |
| Create General Expense | Record rent, cleaning, refreshments, fuel, advertising, stationery or other authorized general costs. | `expenses.expense_entry.create_expense` | Expenses / Expense Entry | Expenses; Cash Handling; Reports | Actor, amount and category validation to unposted source. | Proposed |
| Save or Edit Draft | Permit correction before posting without changing completed financial history. | `expenses.expense_entry.save_edit_draft` | Expenses / Expense Entry | Expenses | Draft validation to branch-local pending state. | Proposed |
| Expense Category Management | Maintain eligible operating-cost categories and disable obsolete choices without rewriting history. | `expenses.expense_entry.manage_categories` | Expenses / Expense Entry | Expenses; Reports | Approved classification policy to available categories. | Proposed |
| Reject Wrong Domain | Route stock purchases, payroll calculation, refunds, owner drawings and capital assets to their owner modules. | `expenses.expense_entry.ownership_classification` | Expenses / Expense Entry | Purchase; Employees; Returns; Assets; Cash | Expense type and source-owner determination to allow or redirect. | Proposed |
| Payee and Business Purpose | Record merchant or service provider and supporting business reason; reuse Supplier master when applicable. | `expenses.expense_entry.payee_reference` | Expenses / Expense Entry | Suppliers; Expenses | Branch-eligible supplier reference or service payee label to draft. | Proposed |
| Attach Receipt or Invoice | Attach protected photo or PDF evidence with validation and clear review status. | `expenses.expense_entry.attach_receipt` | Expenses / Expense Entry | Approvals & Controls; Bills & Due Tracking | Local user-selected evidence to source link. | Proposed |
| Cost Date and Period Validation | Validate incurred date, fiscal period and back-date restrictions before approving. | `expenses.expense_entry.incurred_period` | Expenses / Expense Entry | Reports; Approvals & Controls | Approved local period policy and evidence date to eligibility. | Proposed |
| Split One Invoice Across Categories | Distribute the one actual total across categories without duplicate recognition. | `expenses.expense_entry.category_split` | Expenses / Expense Entry | Budget & Reports | Category amounts must sum to one source amount. | Proposed |
| Choose Intended Payment Method | Capture Cash, UPI, Bank or Credit intent but never assert successful payout. | `expenses.expense_entry.payment_route` | Expenses / Expense Entry | Cash Handling; Credit & Dues | Expense source to owner payout request or pending claim. | Proposed |
| Submit Expense for Review | Require completed evidence and route to Expenses approval queue. | `expenses.expense_entry.submit_for_review` | Expenses / Expense Entry | Approvals & Controls | Validated draft to reviewer queue; no cash posting. | Proposed |
| Recognize Approved Expense | Recognize one approved operating cost independently of its payment settlement. | `expenses.expense_entry.recognize_cost` | Expenses / Expense Entry | Reports; Dashboard; Cash Handling | Approved source identity to one categorized cost record. | Proposed |
| Prevent Duplicate Expense | Detect repeated bill number, source identity and suspicious same amount/date/payee. | `expenses.expense_entry.duplicate_guard` | Expenses / Expense Entry | Approvals & Controls | Active-branch prior records to blocked or reviewed duplicate. | Proposed |
| Cross-Owned Source Recognition | Reflect finalized Employees payroll or Assets maintenance cost exactly once by owner reference, not a second manual charge. | `expenses.expense_entry.source_cost_link` | Expenses / Expense Entry | Employees; Assets & Maintenance; Reports | Future approved source identity to one eligible operating-cost link. | Future |
| Correction or Reversal Request | Cancel draft or request controlled compensating correction of a recognized item. | `expenses.expense_entry.correction_request` | Expenses / Expense Entry | Approvals & Controls; Reports | Original source and authorization to audited adjustment. | Proposed |
| Excel and CSV Bulk Expense Import | Reuse Administration import validation and role gate only after an approved Expenses dataset extension. | `expenses.expense_entry.bulk_import_expenses` | Expenses / Expense Entry | Administration / Data Management | Future import mapping to inspected, confirmed local business entry; current v1 importer lacks Expenses. | Future |

### 3. Recurring Expenses

**Purpose:** Control repeat operating commitments without automatic unverified recognition or payment.

**Display items:** Rent, EB/electricity, Internet, software subscription and service charge schedules, dates, frequency, alerts, amount, skipped cycles, generated bills.

**Submodule visibility key:** `expenses.recurring_expenses` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Recurring Schedule | Browse active, paused, expired and upcoming branch recurrence definitions. | `expenses.recurring_expenses.open` | Expenses / Recurring Expenses | Overview; Expenses | Local schedule records to calendar/list. | Proposed |
| Create Recurring Schedule | Define an approved payee, category, cycle, start and end dates. | `expenses.recurring_expenses.create_schedule` | Expenses / Recurring Expenses | Expenses; Bills & Due Tracking | Validated schedule definition to local prospective charges. | Proposed |
| Edit or Pause Schedule | Change future cycles without retroactively editing recognized expenses. | `expenses.recurring_expenses.edit_pause_schedule` | Expenses / Recurring Expenses | Expenses | Approved effective change to future occurrences only. | Proposed |
| Generate Due Cycle Draft | Create one proposed bill or expense per valid recurrence period for review. | `expenses.recurring_expenses.generate_cycle_draft` | Expenses / Recurring Expenses | Expense Entry; Bills & Due Tracking | Schedule and cycle identity to a single draft, not a payment. | Proposed |
| Confirm Variable Bill Amount | Require actual evidence for electricity and usage-based charges before recognizing amount. | `expenses.recurring_expenses.confirm_variable_amount` | Expenses / Recurring Expenses | Bills & Due Tracking | Variable forecast and invoice to reviewed bill amount. | Proposed |
| Duplicate Cycle Prevention | Block duplicate drafts during offline retry, double click or reconnect. | `expenses.recurring_expenses.prevent_duplicate_cycle` | Expenses / Recurring Expenses | Administration / Backup & Sync | Stable schedule and period identity to idempotent occurrence. | Proposed |
| Upcoming Due Calendar | Display due dates and expected amounts as forecasts, not actual expenditure. | `expenses.recurring_expenses.due_calendar` | Expenses / Recurring Expenses | Overview; Budget & Reports | Pending schedule occurrences to forecast list. | Proposed |
| Recurring Payment Reminder | Set local reminder lead time and overdue follow-up without online dependency. | `expenses.recurring_expenses.reminders` | Expenses / Recurring Expenses | Dashboard; Expenses | Local recurrence and notification policy to on-device cues. | Proposed |
| Skip or Reschedule Occurrence | Record an authorized skip/deferral and reason without deleting past postings. | `expenses.recurring_expenses.skip_reschedule` | Expenses / Recurring Expenses | Approvals & Controls | Future cycle and authorized reason to exception history. | Proposed |
| End or Archive Schedule | Stop future generation, preserving previous source documents. | `expenses.recurring_expenses.archive_schedule` | Expenses / Recurring Expenses | Expenses; Reports | End-effective date to inactive schedule and historical references. | Proposed |
| Renewal and Price Change Review | Flag approaching contract renewal or changed subscription fee pending evidence. | `expenses.recurring_expenses.renewal_review` | Expenses / Recurring Expenses | Administration / Business Settings | Future contract inputs to reminder and approval queue. | Future |
| Recurring Audit Timeline | Trace generated, skipped, approved and paid cycles via their original sources. | `expenses.recurring_expenses.history` | Expenses / Recurring Expenses | Reports; Expenses | Recurrence parent to linked expense/bill events. | Proposed |

### 4. Bills & Due Tracking

**Purpose:** Track operating service invoices and their verified unpaid or paid state while Credit owns authoritative supplier settlement where eligible.

**Display items:** Bill list, due dates, references, receipt attachments, payees, dispute state, paid amount, remaining amount, pending bank/UPI verification and settlement history.

**Submodule visibility key:** `expenses.bills_due_tracking` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Operating Bills | List expense-origin service bills, excluding Purchase-owned stock invoices. | `expenses.bills_due_tracking.open` | Expenses / Bills & Due Tracking | Expenses; Overview | Valid active branch operating bills to searchable register. | Proposed |
| Register Operating Bill | Record rent, EB, internet or service invoice with one stable reference. | `expenses.bills_due_tracking.register_bill` | Expenses / Bills & Due Tracking | Expenses; Credit & Dues | Verified operating bill evidence to expense-source obligation. | Proposed |
| Link Bill to Expense | Associate approved recurring or direct cost with its original bill once. | `expenses.bills_due_tracking.source_link` | Expenses / Bills & Due Tracking | Expense Entry; Recurring Expenses | Canonical bill and expense source to one recognition reference. | Proposed |
| Due Date and Terms | Capture true due date and service terms without overriding Credit-owned supplier policy. | `expenses.bills_due_tracking.due_terms` | Expenses / Bills & Due Tracking | Credit & Dues; Dashboard | Bill evidence and authorized terms to due schedule. | Proposed |
| Review Bill Evidence | Display the Expense Entry canonical receipt rather than duplicating attachment storage. | `expenses.bills_due_tracking.evidence_preview` | Expenses / Bills & Due Tracking | Approvals & Controls; Expense Entry | Original protected evidence to permitted read-only view. | Proposed |
| Unpaid and Part-Paid Status | Show recognized amount, confirmed payment, pending claim and outstanding amount separately. | `expenses.bills_due_tracking.outstanding_status` | Expenses / Bills & Due Tracking | Expenses; Dashboard; Credit & Dues | Expense source and accepted payment refs to status. | Proposed |
| Request Bill Payment | Create owner-routed approved payout intent, never pretend requested money has moved. | `expenses.bills_due_tracking.payment_request` | Expenses / Bills & Due Tracking | Cash Handling; Credit & Dues | Approved bill to owner payment workflow. | Future |
| Cash Payment Confirmation Link | Consume Cash-owned physical expense payout reference and avoid a second drawer change. | `expenses.bills_due_tracking.cash_payout_status` | Expenses / Bills & Due Tracking | Cash Handling; Reports | Canonical Cash confirmation to bill paid-state display. | Future |
| UPI and Bank Confirmation State | Keep digital transfer evidence pending until independently authorized verification. | `expenses.bills_due_tracking.noncash_confirmation` | Expenses / Bills & Due Tracking | Cash Handling; Administration | Future verified evidence to confirmed/failed payment status. | Future |
| Overdue Service Bill Alert | Flag unpaid service bills past due, without rebuilding Credit supplier ageing. | `expenses.bills_due_tracking.overdue_alert` | Expenses / Bills & Due Tracking | Dashboard; Overview; Credit & Dues | Bill due date and accepted settlement state to alert. | Proposed |
| Dispute and Bill Correction | Preserve original bill and history when evidence is questioned or corrected. | `expenses.bills_due_tracking.bill_dispute` | Expenses / Bills & Due Tracking | Approvals & Controls; Suppliers | Review reason and supporting proof to exception workflow. | Proposed |
| Bill and Payment History | Display a single timeline of bill, recognition, payment request and confirmed settlement. | `expenses.bills_due_tracking.history` | Expenses / Bills & Due Tracking | Reports; Expenses | Source-linked events to audit view. | Proposed |
| Eligible Supplier Payable Handoff | Request Credit-ledger treatment only when future expense-origin source rules are agreed. | `expenses.bills_due_tracking.credit_payable_handoff` | Expenses / Bills & Due Tracking | Credit & Dues / Supplier Dues; Suppliers | Future eligibility policy to single payable source, not a second debt. | Future |

### 5. Staff Reimbursements

**Purpose:** Control employee-paid shop costs and claim settlement, not employee payroll, advances, salary calculations or payslips.

**Display items:** Claimant and branch, business purpose, claim amount, receipt, review state, approved amount, verified payout, outstanding reimbursement, rejection reason and history.

**Submodule visibility key:** `expenses.staff_reimbursements` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Staff Claims | Show current-branch reimbursement cases only for permitted claimant/reviewer. | `expenses.staff_reimbursements.open` | Expenses / Staff Reimbursements | Expenses; Employees | Eligible claims and role policy to filtered list. | Proposed |
| Submit Employee Claim | Allow an assigned staff member to request repayment for personal business spending. | `expenses.staff_reimbursements.submit_claim` | Expenses / Staff Reimbursements | Employees; Expenses | Employee identity, reason and amount to unapproved claim. | Proposed |
| Verify Claimant Branch | Reject foreign-branch employee and claim identities without exposing other staff. | `expenses.staff_reimbursements.verify_claimant` | Expenses / Staff Reimbursements | Employees / Staff Directory; Branches | Active local branch assignment and user authorization to eligibility. | Proposed |
| Claim Receipt Link | Reuse one Expenses attachment and identify missing evidence. | `expenses.staff_reimbursements.receipt_link` | Expenses / Staff Reimbursements | Expense Entry; Approvals & Controls | Claim source to protected receipt reference. | Proposed |
| Duplicate Claim Declaration | Require claimant attestation and check repeat receipt and reimbursement evidence. | `expenses.staff_reimbursements.duplicate_declaration` | Expenses / Staff Reimbursements | Approvals & Controls | Claim metadata and known sources to warning or rejection. | Proposed |
| Submit Claim for Approval | Route reimbursement into canonical Expenses approval flow rather than creating Payroll approval. | `expenses.staff_reimbursements.approval_handoff` | Expenses / Staff Reimbursements | Approvals & Controls; Employees | Claim and reviewer eligibility to central expense queue. | Proposed |
| Recognize Reimbursable Operating Cost | Recognize approved business cost once even though employee initially paid. | `expenses.staff_reimbursements.recognize_claim_cost` | Expenses / Staff Reimbursements | Expense Entry; Reports | Approved claim amount and source to one recognized cost. | Proposed |
| Request Claim Payout | Ask Cash or authorized noncash payment owner to disburse approved reimbursement. | `expenses.staff_reimbursements.payout_request` | Expenses / Staff Reimbursements | Cash Handling; Employees | Approved unpaid claim to owner disbursement intent. | Future |
| Read Reimbursement Paid Status | Use verified payout only; show unpaid, part-paid, paid or reversed claim clearly. | `expenses.staff_reimbursements.payment_status` | Expenses / Staff Reimbursements | Cash Handling; Reports | Canonical payment evidence to remaining claim amount. | Future |
| Cancel or Resubmit Claim | Permit cancellation of an unposted claim or return/resubmission with reason. | `expenses.staff_reimbursements.cancel_resubmit` | Expenses / Staff Reimbursements | Approvals & Controls; Employees | Actor and claim lifecycle to auditable revision. | Proposed |
| Private Claim Timeline | Restrict receipts and personal information while preserving decision history. | `expenses.staff_reimbursements.history_privacy` | Expenses / Staff Reimbursements | Employees / Staff Documents & History | Locally authorized claim events to redacted chronology. | Proposed |

### 6. Approvals & Controls

**Purpose:** Govern role-limited approvals, evidence validation, source locking, exception review and corrections; Administration owns role policy itself.

**Display items:** Reviewer queue, amount thresholds, receipt status, creator and approver, rejection reason, exception flags, audit history and approved expense.

**Submodule visibility key:** `expenses.approvals_controls` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Approval Queue | List pending expense and claim decisions for the authorized reviewer. | `expenses.approvals_controls.open` | Expenses / Approvals & Controls | Expenses; Administration / Access & Security | Local role and expense states to protected queue. | Proposed |
| Evaluate Amount Limit | Enforce synced locally approved role and plan authorization thresholds. | `expenses.approvals_controls.amount_limit` | Expenses / Approvals & Controls | Administration / Access & Security | Local policy and amount to reviewer-level requirement. | Proposed |
| Approve Operating Expense | Authorize an eligible expense after checking evidence, business classification and duplicate warnings. | `expenses.approvals_controls.approve_expense` | Expenses / Approvals & Controls | Expense Entry; Bills & Due Tracking; Staff Reimbursements | Reviewer decision to approved source; no direct cash payout. | Proposed |
| Reject with Reason | Mark ineligible source rejected with traceable rationale. | `expenses.approvals_controls.reject_expense` | Expenses / Approvals & Controls | Expense Entry; Staff Reimbursements | Authorized reviewer and reason to rejection history. | Proposed |
| Return for Corrections | Send incomplete draft to submitter without posting or treating it as paid. | `expenses.approvals_controls.return_for_correction` | Expenses / Approvals & Controls | Expense Entry; Staff Reimbursements | Evidence gaps to returned editable draft. | Proposed |
| Validate Bill Evidence | Check source consistency, invoice reference, payee, category and attachments before approval. | `expenses.approvals_controls.evidence_review` | Expenses / Approvals & Controls | Expense Entry; Suppliers | Protected invoice evidence to review finding. | Proposed |
| Separate Submitter and Approver | Require independent higher authority where policy prohibits self-approval. | `expenses.approvals_controls.separation_of_duties` | Expenses / Approvals & Controls | Employees; Administration | Reviewer identity and configured policy to allow or deny. | Proposed |
| Lock Recognized Expense | Deny silent rewrite or delete after posted recognition, including offline replay. | `expenses.approvals_controls.posting_lock` | Expenses / Approvals & Controls | Reports; Expenses | Immutable source status to guarded financial history. | Proposed |
| Approve Financial Correction | Authorize compensating adjustment of a posted cost, not original deletion. | `expenses.approvals_controls.correction_approval` | Expenses / Approvals & Controls | Cash Handling; Reports | Original source, reason and reviewer to correction request. | Future |
| Review Exception Queue | Surface suspected duplicate, missing bill, late claim, budget overrun and mismatched payee. | `expenses.approvals_controls.exception_queue` | Expenses / Approvals & Controls | Budget & Reports; Expense Entry | Local validation findings to manual hold. | Proposed |
| Expense Audit History | Show actor, decision, time, source reference, reversal and approval history. | `expenses.approvals_controls.audit_history` | Expenses / Approvals & Controls | Administration / System & Maintenance; Reports | Local workflow transitions to read-only trace. | Proposed |
| Protect Sensitive Evidence | Deny unauthorized deep links to receipts and private employee/payee details. | `expenses.approvals_controls.private_access` | Expenses / Approvals & Controls | Employees; Administration | Local role and record policy to masked display or blocked access. | Proposed |

### 7. Budget & Reports

**Purpose:** Own expense-specific budgets and short operational variance previews. Reports & Analytics owns deep history, P&L, exports and full analytical reports.

**Display items:** Category budgets, expense utilization, period comparison preview, expected recurring commitments, limit warnings, category mix, report navigation and incomplete-data warning.

**Submodule visibility key:** `expenses.budget_reports` (Proposed, unverified in actual feature catalog). Disabled means all related tabs, buttons, shortcuts, chart actions and deep links are inaccessible; direct invocation must still validate the owner key.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Expense Budgets | Display current-branch budget records and summary. | `expenses.budget_reports.open` | Expenses / Budget & Reports | Expenses; Dashboard | Authorized local budget and actuals to restricted view. | Proposed |
| Create Category Budget | Define operating-expense category, budget period, amount and approval owner. | `expenses.budget_reports.create_category_budget` | Expenses / Budget & Reports | Administration / Business Settings; Expenses | Approved category limits to local budget plan. | Proposed |
| Revise Budget with History | Change future or effective limits while preserving previous approved values and reasons. | `expenses.budget_reports.revise_budget` | Expenses / Budget & Reports | Approvals & Controls | Authorized revision to auditable budget history. | Proposed |
| Actual Versus Budget | Compare only recognized operating costs with matched category and period. | `expenses.budget_reports.actual_vs_budget` | Expenses / Budget & Reports | Dashboard; Reports | Expense source aggregates and approved limits to local variance. | Proposed |
| Remaining Budget and Utilization | Show consumed, remaining and over-limit amounts with no second payment accounting. | `expenses.budget_reports.utilization` | Expenses / Budget & Reports | Overview; Expenses | Same actuals and active budget to utilization summary. | Proposed |
| Overspend Warning | Warn when a proposed expense crosses a local budget threshold and route for approval. | `expenses.budget_reports.overspend_warning` | Expenses / Budget & Reports | Expense Entry; Approvals & Controls | New draft plus recognized actual to limit check. | Proposed |
| Upcoming Recurring Forecast | Label future rent, electricity and subscription commitments separately from spent actuals. | `expenses.budget_reports.recurring_forecast` | Expenses / Budget & Reports | Recurring Expenses; Overview | Approved active recurrence to forecast amount. | Proposed |
| Simple Period Trend | Offer current versus previous-period preview; full analysis remains Reports-owned. | `expenses.budget_reports.period_preview` | Expenses / Budget & Reports | Dashboard; Reports | Comparable recognized expense totals to small trend. | Proposed |
| Category Mix Preview | Present categorized current-period cost share without another analytics engine. | `expenses.budget_reports.category_mix` | Expenses / Budget & Reports | Overview; Dashboard; Reports | Canonical expense category sums to small chart/list. | Proposed |
| Operating Cost Inclusion Policy | Exclude supplier stock purchases, asset acquisition, drawing, loan principal and refundable transfers. | `expenses.budget_reports.operating_scope` | Expenses / Budget & Reports | Purchase; Assets; Cash; Reports | Business source classification to included/excluded warning. | Proposed |
| Navigate to Reports Analytics | Hand filters to Reports-owned detailed report, without creating an Expenses report exporter. | `expenses.budget_reports.reports_handoff` | Expenses / Budget & Reports | Reports & Analytics | Active local date/category context to future Reports-owned function. | Future |
| Explain Budget Variance | Add reviewer notes to an overrun without silently changing the budget. | `expenses.budget_reports.variance_notes` | Expenses / Budget & Reports | Approvals & Controls; Reports | Variance and permission to audit-only annotation. | Proposed |
| Incomplete Cost Warning | Mark figures Estimated or Incomplete when key source integrations have not been validated. | `expenses.budget_reports.incomplete_warning` | Expenses / Budget & Reports | Dashboard; Reports | Verified local source coverage to disclosure label. | Proposed |

## C. Cross-Module Dependency Matrix

Each row has exactly one owner canonical key. Consumer modules show, call or navigate to that owner's function and must honor all effective visibility and authorization gates.

| Canonical function key | Primary owner | Consumers | Expected interaction |
| --- | --- | --- | --- |
| `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance; Dashboard | Use one current-branch summary; no cross-branch expenses. |
| `expenses.overview.daily_monthly_totals` | Expenses / Overview | Dashboard; Reports & Analytics | Supply owner-calculated local period totals for display, not a second ledger. |
| `expenses.expense_entry.recognize_cost` | Expenses / Expense Entry | Dashboard; Reports; Cash Handling | Recognize one approved operating cost; payout remains independently verified. |
| `expenses.expense_entry.source_cost_link` | Expenses / Expense Entry | Employees; Assets & Maintenance | Future Integration: finalized payroll/maintenance source linked exactly once. |
| `expenses.expense_entry.bulk_import_expenses` | Expenses / Expense Entry | Administration / Data Management | Future Integration: reuse existing Admin import workflow after approved Expenses mapping. |
| `admin.data_management.validate_import` | Administration / Data Management | Expenses / Expense Entry | Currently works on approved v1 datasets only; Expenses input is not yet supported. |
| `admin.data_management.confirm_local_import` | Administration / Data Management | Expenses / Expense Entry | Reuse Admin local authorization, preview and atomic import once expenses added. |
| `employees.salary_payroll.payroll_finalize_lock` | Employees / Salary & Payroll | Expenses / Expense Entry | Future finalized payroll is owner source; Expenses does not calculate pay. |
| `employees.salary_payroll.payroll_payment_status` | Employees / Salary & Payroll | Expenses; Cash Handling | Do not mistake salary payout/advance for reimbursement. |
| `cash.payments.record_expense_cash_payment` | Cash Handling / Cash In / Out | Expenses / Bills & Due Tracking; Staff Reimbursements | Future actual cash out once, linked to approved operating cost. |
| `cash.payments.petty_cash_payout` | Cash Handling / Cash In / Out | Expenses / Expense Entry | Physical custody disbursement is not an extra expense. |
| `cash.payments.record_salary_cash_payment` | Cash Handling / Cash In / Out | Employees; Expenses | Future confirmed payroll cash payout; salary source is Employees. |
| `credit.supplier_dues.supplier_outstanding` | Credit & Dues / Supplier Dues | Expenses / Bills & Due Tracking; Suppliers | Reuse only eligible Credit-owned payables; service-bill eligibility needs approval. |
| `credit.settlements.allocate_supplier_payment` | Credit & Dues / Adjustments & Recovery | Expenses / Bills & Due Tracking | Future verified disbursement allocation once, no payment promise settlement. |
| `purchase.invoices.capture_additional_charges` | Purchase / Purchase Invoices | Expenses / Expense Entry; Reports | Procurement-attributable freight/loading belongs in Purchase landed cost. |
| `suppliers.supplier_directory.search_supplier` | Suppliers / Supplier Directory | Expenses / Expense Entry | Reuse supplier master, never copy profile/credit ledger. |
| `expenses.recurring_expenses.generate_cycle_draft` | Expenses / Recurring Expenses | Expense Entry; Bills & Due Tracking | Future-dated cycle creates draft only, no automatic payout. |
| `expenses.staff_reimbursements.submit_claim` | Expenses / Staff Reimbursements | Employees; Cash Handling | Employee is claimant; Expenses owns reimbursement claim, Cash payout. |
| `expenses.approvals_controls.approve_expense` | Expenses / Approvals & Controls | Expense Entry; Staff Reimbursements; Bills | One review event and approval key for recognized cost. |
| `expenses.budget_reports.actual_vs_budget` | Expenses / Budget & Reports | Dashboard; Reports | Short current-branch budget preview only; Reports owns deep analysis. |
| `expenses.budget_reports.reports_handoff` | Expenses / Budget & Reports | Reports & Analytics | Future filters to Reports-owned detailed output; Reports keys need verification. |
| `expenses.expense_entry.ownership_classification` | Expenses / Expense Entry | Sales; Orders; Inventory; Returns; Purchase | Redirect owner-domain transactions; no duplicate invoice, stock or refund entries. |
| `expenses.budget_reports.operating_scope` | Expenses / Budget & Reports | Purchase; Assets; Cash; Reports | Exclude capital, stock purchases, loan principal and owner drawings from OPEX. |
| `expenses.approvals_controls.private_access` | Expenses / Approvals & Controls | Administration; Employees | Reuse role/branch access decisions; block unauthorized attachment deep links. |

### Business Owner Boundaries (All 15 Direct Feature Modules)

| Module | Responsibility outside Expenses | Expected interaction or Future Integration |
| --- | --- | --- |
| Administration | System controls, local import engine, access and sync | No second importer or role registry; existing v1 importer has no expenses dataset. |
| Assets & Maintenance | Equipment acquisition and maintenance lifecycle | Future asset source to one eligible expense recognition; assets documentation absent. |
| Branches | Active branch profile and controlled branch transfer | Read Expenses current branch only, no cross-branch finance. |
| Cash Handling | Physical drawer money, custody, payout evidence | Expense records cost reason; Cash owns actual cash movement. |
| Credit & Dues | Receivable/payable balances, due ageing and settlement allocation | Expense service bills become Credit liabilities only with approved source contract. |
| Customers | Customer identity, loyalty and customer relationships | No customer credit/return ledger is an expense. |
| Dashboard | Branch-scoped KPI and chart display | Consume owner aggregates only; no duplicate approval/report calculations. |
| Employees | Staff identities, payroll, incentives, advances and payslips | Expenses owns business reimbursements, not salary calculation. |
| Inventory & Stock | Stock movements, stock counting and product balances | Stock purchases/adjustments are not generic overhead. |
| Orders & Tables | Open orders, tables, kitchen and sales handoff | Open order is not operating cost or money moved. |
| Purchase | Procurement and attributable purchase charges | Keep freight/landing cost under Purchase and prevent double entry. |
| Reports & Analytics | Detailed report, P&L, export and long-range comparison | Expense budget preview only; detailed report/exports stay Reports-owned. |
| Returns & Refunds | Customer and supplier returns and refunds | Never classify return payouts as operating overhead. |
| Sales & Billing | Sales invoices, collection and billing history | No sale discount or collection should be posted as expense. |
| Suppliers | Supplier master, sourcing, quotations and contact information | Use permitted supplier references; no duplicate supplier/payable master. |

**Shared synchronization/UI:** The existing local `AppDatabase`, `AppDataProvider`, activated feature catalog and shared sync should be reused. Expense feature-key enforcement and business transaction integration remain Proposed/Future, not implemented.

## D. Functional Acceptance Criteria

1. A disabled module, submodule or function disappears from all Expenses and consumer-module entry points, and a forged direct invocation is denied before data access. Local role and plan validation is independent of visibility.
2. Every source, receipt, claimed staff identity, aggregate, export and sync operation is restricted to the one activated `branch_id`. Another branch's record ID must be rejected without revealing its content.
3. A rent/utility cost recognized once must not be recognized again when Cash, Bank/UPI or Credit records a verified payment. Retried UI submissions and later sync cannot double-post.
4. Draft, forecast, unapproved, pending digital claim, recognized, paid, part-paid and disputed states remain distinguishable.
5. Purchase stock invoice, purchase-attributable freight, salary calculation, customer refund, owner drawing, loan principal and capital asset acquisition never become duplicate general operating expenses.
6. A finalized Employees payroll or Assets maintenance source may be reflected as a single cost in Expenses only through a future approved immutable owner-source link.
7. Staff reimbursement requires current-branch employee verification, business purpose, receipt/policy checks and Expense approval; confirmed payout is owned by Cash or approved noncash settlement.
8. Recurring rent/internet/EB or subscription schedule produces at most one reviewable draft per period, with actual amount confirmation for variable charges, never automatic cash out.
9. A partially paid service bill retains the original recognized amount, independent confirmed paid amount, remaining due and any pending digital claim.
10. Approved budget-versus-actual reports use the same period, category and expense recognition basis. Detailed Reports/P&L/export is owned only by Reports & Analytics.
11. Evidence and role restrictions apply to direct attachment requests as well as visible buttons. History retains submitted-by, reviewer, reason and controlled correction/reversal lineage.
12. Expense Excel/CSV import is unavailable until a separately approved Expenses mapping extends existing Admin import with branch, plan, duplicate and atomic verification. Existing import support must not be overstated.
13. Disabled canonical owner keys in another module must hide the corresponding cross-module action; do not make an alias feature key.
14. A future Android/Windows implementation must be verified with local database, offline, permission, duplicate-source and payment/reconciliation tests. This documentation alone is not such verification.

## E. Open Decisions / Conflicts / Needs Verification

| Ref | Topic | Open issue or resolution |
| --- | --- | --- |
| NV-01 | Feature key catalog | Actual hosted feature_code values and submodule/function seeds for expenses.* not verified. |
| NV-02 | Runtime permission enforcement | Read of app_features exists; complete function/service/deep-link enforcement is not verified. |
| NV-03 | Expense screens and services | Current expenses folder contains only .gitkeep, with no expense-specific implementation. |
| NV-04 | Reports owner key | Reports Functional Expectation.md missing; no Reports analytical key can be assumed. |
| NV-05 | Assets owner key | Assets Functional Expectation.md missing; cost handoff remains unapproved. |
| NV-06 | Service bill and Credit ownership | Supplier payable specification is mainly Purchase-origin; Expense-origin service-bill routing needs approved rules. |
| NV-07 | Digital payment verification | Cash physical payment contract exists as proposal; UPI/bank confirmation owner, reliability and reversal policy unresolved. |
| NV-08 | Payroll cost recognition | Finalization, salary advances, timing of cost recognition and separation from reimbursements need accounting approval. |
| NV-09 | Purchase extra charges | Shared freight versus invoice-attributable landed cost needs explicit allocation policy. |
| NV-10 | Maintenance cost recognition | Which service maintenance charges are operational versus capital requires Assets policy and owner linkage. |
| NV-11 | Evidence handling | Receipt storage, local encryption, file-type/size limits, retention and sync rules require approval. |
| NV-12 | Budget/tax/period policy | Category taxonomy, tax, period locking, budgets, thresholds and recognized-versus-paid basis need sign-off. |
| NV-13 | Recurrence rules | Cycle frequencies, reminders, variable invoices and offline notification behavior need approval. |
| NV-14 | Expense import | Admin DataImportService currently supports existing v1 datasets, not Expenses; extension needs approval. |
| NV-15 | Complete conversation transcripts | Other module conversations were partially available via project summaries; direct chat URLs not independently verified. |
| NV-16 | Cash namespace naming | Cash document establishes cash.payments for Cash In / Out; earlier peers call it Payments; retain its canonical key. |
| NV-17 | Missing feature fail-closed behavior | Need device-level test that absent or disabled key denies all UI and direct service paths. |
| NV-18 | Implementation verification | No Expense business runtime, Android/Windows build, integration test or deployment is established by this document. |

## F. Source References and Verification Scope

### Inspected Repository Sources

- [Agent instructions](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/AGENTS.md), [AI rules](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/AGENT_RULES.md), [Project context](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/PROJECT_CONTEXT.md).
- [Existing Expenses folder](https://github.com/mani-baskar/App_Kallah_POS/tree/v1.0.1/lib/features/expenses) (before this write, only `.gitkeep`); [Expenses module JSON](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/Data%20Inject/Modules/Expenses.json).
- [App navigation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/app.dart), [AppDataProvider](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/app_data_provider.dart), [AppDatabase](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/app_database.dart), [System Sync](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/system_sync/system_sync.dart).
- [Existing Administration importer](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/data_import_service.dart), [Sales service](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_service.dart), [Inventory service](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/inventory_service.dart) and [Orders service](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_service.dart).

### Related Module Functional Expectation Files Inspected (Read Only)

- [administration](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [branches](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/branches/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [cash](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/cash/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [credit_dues](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/credit_dues/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [customers](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/customers/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [employees](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/employees/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [inventory](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [orders](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [purchase](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/purchase/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [returns](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/returns/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [sales](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.
- [suppliers](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/suppliers/Functional%20Expectation.md) — cross-referenced owner and dependency contracts.

**Missing related expectation files at the inspected branch snapshot:** `lib/features/assets/Functional Expectation.md`, `lib/features/dashboard/Functional Expectation.md`, `lib/features/reports/Functional Expectation.md`. All are **Needs Verification**, and no unknown key was invented for them.

### Related Project Conversation Topics

- Expenses Module Development, 21 November 2026: seven submodule outline, general expense scope, recurring charges, bill attachments, staff reimbursement, approval, budget, Excel/CSV intention and no duplicate business transaction.
- Dashboard Module Overview, 21 November 2026: strict one-branch scope, Expenses category preview, source-owned KPIs and restricted cross-module navigation.
- Cash Handling, Credit & Dues, Employees, Purchase, Suppliers, Inventory & Stock, Returns & Refunds, Sales & Billing, Orders & Tables, Branches, Customers, Administration, Reports & Analytics and Assets & Maintenance discussions, October–November 2026: ownership, billing/cost separation and shared function usage. Direct verified chat URLs or complete verbatim transcripts were not available; do not fabricate them.

### Coverage and Change Boundary

- **Submodules:** 7; **Expense-specific implemented submodules:** 0.
- **Unique Expenses-owned canonical function rows:** 88; Implemented: 0; Proposed: 77; Future: 11.
- **Cross-module dependency matrix rows:** 24; primary owner boundary rows: 15 (all 15 direct business modules).
- **Tracked Needs Verification items:** 18.
- **Approved modification:** Only `lib/features/expenses/Functional Expectation.md`; no code, database, API, feature configuration, other file or folder change and no runtime test claim.
