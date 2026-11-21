# KALLAH POS — Returns & Refunds Module Functional Expectation

> **Repository:** `mani-baskar/App_Kallah_POS`  
> **Branch:** `v1.0.1`  
> **Document path:** `lib/features/returns/Functional Expectation.md`  
> **Document type:** Documentation-only functional specification; no business code, schema, API or feature configuration changes are authorized by this file.  
> **Verification baseline:** Repository `v1.0.1` inspected on 21 November 2026; direct Returns module folder contains `.gitkeep` only.

## A. Module Overview

**Module name:** Returns & Refunds. **Actual Flutter folder:** `lib/features/returns/`. **Existing module ID and proposed canonical namespace:** `returns` (the bundled `Returns & Refunds.json` has `id: "returns"`). **Total submodules: 7.** **Implemented Returns submodules: 0.** The seven sections below are proposed business submodules from the current conversation; no Returns-specific page, service, or functional workflow was found on the inspected branch.

**Purpose:** Manage post-sale product return requests, original-invoice-linked reversals, actual refund entitlement and settlement tracking, exchanges, inspection/disposition, exceptions and disputes, and auditable history. The domain coordinates existing owner functions instead of duplicating Sales invoices, Inventory movements, Cash payments, Credit balances, Supplier/Purchase records, Dashboard KPIs, or Reports analytics.

**Existing baseline:** The active module is represented by an enabled bundled metadata asset, and the shared app shell/provider support module visibility and navigation. Bundled asset `status: enable` is seed metadata, **not proof** of an enabled activated-device SQLite module, deployed submodule feature keys, approved permissions, or a working Returns page. No Returns-specific Dart implementation currently exists in `lib/features/returns/`; existing module navigation and shared local SQLite/sync facilities are not counted as implemented return functionality.

| Order | Proposed submodule | Visibility key | Existing Returns page/service | Status |
| --- | --- | --- | --- | --- |
| 01 | Overview | `returns.overview` | None; folder placeholder only | Proposed |
| 02 | Sales Returns | `returns.sales_returns` | None; folder placeholder only | Proposed |
| 03 | Refund Management | `returns.refunds` | None; folder placeholder only | Proposed |
| 04 | Product Exchange | `returns.exchanges` | None; folder placeholder only | Proposed |
| 05 | Damaged & Rejected Items | `returns.damaged_items` | None; folder placeholder only | Proposed |
| 06 | Approvals & Disputes | `returns.approvals_disputes` | None; folder placeholder only | Proposed |
| 07 | Return History & Reports | `returns.history` | None; folder placeholder only | Proposed |

### Status definitions and verification limitations

- **Implemented:** an operation exists in inspected current-branch Dart code. No row below is labeled Implemented because this domain currently has no Returns-specific operational page/service.
- **Proposed:** expected behavior identified for a later separately approved implementation; the described action does not yet exist as an operational Returns function.
- **Future:** depends on unimplemented settlement, shared contract, supplier-return, processor or external integration decisions. It is not available now.
- **Needs Verification:** an unresolved fact or compatibility question; it is never silently interpreted as implemented or approved.

### Mandatory visibility and access contract

1. **Module (`returns`):** The activated device's effective local SQLite module configuration (`app_modules` in current code; called `modules` in product discussions) controls entry visibility: `0 = Hide`, `1 = Show`. Bundled JSON is initial metadata only. A hidden module must not appear in menus, shortcuts, navigation, or deep links.
2. **Submodule (`returns.<submodule>`):** The local feature configuration (`app_features` in current code; called `features` in product discussions) should control each tab/panel and every entry into it. `0 = Hide`, `1 = Show`, subject to separate actor, device, role, plan and current-branch authorization. The proposed seven submodule keys have **not** been verified in the synced feature catalog.
3. **Function (`returns.<submodule>.<function>`):** Each row gives one proposed canonical owner key, with lowercase snake_case segments. `0` must hide or disable **all** related buttons, menus, options, context actions, charts, shortcuts, swipe actions, export controls, and cross-module entry points, not merely the tab.
4. **Direct invocation:** Every operation must independently re-evaluate module, submodule and function gates; actor/role/device/plan permissions; source document state; and authorized active `branch_id`. Denied invocations perform no partial writes and show a suitable access restriction or plan-upgrade explanation. A visible UI does not grant execution permission.
5. **Single owner:** If Sales, Orders, Customers, Suppliers or another module displays or invokes a Returns function, it uses the **same `returns.*` key**. Do not register duplicate consumer keys for the same business function. Conversely, Inventory stock posting, Cash disbursement, Credit settlement, Sales invoice creation and generic Admin permissions retain their existing owner keys.
6. **Namespace reconciliation:** `returns` is verified as the module ID; proposed function keys are not proof of server-issued canonical catalog codes. If a previously documented provisional key differs, reconcile it before publishing feature configuration, and never create silent aliases.

### Operating boundaries and transaction invariants

- **Strict local-first:** All product eligibility, authorization, return valuation, refund entitlement, decision, history, and operational processing must use the activated device's local encrypted SQLite. Hosting is for backup, authorized synchronization and centrally managed configuration distribution, not live remote business calculation or approval.
- **Strict single-branch POS:** Resolve the device's active authorized `branch_id` locally and enforce it on every operational read, mutation, invoice/source join, search, customer view, report and sync event. Never display or import any other branch's sales, returns, people, stock or finances. Inter-branch stock transfer is a separate narrowly authorized Branches-owned flow, not cross-branch Returns access.
- **Return request is not a refund or stock event:** A request may be submitted, inspected and approved without a customer payout or sellable inventory increase. Only a separately authorized owner-confirmed action changes money, due balances or stock.
- **Posted Sales documents remain immutable:** Maintain a source-linked correction/credit note or replacement reference; never edit historical sale totals in place to conceal the reversal.
- **One stock engine:** Accepted, physically inspected sellable sale returns post via Inventory; supplier return stock leaves only on documented dispatch. Non-sellable goods must not be made available for sale.
- **One settlement source:** An initiated UPI/card or manual-refund claim is pending until verified; a confirmed payout may not be created twice. Cash drawer entries and shift reconciliation belong to Cash Handling. Unpaid credit-bill reversals affect Credit & Dues only through its approved ledger.
- **Offline concurrency:** Local work must be durable, retry-safe and idempotent; shared sync may reveal conflicts that require resolution. Cross-device duplicate prevention needs a finalized synchronization/coordination contract and cannot be promised as already functioning while disconnected.
- **Privacy and audit:** Attribute actors, timestamps, reasons, approvals and corrections without exposing sensitive auth/device secrets or another branch's history. The UI should reuse the project's existing shared theme, navigation, receipt and data provider patterns, not add new folders by implication.

## B. Submodule Functional Tables

**Table interpretation:** `Function Owner` identifies the primary owner rather than where a shortcut is shown. `Used / Displayed In` enumerates allowed consumer surfaces, not an implementation claim. All specified keys and submodule controls remain proposed until catalog approval and code verification.

### 1. Overview

**Purpose:** Provide an active-branch summary and navigation into the Returns & Refunds lifecycle without replacing Dashboard KPIs or Reports & Analytics.

**Displayed items:** Return requests today, approved returns, pending approvals, pending refunds, refunded value, exchange count, exception alerts, recent cases, search and quick actions.

**Submodule visibility key:** `returns.overview`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open Returns workspace | Present a local, permission-filtered Returns home and safe empty/error states. | `returns.overview.open` | Returns & Refunds / Overview | Returns; Home; Dashboard | Activated branch plus effective module/function access -> local Returns snapshot -> UI. | Proposed |
| Today return count | Count current-day branch return cases separately from approved and completed cases. | `returns.overview.today_return_count` | Returns & Refunds / Overview | Returns; Dashboard | Local return lifecycle records and approved business timezone -> distinct case count. | Proposed |
| Approved return value | Summarize approved return value without equating a request or approval with paid refunds. | `returns.overview.approved_return_value` | Returns & Refunds / Overview | Returns; Reports | Approved return line adjustments -> bounded summary; money paid remains Refunds-owned. | Proposed |
| Pending approval queue | Display cases awaiting authorized decision, with a restricted queue link. | `returns.overview.pending_approval_count` | Returns & Refunds / Overview | Returns; Administration | Local return decision states -> count -> Approvals & Disputes. | Proposed |
| Outstanding refund count and amount | Show authorized but unsettled refunds separately from completed disbursements. | `returns.overview.pending_refund_summary` | Returns & Refunds / Overview | Returns; Cash Handling; Dashboard | Refund status and confirmed Cash/processor evidence -> pending summary. | Proposed |
| Exchange count | Count linked exchanges without treating replacements as ordinary new cash sales. | `returns.overview.exchange_count` | Returns & Refunds / Overview | Returns; Sales; Reports | Approved exchange references -> distinct exchange summary. | Proposed |
| Recent cases | Show latest branch cases, state, customer or walk-in marker, and original invoice reference. | `returns.overview.recent_cases` | Returns & Refunds / Overview | Returns; Customers; Sales | Local Returns history -> redacted preview -> gated case detail. | Proposed |
| Return search | Search by original receipt, return reference, customer, product, or available barcode. | `returns.overview.search_returns` | Returns & Refunds / Overview | Returns; Sales; Customers | User search -> authorized branch-local return and invoice references. | Proposed |
| Quick action navigation | Display only allowed Return, Refund, Exchange and Approval action links. | `returns.overview.quick_actions` | Returns & Refunds / Overview | Returns; Sales; Orders | Local effective feature policy -> filtered actionable destinations. | Proposed |
| Active branch and sync context | Show a read-only active branch indicator and locally pending/synced state, never other branches. | `returns.overview.branch_sync_context` | Returns & Refunds / Overview | Returns; Administration | Activation-bound branch and SyncEngine state -> display labels, not remote business queries. | Proposed |

### 2. Sales Returns

**Purpose:** Register and authorize full or partial customer returns against posted Sales invoices while preserving the immutable original bill and avoiding duplicate reversal.

**Displayed items:** Receipt lookup, item lines and quantities, eligible balance, reason, evidence, return type, tax/discount adjustments, draft/request state, credit-note reference and receipt.

**Submodule visibility key:** `returns.sales_returns`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open sale return | Start a new branch-scoped return request from Returns or an approved original invoice handoff. | `returns.sales_returns.open` | Returns & Refunds / Sales Returns | Returns; Sales Bill History; Orders History | Existing posted Sales reference -> local branch authorization -> return draft. | Proposed |
| Original invoice lookup | Find a posted invoice by invoice number, barcode/QR if available, or internal reference. | `returns.sales_returns.lookup_original_invoice` | Returns & Refunds / Sales Returns | Returns; Sales; Orders | Sales-owned posted bill and line lookup -> eligible return selection. | Proposed |
| Posted invoice and branch validation | Reject drafts, other-branch documents, mismatched tenancy and inaccessible historical invoices. | `returns.sales_returns.validate_original_invoice` | Returns & Refunds / Sales Returns | Returns; Sales; Administration | Original Sales document + activated branch + actor policy -> guarded request. | Proposed |
| Full invoice return | Select all still-returnable eligible invoice quantities, subject to authorization. | `returns.sales_returns.full_invoice_return` | Returns & Refunds / Sales Returns | Returns; Sales | Remaining invoice-line quantity -> full return draft; no original invoice mutation. | Proposed |
| Partial line return | Select some lines or quantities, including fractional quantities where the product unit permits. | `returns.sales_returns.partial_line_return` | Returns & Refunds / Sales Returns | Returns; Sales; Inventory | Invoice-line precision and net unreturned quantities -> line-level draft. | Proposed |
| Return eligibility window | Apply locally cached policy for time limit, product eligibility, final-sale restrictions and exceptions. | `returns.sales_returns.eligibility_window` | Returns & Refunds / Sales Returns | Returns; Administration; Sales | Effective branch policy + original timestamp/category -> allowed or approval-required result. | Proposed |
| Quantity cap and double-return guard | Prevent a cumulative return greater than original eligible sold quantity across retries and devices. | `returns.sales_returns.prevent_excess_return` | Returns & Refunds / Sales Returns | Returns; Sales; Inventory; SyncEngine | Posted return history + original line quantities + source identity -> one permissible delta. | Proposed |
| Reason selection | Require an approved return reason such as wrong item, defect, damage, expiry or customer preference. | `returns.sales_returns.record_return_reason` | Returns & Refunds / Sales Returns | Returns; Reports | Selected reason and optional explanation -> local case history; reporting consumes read-only facts. | Proposed |
| Condition and evidence intake | Capture product condition and optional photo/reference without automatically treating goods as sellable. | `returns.sales_returns.record_item_condition` | Returns & Refunds / Sales Returns | Returns; Damaged & Rejected Items; Inventory | Returned line -> inspection/disposition workflow; no stock change on request alone. | Proposed |
| Receipt-free return exception | Create a traceable, manager-approved exception with identity/evidence requirements; never invent a paid invoice. | `returns.sales_returns.no_receipt_exception` | Returns & Refunds / Sales Returns | Returns; Administration; Customers | Missing original receipt -> restricted exception queue; monetary cap and policy checks. | Future |
| Original discounts and tax reconciliation | Calculate return line value from original transaction allocations, honoring rounding and tax rules. | `returns.sales_returns.calculate_return_value` | Returns & Refunds / Sales Returns | Returns; Sales; Reports | Saved original invoice pricing, discounts and tax facts -> proposed amount adjustment. | Proposed |
| Draft and submit request | Save an incomplete local draft or submit a complete return request without posting stock or a refund. | `returns.sales_returns.submit_return_request` | Returns & Refunds / Sales Returns | Returns; Customers; Sales | Validated items and evidence -> locally durable return state -> approval queue. | Proposed |
| Approval and inspection handoff | Pass submitted return to the authorized decision and goods-inspection processes. | `returns.sales_returns.approval_inspection_handoff` | Returns & Refunds / Sales Returns | Returns; Approvals & Disputes; Damaged & Rejected Items | Return source reference -> approval status and condition decision; no duplicate case. | Proposed |
| Post approved sale reversal once | Finalize eligible return correction exactly once after local access, quantity and state checks. | `returns.sales_returns.post_sale_return` | Returns & Refunds / Sales Returns | Returns; Sales; Inventory; Credit & Dues | Approved lines -> immutable reversal record -> authorized owner-module stock/credit effects. | Future |
| Return credit-note document | Produce a linked, audit-friendly correction document where required; never rewrite the original sales invoice. | `returns.sales_returns.issue_sales_credit_note` | Returns & Refunds / Sales Returns | Returns; Sales; Reports | Posted return + original invoice/tax context -> correction reference and printable output. | Future |
| Return acknowledgment | Show or print a request acknowledgment clearly distinguished from a completed refund receipt. | `returns.sales_returns.return_acknowledgment` | Returns & Refunds / Sales Returns | Returns; Customers; Sales | Local request identifier and status -> shared receipt/print capability. | Proposed |
| Source-linked lifecycle identity | Preserve original invoice/line and unique return operation references through retries and synchronization. | `returns.sales_returns.source_link_idempotency` | Returns & Refunds / Sales Returns | Returns; Sales; SyncEngine | Local source identity and branch boundary -> replay-safe return lifecycle. | Proposed |

### 3. Refund Management

**Purpose:** Authorize, execute or hand off refunds against approved return entitlements and distinguish refund intent from confirmed money movement.

**Displayed items:** Refund entitlement, original tender, method, partial/split amount, status, payment evidence, receipt, exception warnings and settlement timeline.

**Submodule visibility key:** `returns.refunds`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open refund workspace | Display approved, pending, failed and completed refund cases only for the active branch. | `returns.refunds.open` | Returns & Refunds / Refund Management | Returns; Cash Handling; Credit & Dues | Approved return cases + refund events -> local filtered workspace. | Proposed |
| Refund entitlement calculation | Determine maximum remaining refund after prior disbursements, retained fees and approved exchanges. | `returns.refunds.calculate_refundable_balance` | Returns & Refunds / Refund Management | Returns; Sales; Credit & Dues | Approved net return value minus confirmed or reserved refund allocations -> available amount. | Proposed |
| Original payment-method visibility | Read the original sale's cash/UPI/card/credit payment composition before offering permitted refund methods. | `returns.refunds.original_tender_context` | Returns & Refunds / Refund Management | Returns; Sales Payments; Cash Handling | Sales-owned original confirmed/pending payment facts -> eligible method choices. | Proposed |
| Refund method selection | Offer only locally permitted cash, UPI, card, store-credit or mixed methods; respect payment confirmation. | `returns.refunds.select_refund_method` | Returns & Refunds / Refund Management | Returns; Administration; Cash Handling | Refund policy + original tender state + actor permission -> valid method selection. | Proposed |
| Cash refund handoff | Submit approved cash payout intent to the Cash-owned drawer movement and reconciliation workflow. | `returns.refunds.cash_refund_handoff` | Returns & Refunds / Refund Management | Returns; Cash Handling | Approved refund + active shift policy -> Cash owner confirms disbursement -> Returns status. | Future |
| Manual UPI refund tracking | Record refund initiation/reference as pending; do not equate a manually entered UPI reference with settlement. | `returns.refunds.upi_refund_tracking` | Returns & Refunds / Refund Management | Returns; Cash Handling | Refund intent and optional evidence -> pending local state -> verified external outcome. | Future |
| Card or processor refund tracking | Track provider reversal/settlement result when an approved payment integration exists. | `returns.refunds.card_refund_tracking` | Returns & Refunds / Refund Management | Returns; Cash Handling | Original verified payment + provider-supported refund reference -> confirmed/failure status. | Future |
| Partial refund | Permit a smaller approved payout while preserving outstanding refundable balance. | `returns.refunds.partial_refund` | Returns & Refunds / Refund Management | Returns; Sales; Credit & Dues | Approved entitlement -> partial allocation -> remaining authorized balance. | Proposed |
| Mixed tender refund | Split one refund across permitted methods while enforcing the total entitlement cap. | `returns.refunds.split_refund` | Returns & Refunds / Refund Management | Returns; Cash Handling | Selected amounts -> method-specific intents -> one consolidated refund state. | Future |
| Process refund once | Execute the approved owner-controlled refund lifecycle with idempotency and mandatory confirmation evidence. | `returns.refunds.process_refund` | Returns & Refunds / Refund Management | Returns; Orders History; Sales Bill History; Cash Handling | Authorized approved return -> payout intent -> Cash/payment confirmation -> settled refund. | Future |
| Prevent duplicate and over-refund | Reject repeated, concurrent or cumulative payouts beyond approved remaining entitlement. | `returns.refunds.prevent_duplicate_refund` | Returns & Refunds / Refund Management | Returns; Cash Handling; SyncEngine | Source return/refund references + local status -> replay-safe settlement guard. | Proposed |
| Pending, failed and retry states | Allow bounded retry or review of a failed transfer without a second confirmed payout. | `returns.refunds.refund_exception_states` | Returns & Refunds / Refund Management | Returns; Cash Handling; Administration | Payment outcome -> explicit pending/failed/reconciled state and audited retry. | Future |
| Credit-sale refund adjustment | Route authorized credit-bill returns to the Credit owner for receivable reduction rather than fabricated cash repayment. | `returns.refunds.credit_balance_adjustment_handoff` | Returns & Refunds / Refund Management | Returns; Credit & Dues; Sales | Posted return/credit-note reference -> Credit allocation/adjustment exactly once. | Future |
| Store credit issuance handoff | Request approved voucher/store-credit value from its owning credit policy/ledger; do not keep a second balance. | `returns.refunds.store_credit_handoff` | Returns & Refunds / Refund Management | Returns; Customers; Credit & Dues | Approved entitlement -> Credit-owned redeemable value -> linked issuance evidence. | Future |
| Refund receipt and confirmation | Print or share a correctly labeled settled refund receipt only after owner-confirmed money movement. | `returns.refunds.refund_receipt` | Returns & Refunds / Refund Management | Returns; Customers; Cash Handling | Confirmed refund events -> shared receipt output; pending status uses pending slip. | Proposed |
| Refund cancellation and reversal review | Prevent deletion of settled refunds; require approved compensating action with source trail. | `returns.refunds.refund_reversal_review` | Returns & Refunds / Refund Management | Returns; Cash Handling; Administration | Prior settlement + dispute approval -> traceable correction, never silent overwrite. | Future |

### 4. Product Exchange

**Purpose:** Handle return-and-replacement workflows as linked operations, with clear price differences and separate accountable stock and payment effects.

**Displayed items:** Original invoice item, exchange eligibility, replacement product, quantities, price difference, balance due/refund, status and linked replacement receipt.

**Submodule visibility key:** `returns.exchanges`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open exchange | Start a new exchange linked to an eligible return and original sale. | `returns.exchanges.open` | Returns & Refunds / Product Exchange | Returns; Sales; Customers | Original sale/return reference -> branch-local exchange case. | Proposed |
| Exchange eligibility | Check policy, product condition, return balance, time window and user approval level. | `returns.exchanges.validate_exchange` | Returns & Refunds / Product Exchange | Returns; Administration; Sales | Original sale + selected items + current policy -> eligible or escalation state. | Proposed |
| Select returned item | Choose original invoice lines and quantities with remaining exchange allowance. | `returns.exchanges.select_returned_item` | Returns & Refunds / Product Exchange | Returns; Sales; Inventory | Sales line quantity - prior return/exchange allocations -> selected items. | Proposed |
| Select replacement item | Choose available current-branch SKU, variation, size or color without bypassing Inventory stock validation. | `returns.exchanges.select_replacement_item` | Returns & Refunds / Product Exchange | Returns; Inventory; Sales | Inventory-owned active branch availability and master -> replacement selection. | Proposed |
| Replacement price calculation | Use an approved replacement pricing/tax policy and disclose difference from returned value. | `returns.exchanges.calculate_exchange_difference` | Returns & Refunds / Product Exchange | Returns; Sales; Reports | Original approved return value + authorized replacement price/tax -> net delta. | Proposed |
| Collect additional difference | Initiate owner-confirmed payment or linked Sales checkout when the replacement costs more. | `returns.exchanges.collect_exchange_difference` | Returns & Refunds / Product Exchange | Returns; Sales; Cash Handling | Positive exchange delta -> Sales/Cash-controlled collection -> paid status. | Future |
| Refund excess difference | Route a negative exchange delta to the one Refunds-owned entitlement and settlement workflow. | `returns.exchanges.refund_exchange_difference` | Returns & Refunds / Product Exchange | Returns; Refund Management; Cash Handling | Negative delta -> returns.refunds.process_refund; never a second refund engine. | Future |
| Equal-value exchange | Allow zero-difference exchange without a fabricated cash movement. | `returns.exchanges.equal_value_exchange` | Returns & Refunds / Product Exchange | Returns; Sales; Cash Handling | Calculated zero delta -> linked replacement posting after approval. | Proposed |
| Post linked replacement once | Create exactly one authorized replacement sale/reference without editing the original invoice. | `returns.exchanges.post_replacement` | Returns & Refunds / Product Exchange | Returns; Sales; Inventory | Approved exchange -> Sales posting and linked replacement reference -> Inventory movements. | Future |
| Condition-based stock disposition | Prevent automatic sellable restock before inspecting the returned physical item. | `returns.exchanges.exchange_stock_disposition` | Returns & Refunds / Product Exchange | Returns; Damaged & Rejected Items; Inventory | Returned unit -> condition decision -> Inventory owner stock posting if eligible. | Proposed |
| Multiple-line exchange | Support exchanging several items and a single transparent net settlement. | `returns.exchanges.multi_item_exchange` | Returns & Refunds / Product Exchange | Returns; Sales; Inventory | Multiple source lines/replacements -> line-specific links + one net difference. | Future |
| Exchange acknowledgment and receipt | Present both original source and replacement reference with actual payment/refund state. | `returns.exchanges.exchange_receipt` | Returns & Refunds / Product Exchange | Returns; Customers; Sales | Linked source documents + settlement outcome -> shared print/share output. | Proposed |
| Exchange cancellation and replay guard | Cancel a pending exchange without hidden stock effects and reject re-posting finalized cases. | `returns.exchanges.exchange_cancel_idempotency` | Returns & Refunds / Product Exchange | Returns; Sales; SyncEngine | Exchange state, source identity and linked operations -> authorized cancel or no-op replay. | Proposed |

### 5. Damaged & Rejected Items

**Purpose:** Decide physical treatment of returned goods without duplicating Inventory stock ledgers, Supplier claim records or Purchase documents.

**Displayed items:** Inspection queue, condition, inspection notes, sellable/quarantine/scrap decision, approval, stock outcome and supplier-claim link.

**Submodule visibility key:** `returns.damaged_items`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Inspection queue | List returned items awaiting physical receipt and condition assessment. | `returns.damaged_items.inspection_queue` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Suppliers | Submitted return items -> accepted inspection queue by active branch. | Proposed |
| Confirm physical receipt | Record what goods were actually received; request submission alone never creates inventory inward stock. | `returns.damaged_items.confirm_physical_receipt` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Sales | Received quantities and item identity -> inspected physical state. | Proposed |
| Condition classification | Classify sellable, unopened, defective, damaged, expired, opened or customer-used items. | `returns.damaged_items.classify_condition` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Reports | Observed condition + reason -> disposition eligibility and audit evidence. | Proposed |
| Inspection evidence | Attach optional photo, serial/batch identifier and operator notes under local privacy/access rules. | `returns.damaged_items.inspection_evidence` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Suppliers | Inspection evidence -> locally protected case attachments/references. | Future |
| Sellable restock approval | Confirm inspected quantity as eligible for sellable stock, subject to policy and permission. | `returns.damaged_items.approve_sellable_restock` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory | Verified condition + authorized decision -> Inventory inward movement request. | Proposed |
| Post accepted sale return to stock | Invoke Inventory's single movement contract; never write a parallel Returns stock balance. | `returns.damaged_items.post_sale_restock_handoff` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory Stock Ledger | Approved restockable receipt -> inventory.stock_ledger.record_sale_return once. | Future |
| Quarantine non-sellable returns | Mark unusable goods for isolated handling without making them available for sale. | `returns.damaged_items.quarantine_return` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory | Rejected condition -> Inventory-owned restricted-stock/disposition request. | Future |
| Scrap or disposal authorization | Request approved write-off/disposal with reason and retained evidence. | `returns.damaged_items.approve_disposal` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Administration | Inspection and supervisor decision -> Inventory-owned disposal movement. | Future |
| Expiry and batch validation | Record relevant expiry or traceability information without independently editing product master data. | `returns.damaged_items.expiry_traceability_check` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory | Product/batch details + inspection -> condition and disposition decision. | Future |
| Supplier defect escalation | Link a qualifying defective item to Supplier/Purchase for warranty or return-to-vendor handling. | `returns.damaged_items.supplier_return_handoff` | Returns & Refunds / Damaged & Rejected Items | Returns; Suppliers; Purchase | Rejected item + purchase source -> supplier claim / purchase-return review; no automatic credit. | Future |
| Purchase return authorization | Record approved supplier-return disposition request while Purchase owns its document coordination. | `returns.damaged_items.purchase_return_authorization` | Returns & Refunds / Damaged & Rejected Items | Returns; Purchase; Suppliers | Purchase receipt/invoice link + defect evidence -> approved return authorization. | Future |
| Supplier return dispatch handoff | Trigger Inventory outward movement only after a Purchase/Supplier return is physically dispatched. | `returns.damaged_items.supplier_dispatch_stock_handoff` | Returns & Refunds / Damaged & Rejected Items | Returns; Purchase; Inventory | Confirmed supplier dispatch -> inventory.stock_ledger.record_purchase_return once. | Future |
| Supplier purchase-return credit-note adjustment | Register and validate an approved supplier return credit-note reference against its original Purchase invoice and authorized return, then hand off the accepted adjustment to Credit exactly once; do not fabricate supplier approval, payment or payable settlement. | `returns.damaged_items.supplier_credit_adjustment` | Returns & Refunds / Damaged & Rejected Items | Purchase / Purchase History; Suppliers / Supplier Credit & Ledger; Credit & Dues / Supplier Dues | Approved return authorization + verified supplier credit-note evidence + source invoice/branch identity -> idempotent Returns adjustment event -> Credit-owned payable allocation; Inventory movement stays Inventory-owned. | Future |
| Disposition timeline and override | Maintain condition changes, authorized overrides and downstream Stock/Purchase acknowledgments. | `returns.damaged_items.disposition_audit` | Returns & Refunds / Damaged & Rejected Items | Returns; Inventory; Administration; Reports | Inspection decisions + owner outcomes -> immutable branch-local history. | Proposed |

### 6. Approvals & Disputes

**Purpose:** Govern exception approvals, role-restricted return/refund decisions, risky scenarios and customer disputes without duplicating Administration's role or plan settings.

**Displayed items:** Approval inbox, requested amount, evidence, eligible approvers, decision, override reason, duplicate-risk warning, dispute timeline and audit.

**Submodule visibility key:** `returns.approvals_disputes`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Approval inbox | List submitted, exception and escalated cases assigned to an authorized role. | `returns.approvals_disputes.approval_inbox` | Returns & Refunds / Approvals & Disputes | Returns; Administration | Local return/refund requests + policy state -> approver queue. | Proposed |
| Policy and authority evaluation | Apply Administration-owned cached limit, role, plan and device policies to every decision. | `returns.approvals_disputes.evaluate_approval_authority` | Returns & Refunds / Approvals & Disputes | Returns; Administration; Employees | Effective local access policy + case amount/reason -> permitted decision. | Proposed |
| Request manager or owner approval | Escalate no-receipt, outside-window, high-value or restricted-item cases with reason. | `returns.approvals_disputes.request_approval` | Returns & Refunds / Approvals & Disputes | Returns; Sales; Customers | Exception record -> auditable local approval request and status. | Proposed |
| Approve return request | Authorize eligible quantity and amount without silently issuing refund or creating stock. | `returns.approvals_disputes.approve_return` | Returns & Refunds / Approvals & Disputes | Returns; Sales Returns; Inventory | Original evidence + permission + pending state -> approved return entitlement. | Proposed |
| Reject return request | Record a reasoned rejection and preserve history without financial/stock effects. | `returns.approvals_disputes.reject_return` | Returns & Refunds / Approvals & Disputes | Returns; Customers; Reports | Pending case + authorized reason -> rejected state and customer notification option. | Proposed |
| Approve refund exception | Require a distinct authorization for over-threshold, alternative-method or no-receipt payout. | `returns.approvals_disputes.approve_refund_exception` | Returns & Refunds / Approvals & Disputes | Returns; Refund Management; Administration | Refund request, risk checks and actor privilege -> authorized settlement intent. | Future |
| Segregation of duties | Require independent approval when local business policy prohibits self-approval. | `returns.approvals_disputes.segregation_of_duties` | Returns & Refunds / Approvals & Disputes | Returns; Employees; Administration | Initiator identity + approval role policy -> allow or deny decision. | Proposed |
| Duplicate/suspicious return warning | Flag unusual frequency, repeated invoice, multiple-device attempts or inconsistent quantities. | `returns.approvals_disputes.suspicious_return_flags` | Returns & Refunds / Approvals & Disputes | Returns; Customers; SyncEngine | Branch-local case history and source references -> review warning only. | Proposed |
| No-receipt and expiry override | Record who granted an exception and why, with limits and expiring approval state. | `returns.approvals_disputes.override_audit` | Returns & Refunds / Approvals & Disputes | Returns; Administration | Restricted override + actor evidence -> protected decision timeline. | Proposed |
| Customer dispute intake | Record refund delay, wrong amount, rejected return or condition disagreement as a linked case. | `returns.approvals_disputes.open_dispute` | Returns & Refunds / Approvals & Disputes | Returns; Customers | Linked return/refund and complaint statement -> review record. | Proposed |
| Dispute resolution outcome | Approve correction, reject complaint or escalate, retaining original and final conclusions. | `returns.approvals_disputes.resolve_dispute` | Returns & Refunds / Approvals & Disputes | Returns; Customers; Cash Handling | Review evidence -> decision and owner-module corrective handoff. | Future |
| Approval state notifications | Provide on-device status and permitted customer communications without exposing private audit fields. | `returns.approvals_disputes.approval_notifications` | Returns & Refunds / Approvals & Disputes | Returns; Customers Communication | Local state change -> notification eligibility and shared message action. | Future |
| Step-up authorization | Require configured OS or administrator reauthentication for sensitive refund/reversal actions. | `returns.approvals_disputes.step_up_auth` | Returns & Refunds / Approvals & Disputes | Returns; Administration | Protected action -> supported local authentication -> authorize or deny. | Future |
| Audit actor and chronology | Preserve initiating, inspecting, approving, paying and overriding identities and decision chronology. | `returns.approvals_disputes.decision_audit_trail` | Returns & Refunds / Approvals & Disputes | Returns; Employees; Administration; Reports | Branch-local actor identity + state transitions -> immutable audit. | Proposed |
| Direct invocation protection | Reject hidden/disabled or unauthorized commands even when called without the visible UI. | `returns.approvals_disputes.enforce_function_access` | Returns & Refunds / Approvals & Disputes | Returns; All consumer modules | Effective local module/submodule/function gate + actor/plan/branch -> deny before mutation. | Proposed |

### 7. Return History & Reports

**Purpose:** Provide source-linked searchable operational records and audit evidence; delegate advanced aggregation and exports to Reports & Analytics.

**Displayed items:** Return register, status timeline, refund receipts, original/replacement bill links, staff attribution, reason/category filters, local sync indicator and report handoffs.

**Submodule visibility key:** `returns.history`. **Current Return-specific screen/service:** None (folder placeholder). **Status:** Proposed; some functions have Future integration dependencies.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Open return history | Show current-branch return, refund, exchange and dispute records using permission-filtered local data. | `returns.history.open` | Returns & Refunds / Return History & Reports | Returns; Sales; Orders | Local lifecycle records with active branch scope -> history list. | Proposed |
| Search and date filtering | Filter by date, original bill, return number, customer, product, amount and status. | `returns.history.search_filter` | Returns & Refunds / Return History & Reports | Returns; Customers; Reports | Branch-local source references -> filterable result set. | Proposed |
| Return case detail | Show item-level approved quantities, reason, evidence, involved actors, decisions and outcomes. | `returns.history.case_detail` | Returns & Refunds / Return History & Reports | Returns; Sales; Inventory | Selected authorized case -> full linked source and timeline. | Proposed |
| Original and replacement document links | Open Sales-owned invoices and posted replacement documents with separate feature access checks. | `returns.history.source_document_links` | Returns & Refunds / Return History & Reports | Returns; Sales; Orders | Linked invoice and exchange references -> Sales/Orders-controlled detail. | Proposed |
| Customer return history | Show the customer's permitted same-branch return/refund status without a duplicate Customers ledger. | `returns.history.customer_return_history` | Returns & Refunds / Return History & Reports | Returns; Customers Directory | Selected customer and active branch -> Returns-owned filtered history. | Proposed |
| Refund status timeline | Display requested, approved, initiated, pending, failed or confirmed outcome with accurate timestamps. | `returns.history.refund_status_timeline` | Returns & Refunds / Return History & Reports | Returns; Cash Handling; Customers | Refund owner events and payment acknowledgments -> chronological view. | Proposed |
| Employee involvement history | Attribute initiation, approval and payout to roles without storing a duplicate staff directory. | `returns.history.employee_involvement` | Returns & Refunds / Return History & Reports | Returns; Employees; Reports | Return audit actor references -> Employees-authorized names and attribution. | Proposed |
| Reason and condition filters | Filter operational history by reason, defect, restockability and disposition category. | `returns.history.reason_condition_filters` | Returns & Refunds / Return History & Reports | Returns; Inventory; Reports | Case reason and inspection state -> filtered local register. | Proposed |
| Return receipt reprint | Reprint or share an approved acknowledgment, credit note or settled refund receipt with correct state. | `returns.history.receipt_reprint` | Returns & Refunds / Return History & Reports | Returns; Sales; Customers | Saved return/settlement reference -> shared receipt-rendering access. | Proposed |
| Return audit export handoff | Supply an authorized, privacy-filtered dataset to generic export/report owners rather than building a parallel exporter. | `returns.history.audit_export_handoff` | Returns & Refunds / Return History & Reports | Returns; Administration; Reports | Owner-approved local history -> Admin/Reports-owned export delivery. | Future |
| Returns analytics handoff | Publish consistent posted/settled facts to Reports and Dashboard without separately defining profit or cash collections. | `returns.history.analytics_handoff` | Returns & Refunds / Return History & Reports | Returns; Reports; Dashboard | Finalized return/refund/exchange states -> read-only local aggregated consumers. | Future |
| Local sync status | Display local-pending, synced and failed sync states without requiring cloud access to read history. | `returns.history.sync_status` | Returns & Refunds / Return History & Reports | Returns; Administration Backup & Sync | Local case state plus SyncEngine acknowledgment -> indicator only. | Future |
| Tamper-evident adjustment trail | Retain voids, corrections and superseded decisions as linked records, never rewrite completed history. | `returns.history.immutable_correction_trail` | Returns & Refunds / Return History & Reports | Returns; Administration; Reports | Original event and authorized correction -> retained audit chain. | Proposed |

## C. Cross-Module Dependency Matrix

**Cross-module dependency rows: 29.** An entry owned by another module is a dependency, not a duplicate Returns feature. Provisional external owner keys are quoted only as existing references that require future verification; they must not be silently seeded as live feature codes.

| Function Key | Owner | Consumers | Expected Interaction |
| --- | --- | --- | --- |
| `returns.sales_returns.lookup_original_invoice` | Returns / Sales Returns | Sales Bill History; Orders History | Use immutable posted Sales source/lines; verify branch and eligibility. |
| `returns.sales_returns.post_sale_return` | Returns / Sales Returns | Sales; Inventory; Credit & Dues; Reports | Authorize a single sale correction; delegate stock and due effects to their owners. |
| `returns.sales_returns.issue_sales_credit_note` | Returns / Sales Returns | Sales; Customers; Reports | Linked approved credit-note evidence; original bill remains unchanged. |
| `sales.history.open_returns_for_invoice` | Sales / Bill History | Returns / Sales Returns | Sales owns source-invoice handoff only; Returns owns validation/posting. |
| `orders.history.returns_handoff` | Orders / Order History | Returns / Sales Returns | Orders links posted invoice after order lifecycle; cancellation before posting stays Orders-owned. |
| `returns.sales_returns.calculate_return_value` | Returns / Sales Returns | Sales; Reports; Cash Handling | Apply original price, discounts and tax allocations to approved return value. |
| `returns.refunds.calculate_refundable_balance` | Returns / Refund Management | Sales; Cash Handling; Credit & Dues | Limit payout to approved unrefunded entitlement; read owner settlement records. |
| `returns.refunds.process_refund` | Returns / Refund Management | Sales; Orders; Cash Handling; Customers | Canonical refund operation referenced in Orders expectations; confirmation requires payout owner evidence. |
| `returns.refunds.cash_refund_handoff` | Returns / Refund Management | Cash Handling | Cash records actual drawer outflow and reconciles shift, not Returns. |
| `returns.refunds.credit_balance_adjustment_handoff` | Returns / Refund Management | Credit & Dues; Sales; Customers | Credit owns reduction/allocation of outstanding receivables after approved reversal. |
| `returns.refunds.store_credit_handoff` | Returns / Refund Management | Credit & Dues; Customers | Credit/value-ledger owner issues and redeems store credit; Returns only authorizes source entitlement. |
| `cash.payments.make_supplier_payment` | Cash / Payments (provisional) | Purchase; Suppliers; Returns | Supplier payout owner key is provisional; Returns may only link evidence when applicable. |
| `returns.exchanges.post_replacement` | Returns / Product Exchange | Sales; Inventory; Cash Handling | Link original reversal to one replacement posting and owner-controlled stock/money. |
| `returns.exchanges.refund_exchange_difference` | Returns / Product Exchange | Refund Management; Cash Handling | Reuse returns.refunds.process_refund; never implement a second settlement path. |
| `inventory.stock_ledger.record_sale_return` | Inventory / Stock Ledger | Returns; Sales; Reports | Only inspected eligible sellable goods generate an inward stock movement. |
| `inventory.stock_ledger.record_purchase_return` | Inventory / Stock Ledger | Returns; Purchase; Suppliers | Only approved physically dispatched purchase returns generate outward stock movement. |
| `returns.damaged_items.supplier_return_handoff` | Returns / Damaged & Rejected Items | Purchase; Suppliers; Inventory | Inspect/approve a defect escalation; Supplier/Purchase coordinate claim and source documents. |
| `returns.damaged_items.supplier_dispatch_stock_handoff` | Returns / Damaged & Rejected Items | Purchase; Inventory | Documented dispatch triggers the single Inventory purchase-return movement. |
| `returns.approvals_disputes.evaluate_approval_authority` | Returns / Approvals & Disputes | Administration; Employees | Read local cached actor/role/plan policy; do not duplicate Admin policy editing. |
| `returns.approvals_disputes.decision_audit_trail` | Returns / Approvals & Disputes | Administration; Employees; Reports | Read-only cross-domain evidence of initiator, approver and correction history. |
| `returns.history.customer_return_history` | Returns / Return History & Reports | Customers / Customer Directory | Preserve the exact referenced owner key; Customers opens authorized Returns history. |
| `returns.history.analytics_handoff` | Returns / Return History & Reports | Dashboard; Reports & Analytics | Return and confirmed refund facts feed aggregates; no duplicate KPI/analytics engines. |
| `customers.loyalty_rewards.reverse_points_for_return_or_void` | Customers / Loyalty & Rewards | Returns; Sales | Customer loyalty owner applies one adjustment after confirmed Returns event. |
| `employees.incentives_performance.return_commission_adjustment` | Employees / Incentives & Performance | Returns; Sales; Payroll | Employee owner adjusts attributed sales incentives after finalized return. |
| `credit.accounts.customer_outstanding` | Credit & Dues / Accounts (provisional) | Returns; Customers; Sales; Dashboard | Credit owns receivable balance and ageing; Returns references verified adjustments only. |
| `credit.accounts.supplier_outstanding` | Credit & Dues / Accounts (provisional) | Returns; Suppliers; Purchase | Credit owns supplier payable position after authorized supplier credit note. |
| `admin.business_settings.invoice_numbering` | Administration / Business Settings | Returns; Sales | Settings define applicable number policy; document issuance stays with business owner. |
| `branches.stock_transfer.receipt_discrepancy` | Branches / Stock Transfer | Returns; Inventory | Transfer discrepancies belong to Branches/Inventory, not customer return postings. |
| `returns.history.audit_export_handoff` | Returns / Return History & Reports | Administration; Reports | Supply guarded return facts to existing generic export/report owner; no parallel exporter. |

### Ownership and lifecycle boundary decisions

- **Sales & Billing:** owns original bill, posted invoice facts, original payment facts and replacement sale posting. Returns owns eligibility, return authorization, credit-note correction and refund entitlement; a posted sale cannot be silently deleted.
- **Orders & Tables:** owns live order cancellation, table and kitchen handling. A billed/posted order may only hand off to Returns. Pre-bill order cancellation is not a refund.
- **Inventory & Stock:** owns stock ledger, balances, validation and adjustments. Returns supplies authorized inward or outward reasons exactly once and may not independently change quantity.
- **Cash Handling:** owns drawer payment movement, cash disbursement proof and reconciliation. UPI/card verification is not inferred from an entered reference; refund authorization is not proof of settlement.
- **Credit & Dues:** owns debtor and supplier payable balances, repayment allocation, due ageing and credit/store-value policy. Customer credit purchase reversal must not produce an unearned cash refund.
- **Customers:** owns customer master, communications consent and loyalty. Customer-linked return history is a Returns view; loyalty point reversal is Customers-owned.
- **Purchase and Suppliers:** own purchase bills, supplier relationship, claim coordination and vendor payable source. Returns may supply defective-item authorization and inspection; supplier credit-note owner key remains unresolved.
- **Administration and Employees:** Admin owns role/plan/business configuration; Employees owns staff attribution/commission corrections. Returns records its own approval case and source-linked audit without editing identity or salary masters.
- **Dashboard and Reports & Analytics:** consume return/confirmed-refund facts and develop their own summaries, trends and export presentation. Returns history is an operational register, not a second advanced analytics subsystem.
- **Branches:** owns narrowly authorized inter-branch stock transfer; the device's POS remains a single-branch view. Transfer discrepancy is not a general customer/supplier return.
- **SyncEngine and SystemSync:** reuse existing business-event synchronization versus centrally managed module/feature-policy distribution. Neither may become a cloud-dependent Returns calculation engine.

## D. Functional, Security and Offline Acceptance Criteria

1. Module `returns` hidden (`0`) removes all module entries; submodule/function disabled (`0`) removes every linked control and consumer entry point. Tests must also call the owner operation directly and confirm authorization failure without mutation.
2. The activated, authorized branch identity is applied to every invoice search, return case, refund, replacement, stock effect, report query and synchronized operation; cross-branch IDs are rejected without data leakage.
3. Return lookup accepts only an eligible originally posted Sales record and links actual original item references. Draft/unposted orders are handled by their owning module.
4. Full and partial returns use per-line remaining eligible quantities and approved unit precision; repeated returns may not exceed the amount originally sold.
5. Original invoice totals stay historically intact; approved corrections are source-linked, traceable and posted once.
6. Return requests, inspections and approvals do not themselves issue money, record stock inward, create payable/receivable balances or mark an UPI/card transaction confirmed.
7. Return valuation uses saved original price, discount, tax allocation and rounding rather than today's selling price; any legal tax/credit-note constraints must be validated before implementation.
8. Only physically received and inspected sellable goods qualify for Inventory restocking; rejected, damaged and quarantined goods remain unavailable until owner-approved treatment.
9. A vendor return does not reduce stock before documented dispatch; the Inventory-owned outward posting is never duplicated by Purchase or Returns.
10. Cash refund confirmation requires an authorized Cash movement; UPI/card refund remains pending until a supported verified outcome is recorded.
11. Confirmed refund value never exceeds the approved remaining entitlement, including multiple refunds, exchanges, device retries and settlement adjustments.
12. A no-receipt or out-of-window exception requires a recorded authorized approver and explicit reason; an exception must not fabricate an original invoice.
13. Refunds of outstanding credit transactions change Credit-owned receivables through one verified adjustment and do not fabricate cash returned to the customer.
14. A replacement exchange links return, new-sale and differential collection/refund facts while each owner performs its own validation and posting.
15. A repeated source operation, offline retry or server replay yields one logical outcome; unresolved independent offline-device conflicts are explicitly flagged for reconciliation rather than incorrectly marked complete.
16. All initiation, inspection, approval, payout and correction actions record actor, branch, source, status and chronology; settled records cannot be silently edited or deleted.
17. Customers, Employees, Suppliers, Sales, Orders, Dashboard and Reports can open only the same canonical owner function after independent feature/access validation.
18. With no network, locally permitted drafts, approvals and history remain usable in the active branch. Sync status is an indicator, not a prerequisite for local business calculations.
19. Android/mobile and Windows/desktop surfaces follow the existing UI Kit/theme patterns; no unapproved new structural layers, folders or alternative database managers are needed for this specification.
20. No implementation claim is made until source code and focused tests verify both the underlying operation and its canonical visibility/permission enforcement.

## E. Open Decisions / Conflicts / Needs Verification

| Ref | Decision / Conflict | Current Position and Required Follow-up |
| --- | --- | --- |
| NV-01 | Returns feature-key catalog | `returns` is the actual module ID and directory. None of the seven proposed `returns.<submodule>` or function keys has been verified in live local/synced feature catalog; approve and reconcile before implementation. |
| NV-02 | Return screens and services | `lib/features/returns/` contains only `.gitkeep`. There is no operational Returns-specific Dart page, service or test on the inspected tree. All Returns functions are Proposed/Future. |
| NV-03 | Credit & Dues module catalog | The 15-folder approved structure has no `credit/` directory. Credit ownership is agreed conceptually, but exact `credit.*` keys, availability and module placement are unresolved; do not create a folder. |
| NV-04 | Existing provisional purchase return key | Purchase documentation mentions `returns.purchase_returns.supplier_credit_adjustment`, implying an eighth `purchase_returns` submodule, while the discussed Returns UI scope has seven. Treat that key as **provisional reference only**. Decide whether to extend or remap under an approved seven-submodule owner before catalog publication; do not register both. |
| NV-05 | Cash Handling ownership and refund gateway | The `cash/` folder is currently a placeholder; actual drawer payout, external payment verification, refund proof and canonical `cash.*` operation keys require design and implementation. |
| NV-06 | Supplier refund and credit note | Purchase, Suppliers, Credit and Returns references describe related vendor claims. The final owner for supplier credit-note issuance, payable offset and cash reimbursement needs explicit agreement; no supplier cash settlement should be assumed. |
| NV-07 | Return policy and authorization | Return windows, consumable/non-returnable rules, amount ceilings, who can override, independent approver policy, receipt-free exceptions and dispute escalation are not finalized. |
| NV-08 | Tax, discounts and invoice corrections | Original-invoice adjustment allocation, inclusive/exclusive tax, GST-compliant credit note, product unit precision and rounding rules require formal sign-off before postings. |
| NV-09 | Exchange settlement contract | Owner and atomicity of replacement Sales posting, differential payment and negative-value refund need implementation-level integration and tests. |
| NV-10 | Offline cross-device conflicts | Current SyncEngine exists, but exactly-once cross-device return and refund processing while multiple devices are independently offline cannot be proven by local-only validation. Final conflict/settlement authority contract is pending. |
| NV-11 | Stock disposition lifecycle | Inspection, quarantine, warranty, damaged disposal, serial/batch evidence and exact Inventory ledger handoff contracts are unimplemented. |
| NV-12 | Security and sensitive evidence | Final permissions for photos, identity evidence, no-receipt processing, offline sensitive refunds and protected exports need privacy/security approval. |
| NV-13 | Report ownership versus Returns history | Detailed return register remains Returns-owned; advanced trends and bulk exports are Reports/Admin-owned. Exact report feature gates and consumer navigation require synchronization. |
| NV-14 | Shared receipt and printer contract | Which existing print/share widgets support return acknowledgments, statutory credit notes and confirmed refund receipts must be verified before implementation. |
| NV-15 | Direct conversation and incomplete module references | The current Returns outline, prior KALLAH architecture discussions and seven published sibling functional documents were consulted; complete verbatim links to every one of the 15 conversations and any uncommitted draft were not independently available. Treat missing exact transcripts as Needs Verification. |
| NV-16 | Global navigation and run-time gate | Shared app shell/module cache exist, but no Returns page or per-function Returns runtime guard is implemented. The `status: enable` bundled seed is not final activated-device policy. |

## F. Source References and Verification Scope

### Current repository sources (read only; `v1.0.1`)

- [Repository branch](https://github.com/mani-baskar/App_Kallah_POS/tree/v1.0.1) — target and direct module structure.
- [`lib/features/returns/`](https://github.com/mani-baskar/App_Kallah_POS/tree/v1.0.1/lib/features/returns) — existing `.gitkeep` placeholder; no Returns Dart implementation.
- [`Returns & Refunds.json`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/Data%20Inject/Modules/Returns%20%26%20Refunds.json) — verified module ID `returns`, group, seed visibility.
- [`.ai/AGENT_RULES.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/AGENT_RULES.md) — approved direct folder structure, reuse/approval/scope rules.
- [`.ai/PROJECT_CONTEXT.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/PROJECT_CONTEXT.md) — historical and progressively updated implementation decisions; earlier portions may describe an outdated skeleton, so current branch inspection takes precedence.
- [`lib/app.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/app.dart) and [`lib/core/common/app_data_provider.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/app_data_provider.dart) — app shell, module listing and activated local module/feature reads.
- [`lib/core/database/app_database.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/app_database.dart) — local database and existing system-feature read contract; inspected for integration context only, not specified here.
- [`lib/features/sales/sales_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_service.dart) and [`lib/features/inventory/inventory_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/inventory_service.dart) — existing invoice posting/immutability and branch inventory operations.
- [`lib/features/orders/orders_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_service.dart) — Orders lifecycle reference.
- [`lib/core/common/sync_engine.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/sync_engine.dart) and [`lib/core/system_sync/system_sync.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/system_sync/system_sync.dart) — separate business sync and configuration distribution facilities.

### Existing related Functional Expectation documents inspected

- [`lib/features/administration/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/branches/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/branches/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/customers/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/customers/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/employees/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/employees/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/inventory/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/orders/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/purchase/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/purchase/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/sales/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/Functional%20Expectation.md) — canonical ownership and existing/future integration references.
- [`lib/features/suppliers/Functional Expectation.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/suppliers/Functional%20Expectation.md) — canonical ownership and existing/future integration references.

### Project discussion topics consulted

- **21 November 2026 — Returns & Refunds Module Development (this conversation):** seven-submodule scope and explicit no-duplication boundaries; current documentation request and file-only approval.
- **21 November 2026 — Sales Billing, Inventory, Orders & Tables, Purchase, Suppliers, Customers, Employees, Dashboard, Reports & Analytics, Credit & Dues and Administration discussions:** owner boundaries, offline-first guarantees, visibility design and provisional external feature-key references. Direct, complete transcript URLs were not independently verified and are not fabricated.
- **October–November 2026 — KALLAH shared architecture and module separation:** reuse-first inventory/payment engines, immutable sale corrections, source-linked return/posting, offline/local transactions, idempotent synchronization, separation of requested versus completed financial and physical effects.

## G. Documentation-Only Change Boundary and Coverage

- **Total submodules:** 7 (all Proposed; none operationally implemented under Returns).
- **Total unique Returns-owned function rows:** 97.
- **Status breakdown:** 66 Proposed; 31 Future; 0 Implemented.
- **Cross-module dependency matrix rows:** 29.
- **Open decisions / Needs Verification entries:** 16.
- **Permitted write scope:** only this `Functional Expectation.md` at the already existing `lib/features/returns/` directory on `v1.0.1`. No Dart code, UI, test, folder, database, feature configuration, API or other file is changed by this documentation task.
