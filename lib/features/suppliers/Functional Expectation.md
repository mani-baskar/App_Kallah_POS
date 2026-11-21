# KALLAH POS — Suppliers Module Functional Expectation

> **Repository:** `mani-baskar/App_Kallah_POS`  
> **Branch:** `v1.0.1`  
> **Output:** `lib/features/suppliers/Functional Expectation.md`  
> **Document scope:** Supplier-specific functional expectations only. Documentation does not approve implementation, database design, API modifications or additional repository files.  
> **Reviewed:** 21 November 2026

## A. Module Overview

**Module:** Suppliers  
**Registered local module ID:** `suppliers` (verified in `lib/core/database/Data Inject/Modules/Suppliers.json`)  
**Purpose:** Manage the active branch's supplier relationships, commercial catalogs, sourcing comparisons, coordination, credit-linked presentation and supplier collaboration/performance without duplicating Purchase, Inventory, Cash Handling, Credit & Dues, Returns & Refunds, Administration or Reports functionality.

**Total proposed submodules:** **7**. **Implemented Suppliers submodules:** **0**. The existing `lib/features/suppliers/` contains only `.gitkeep` before this document. There is no verified Suppliers page, Suppliers service, Supplier tab navigation implementation or supplier-specific canonical function gate.

| Position | Submodule | Visibility key (proposed) | Implementation state |
| --- | --- | --- | --- |
| 01 | Overview | `suppliers.overview` | Proposed; no Supplier-owned page |
| 02 | Supplier Directory | `suppliers.supplier_directory` | Proposed; no Supplier-owned page |
| 03 | Supplier Catalog | `suppliers.supplier_catalog` | Proposed; no Supplier-owned page |
| 04 | Quotations & Comparison | `suppliers.quotations_comparison` | Proposed; no Supplier-owned page |
| 05 | Purchase Coordination | `suppliers.purchase_coordination` | Proposed; no Supplier-owned page |
| 06 | Supplier Credit & Ledger | `suppliers.supplier_credit_ledger` | Proposed; no Supplier-owned page |
| 07 | Supplier Connect & Performance | `suppliers.supplier_connect_performance` | Proposed; no Supplier-owned page |

**Existing shared functionality relevant to Suppliers (verified, but not Supplier tab implementation):**

- Bundled `Suppliers.json` declares `id: suppliers`, `title: Suppliers`, `group: PEOPLE & PARTNERS`, `order: 10` and `status: enable`. Enabled seed metadata is not proof of a Supplier screen or an effective local permission.
- `AppDataProvider`, `AppDatabase` and `SystemSync` already support activated SQLite-backed module/feature configuration. `SystemSync.interval` is one hour. The business `SyncEngine` is a separate queue mechanism; live end-to-end hosted business synchronization is not asserted.
- `UiSubModuleNavigation` provides Overview-first tab ordering, active-tab scrolling, content-swipe synchronization, five-second idle hide and activity-triggered tab reveal. Supplier screens must reuse it when approved; no Supplier-specific visual style has been chosen.
- Administration `DataImportPage` / `DataImportService` already supports Supplier entries in an eight-sheet XLSX/onboarding or selected CSV import, including local validation, permission/limit checks and local commits. This is **Implemented in Administration only**; it does not create a Supplier Directory UI.
- Inventory, Orders and Sales have separate existing feature code; the Purchase, Cash Handling, Returns and Reports feature folders inspected here are placeholders. Credit & Dues is a discussed distinct module/hosted feature group, but not an approved additional direct folder.

### Status and source-of-truth rules

- **Implemented:** The specified operation exists in inspected Dart code, possibly in a separately owned module. This does not mean the Suppliers tab or listed proposed canonical key is currently active or enforced.
- **Proposed:** Functional expectation agreed for design consideration, but not verified as implemented. The seven-submodule plan in this conversation is a proposal, **not** implementation approval.
- **Future:** A later authenticated, cross-app, payment, policy, storage or owner-module integration is required before implementation.
- **Needs Verification:** A key, contract or decision lacks confirmed evidence. Such items appear explicitly under Open Decisions rather than being presented as implemented facts.

### Global operating and permission contract

1. **Offline-first:** All authorized supplier business reads, validations, calculations, decisions and mutations execute locally against the activated SQLCipher SQLite through existing shared application services. Hosting is used only for permitted backup, synchronization and centrally governed configuration distribution. Activation/security handshakes do not justify online-only business processing.
2. **Strict single-branch POS:** Every Supplier screen, item, quote, contact, payable display, purchase reference, performance calculation and sync event must be restricted to the **device's authorized active `branch_id`**. Do not infer permission from tenant membership, an imported record, a supplied URL, supplier invitation or a foreign branch ID. No cross-branch operational view/filter or financial comparison is permitted; inter-branch stock transfer is a separately authorized exceptional workflow outside Suppliers.
3. **Module visibility:** The current Flutter-side registry is local SQLite `app_modules` (user-facing “modules”), not an assumed table called `modules`. Its verified module key is `suppliers`: effective `enabled = 0` hides the module and all entry points, `enabled = 1` permits further entitlement checks. Bundled JSON is metadata/preview, not a substitute for activated policy.
4. **Submodule visibility:** Resolve the effective local SQLite `app_features` (user-facing “features”) key `suppliers.<submodule>`. Value `0` hides the tab, its content and all entry points, even if a cached route exists; `1` is only a prerequisite. The actual hosted feature names and complete local catalog are **Needs Verification**.
5. **Function visibility:** Every function uses **one canonical owner key** in lowercase dot-separated snake_case, `<owner_module>.<owner_submodule>.<function>`. If disabled (`0`), hide/disable every related button, menu, chart, widget, option, shortcut, service action and direct link in *all* consumer modules. Consumer modules must reuse the owner's key, not register their own duplicate function toggle.
6. **Direct invocation:** A hidden action must still be rejected when called directly. Validate the current user/session, linked device, current branch, module, submodule, canonical function, plan and role from effective local policy before reading protected information or changing local data. Where appropriate show the Administration-owned access-denied or plan-upgrade message. Fail closed when entitlement evidence is absent.
7. **Single responsibility:** Suppliers owns supplier relationships, supplier catalog offers, quotations, supplier coordination notes and supplier performance. Purchase owns POs, purchase invoices and receipt-document workflow; Inventory owns product masters, accepted stock inward and quantity; Cash Handling owns payment execution; Credit & Dues owns payable balance, ageing, collection/settlement allocation and payment-acceptance contract; Returns & Refunds owns supplier return/credit approval; Reports owns detailed analysis/export; Administration owns generic bulk import and access policies; Dashboard owns branch-level KPI presentation.
8. **No duplicate business posting:** Supplier screens present references and request owner-module actions. They must not independently book a purchase, increment stock on a dispatch notice, move cash, create a payable on a PO, post a credit note, or alter balances after an unverified supplier acknowledgement. Retries must not double-apply a financial or inventory event.
9. **Reuse and common UI:** Reuse `AppDatabase`, `AppDataProvider`, `UiSubModuleNavigation`, `SyncEngine`, `SystemSync` and existing owner-module services before proposing new code. Overview is fixed first and not reorderable; other tabs' display order must respect the approved common UI behavior, active-tab visibility, full labels and idle-hide behavior. Suppliers template style and persisted tab order remain unapproved.
10. **Confidentiality and supplier-to-shop future:** Supplier bank information, private commercial prices, customer records and branch history require explicit role-based access. An opted-in future supplier-to-retailer B2B connection must exchange only approved partner information; it must never be a backdoor for cross-branch stock, revenue, employee, customer or payment data. Partner feeds must not overwrite operational SQLite without the receiving owner module's authorization.

## B. Submodule Functional Tables

Every row inherits the global local-first, active-branch, single-key and direct-invocation rules. Cross-owned keys are **references to their owning module's proposed contract**, not proof that those functions or keys are implemented. The two implemented rows below refer only to existing Administration import operations.

### 1. Overview

**Purpose:** Present branch-scoped supplier relationship signals and navigation, without recreating Dashboard analytics or the Purchase/Credit transaction engines.

**Display items:** Supplier count and status, purchasing pipeline links, outstanding readouts, delivery/quotation alerts, performance preview, recent supplier activity and authorized quick links.

**Submodule visibility key:** `suppliers.overview` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Supplier Overview landing | Open the proposed supplier summary for the activated branch without synthetic amounts. | suppliers.overview.open | Suppliers / Overview | Suppliers | Activated branch plus locally authorized supplier summary → display. | Proposed |
| Fixed Overview and submodule navigation | Reuse shared swipe tabs, active-tab auto-scroll, five-second idle hide and interaction reveal; Overview stays first and cannot be reordered. | suppliers.overview.navigate_submodules | Suppliers / Overview | All seven Suppliers submodules | Existing UiSubModuleNavigation and local tab state → authorized visible tabs; no duplicate navigation widget. | Proposed |
| Supplier count | Count eligible supplier relationships accessible to the active branch only. | suppliers.overview.supplier_count | Suppliers / Overview | Suppliers; Dashboard | Local branch-authorized supplier records → count; no tenant-wide cross-branch aggregate. | Proposed |
| Active and inactive supplier summary | Distinguish eligible active partners from paused or deactivated contacts. | suppliers.overview.supplier_status_summary | Suppliers / Overview | Suppliers | Local supplier lifecycle state → counts and badges. | Proposed |
| Pending supplier purchase orders | Show Purchase-owned pending orders with supplier context; no second order engine. | purchase.orders.pending_supplier_orders | Purchase / Orders | Suppliers / Overview; Purchase | Purchase-owned current-branch order status → supplier-filtered read-only preview. | Future |
| Supplier payable summary | Display Credit-owned verified supplier outstanding without recalculating ledger amounts. | credit.accounts.supplier_outstanding | Credit & Dues / Accounts | Suppliers / Overview; Supplier Credit & Ledger; Dashboard | Credit-owned active-branch payable totals → authorized read-only amount. | Future |
| Delivery attention list | Highlight delayed or unconfirmed supplier commitments using Purchase-owned order events. | suppliers.overview.delivery_attention | Suppliers / Overview | Purchase; Suppliers / Purchase Coordination | Current-branch Purchase events and supplier commitments → alert and owner handoff. | Proposed |
| Expiring quotation alerts | Identify quotes approaching locally recorded expiry dates. | suppliers.overview.expiring_quotation_alerts | Suppliers / Overview | Suppliers / Quotations & Comparison | Supplier quotation metadata → time-aware warning; no auto-purchase. | Proposed |
| Catalog update preview | Show supplier-specific manually recorded catalog/price changes; external supplier feeds are separately gated. | suppliers.overview.catalog_update_preview | Suppliers / Overview | Suppliers / Supplier Catalog | Local supplier catalog change history → preview. | Proposed |
| Performance snapshot | Show lightweight on-time and quality signals, not advanced analytical reports. | suppliers.overview.performance_snapshot | Suppliers / Overview | Suppliers / Supplier Connect & Performance; Dashboard | Supplier relationship events and verified Purchase/Returns references → simple badges. | Proposed |
| Permission-aware quick actions | Link to directory, catalog, quotes and allowed supplier views after effective function checks. | suppliers.overview.quick_actions | Suppliers / Overview | All Suppliers submodules | Effective local module/submodule/function, role and plan policy → eligible links only. | Proposed |
| Current-branch indicator | Show a non-switchable indication of the activated branch. | suppliers.overview.active_branch_indicator | Suppliers / Overview | Suppliers; Branches | Existing activation-backed branch identity → label only; never switch branch. | Proposed |

### 2. Supplier Directory

**Purpose:** Own supplier identity, contacts, eligibility and relationship lifecycle for the active branch, distinct from generic Administration bulk import.

**Display items:** Searchable list, profile, phone, addresses, GSTIN/tax identity, contact persons, protected bank information, terms, tags, status, audit trail and Administration import link.

**Submodule visibility key:** `suppliers.supplier_directory` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Directory landing and filter | Browse only supplier profiles authorized for this branch, with active/inactive and category filters. | suppliers.supplier_directory.open | Suppliers / Supplier Directory | Suppliers; Purchase | Activated branch context → local permitted supplier list. | Proposed |
| Supplier search and selection | Search by supplier name, safe phone fragment or approved code without exposing unauthorized identity matches. | suppliers.supplier_directory.search_supplier | Suppliers / Supplier Directory | Purchase; Supplier Catalog; Quotations | Local authorized partner list → selected supplier reference. | Proposed |
| Add supplier | Create a supplier contact under validated active-branch ownership and permitted local limits. | suppliers.supplier_directory.create_supplier | Suppliers / Supplier Directory | Suppliers; Purchase; Administration | Validated local profile → existing AppDatabase transaction pattern → queued business sync when approved. | Proposed |
| Edit supplier profile | Change allowed supplier fields while preserving historic transaction references. | suppliers.supplier_directory.edit_supplier | Suppliers / Supplier Directory | Suppliers; Purchase; Credit & Dues | Authorized profile mutation → locally durable record and audit event. | Proposed |
| Primary contact management | Maintain business phone, email and one or more purpose-labelled contacts. | suppliers.supplier_directory.manage_contacts | Suppliers / Supplier Directory | Purchase Coordination; Supplier Connect | Validated local contact details → eligible communication channels. | Proposed |
| Registered tax identity | Store and display approved GSTIN/tax reference with format validation and role masking. | suppliers.supplier_directory.tax_identity | Suppliers / Supplier Directory | Purchase; Reports | Local approved supplier tax fields → authorized Purchase document context. | Proposed |
| Supplier address and delivery location | Maintain current-branch supplier correspondence and dispatch location options. | suppliers.supplier_directory.addresses | Suppliers / Supplier Directory | Purchase Coordination | Local supplier address profile → optional Purchase handoff. | Proposed |
| Protected bank/payment instructions | Present masked approved beneficiary/payment instructions; do not execute transfers. | suppliers.supplier_directory.bank_instructions | Suppliers / Supplier Directory | Cash Handling; Credit & Dues | Locally protected supplier metadata → authorized payment preparation; Cash handles execution. | Future |
| Negotiated relationship terms | Maintain supplier commercial preferences, service region and non-ledger notes. | suppliers.supplier_directory.relationship_terms | Suppliers / Supplier Directory | Supplier Catalog; Purchase; Credit & Dues | Authorized relationship terms → qualified Purchase/Credit consumers; outstanding remains Credit-owned. | Proposed |
| Supplier tags and segmentation | Label preferred, local, wholesale or specialist suppliers for search and sourcing. | suppliers.supplier_directory.tags | Suppliers / Supplier Directory | Supplier Catalog; Quotations | Supplier-specific tags → local selection filters. | Proposed |
| Current branch eligibility | Validate that selected supplier is explicitly available to this activated branch; do not list other branches' operations. | suppliers.supplier_directory.branch_eligibility | Suppliers / Supplier Directory | Purchase; All Suppliers submodules | Authorized local branch context + supplier association → allow/deny selection. | Proposed |
| Potential duplicate review | Flag same-number/tax-identity candidates in the permitted local scope before merge. | suppliers.supplier_directory.review_duplicates | Suppliers / Supplier Directory | Administration; Customers | Local authorized supplier identities → review; never reveal a foreign branch record. | Proposed |
| Deactivate/reactivate supplier | Soft-disable future selection without deleting historic invoices, returns or payments. | suppliers.supplier_directory.supplier_lifecycle | Suppliers / Supplier Directory | Purchase; Credit & Dues; Reports | Authorized status update → future selection checks; transaction history unchanged. | Proposed |
| Supplier profile audit history | Display who changed supplier business fields and when, subject to role redaction. | suppliers.supplier_directory.profile_audit | Suppliers / Supplier Directory | Administration; Reports | Local auditable supplier-profile events → permission-filtered list. | Proposed |
| Administration supplier bulk import | Reuse existing eight-sheet XLSX/CSV supplier import, preview and locally checked commit; no second importer. | admin.data_management.confirm_local_import | Administration / Data Management | Administration; Suppliers / Supplier Directory | Existing DataImportPage/DataImportService → locally validated Supplier import; Suppliers UI link not implemented. | Implemented |
| Supplier import duplicate validation | Use Administration's existing import duplicate checks rather than a second file-import matcher. | admin.data_management.duplicate_record_check | Administration / Data Management | Administration; Suppliers / Supplier Directory | Existing DataImportService import matching → local validation; branch-scope collision needs resolution. | Implemented |

### 3. Supplier Catalog

**Purpose:** Maintain the relationship between suppliers and Inventory-owned products, plus supplier-specific commercial offers; never own inventory stock quantities or sale pricing.

**Display items:** Supplier SKU, linked product, MOQ, pack size, lead time, quoted cost and tiers, effective date, preferred source, catalog status and price-change history.

**Submodule visibility key:** `suppliers.supplier_catalog` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Supplier catalog list | List authorized branch-linked products offered by one supplier. | suppliers.supplier_catalog.catalog_list | Suppliers / Supplier Catalog | Purchase; Quotations; Supplier Connect | Supplier–product relationship references + Inventory master identity → local catalog. | Proposed |
| Link existing product to supplier | Associate an Inventory-owned product with a supplier; do not create a second master product. | suppliers.supplier_catalog.link_product | Suppliers / Supplier Catalog | Inventory; Purchase | Inventory product lookup → local supplier association. | Proposed |
| Unlink supplier product | End an obsolete supplier association without removing Inventory product or historical Purchase records. | suppliers.supplier_catalog.unlink_product | Suppliers / Supplier Catalog | Inventory; Purchase | Authorized association status → retained history. | Proposed |
| Supplier item code | Maintain supplier SKU, reference barcode or catalog label separately from Inventory's product code. | suppliers.supplier_catalog.supplier_sku | Suppliers / Supplier Catalog | Purchase; Quotations | Local supplier item reference → Purchase line display. | Proposed |
| Minimum order quantity | Store supplier MOQ and minimum-pack constraints for purchase validation. | suppliers.supplier_catalog.minimum_order_quantity | Suppliers / Supplier Catalog | Purchase / Orders; Quotations | Supplier offer constraints → Purchase-owned PO validation. | Proposed |
| Supplier packaging and units | Record supplier pack presentation while delegating canonical unit conversion to Inventory. | suppliers.supplier_catalog.packaging_offer | Suppliers / Supplier Catalog | Inventory; Purchase | Supplier pack metadata → Inventory unit mapping → Purchase quantity decision. | Proposed |
| Supplier purchase price | Maintain supplier-offered cost with effective date, currency and validity; do not overwrite selling price automatically. | suppliers.supplier_catalog.supplier_price | Suppliers / Supplier Catalog | Purchase; Quotations; Inventory | Supplier quote/negotiated price → Purchase reference; Inventory cost adjustment only by its owner. | Proposed |
| Volume price tiers | Store supplier offer tiers and their eligibility thresholds. | suppliers.supplier_catalog.volume_price_tiers | Suppliers / Supplier Catalog | Quotations; Purchase | Supplier commercial tiers → sourcing calculation preview. | Proposed |
| Price change history | Keep dated supplier quote and catalog price history for comparison, not transaction editing. | suppliers.supplier_catalog.price_history | Suppliers / Supplier Catalog | Quotations; Reports | Local supplier offer revisions → history. | Proposed |
| Preferred source flag | Mark a preferred supplier per eligible product without preventing manual procurement decisions. | suppliers.supplier_catalog.preferred_supplier | Suppliers / Supplier Catalog | Purchase; Inventory reorder alerts | Current-branch product–supplier candidate set → sourcing hint. | Proposed |
| Lead time and availability notes | Record approximate supply lead time and last verified availability; label stale data clearly. | suppliers.supplier_catalog.lead_time_availability | Suppliers / Supplier Catalog | Purchase Coordination; Quotations | Local supplier statement/time → display, never claim live stock certainty. | Proposed |
| Inventory product master lookup | Consume Inventory-owned product identity/categories/units; no duplicate supplier-side product master. | inventory.products.product_lookup | Inventory & Stock / Products | Supplier Catalog; Purchase; Quotations | Inventory master reader → supplier catalog selection; provisional external key. | Proposed |
| Inbound catalog feed | Receive separately approved supplier-shared catalog/price changes as reviewable local proposals. | suppliers.supplier_catalog.inbound_catalog_review | Suppliers / Supplier Catalog | Supplier Connect; Purchase | Future supplier permissioned payload → scope/auth check → local review → approved catalog update. | Future |

### 4. Quotations & Comparison

**Purpose:** Capture supplier commercial proposals and compare offers; purchase authorization and order posting remain in Purchase.

**Display items:** Quotation list, RFQ, quoted supplier items, comparable quantities, rate/lead time, optional delivery cost, effective dates, negotiation trail and sourcing recommendation.

**Submodule visibility key:** `suppliers.quotations_comparison` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Quotation dashboard | List supplier quotations by supplier, product, validity and workflow state. | suppliers.quotations_comparison.quotation_list | Suppliers / Quotations & Comparison | Suppliers; Purchase | Local supplier commercial proposals → filtered view. | Proposed |
| Prepare supplier RFQ | Create a supplier-facing request for quote without creating a purchase order. | suppliers.quotations_comparison.prepare_rfq | Suppliers / Quotations & Comparison | Purchase; Supplier Connect | Inventory-owned product list + branch demand → local RFQ draft. | Proposed |
| Record received quotation | Save supplier-offered products, quantity breaks, dates and terms locally. | suppliers.quotations_comparison.record_quotation | Suppliers / Quotations & Comparison | Purchase; Supplier Catalog | Validated supplier response → local quotation revision. | Proposed |
| Cross-supplier price comparison | Compare equivalent items at comparable units and chosen quantity; never compare different pack sizes as if equal. | suppliers.quotations_comparison.price_comparison | Suppliers / Quotations & Comparison | Purchase; Reports | Supplier quote lines + Inventory unit definitions → normalized comparison. | Proposed |
| Delivery and lead-time comparison | Compare stated lead time, availability and delivery service terms. | suppliers.quotations_comparison.delivery_comparison | Suppliers / Quotations & Comparison | Purchase Coordination; Purchase | Current valid supplier offers → sourcing view. | Proposed |
| Estimated landed-cost comparison | Estimate quote-level cost using declared freight/tax assumptions; Purchase owns final invoice calculation. | suppliers.quotations_comparison.estimated_landed_cost | Suppliers / Quotations & Comparison | Purchase; Reports | Quote inputs + clearly labelled assumptions → non-posting estimate. | Proposed |
| Negotiated rate register | Retain agreed price, approval source and validity without silently changing historical orders. | suppliers.quotations_comparison.negotiated_rates | Suppliers / Quotations & Comparison | Supplier Catalog; Purchase | Approved local negotiation note → supplier offer history. | Proposed |
| Quote revision and expiry | Retain prior versions and prevent expired quotations from being silently reused. | suppliers.quotations_comparison.quote_revision_expiry | Suppliers / Quotations & Comparison | Purchase | Dated quote revisions → comparison eligibility check. | Proposed |
| Quote attachment references | Link permitted supplier quotation documents without granting cloud storage/automatic upload rights. | suppliers.quotations_comparison.quote_documents | Suppliers / Quotations & Comparison | Administration | Future locally approved attachment lifecycle → authorized reference. | Future |
| Sourcing selection | Mark chosen quote as a purchasing recommendation, not an approved PO or financial posting. | suppliers.quotations_comparison.select_offer | Suppliers / Quotations & Comparison | Purchase | Compared active quotes → recommendation/selection state → Purchase handoff. | Proposed |
| Create purchase order handoff | Call Purchase's single canonical order-creation function using an approved supplier quotation; Supplier does not own PO posting. | purchase.orders.create_purchase_order | Purchase / Orders | Suppliers / Quotations & Comparison; Purchase Coordination | Selected supplier offer → Purchase-owned permission checks, validation and local order creation. | Future |

### 5. Purchase Coordination

**Purpose:** Coordinate confirmations, supplier communication and fulfilment visibility around Purchase-owned orders and Inventory-owned receipts.

**Display items:** Purchase order links, supplier acceptance, delivery commitments, dispatch references, partial-delivery flags, discrepancies, follow-up queue and linked goods receipt.

**Submodule visibility key:** `suppliers.purchase_coordination` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Supplier order queue | Show Purchase-owned orders filtered by authorized supplier and active branch. | suppliers.purchase_coordination.supplier_order_queue | Suppliers / Purchase Coordination | Purchase; Suppliers | Purchase-owned local order references → supplier coordination view. | Proposed |
| Purchase order details | Open Purchase's canonical PO details without copying/editing order totals in Suppliers. | purchase.orders.purchase_order_detail | Purchase / Orders | Suppliers / Purchase Coordination | Current-branch Purchase reference → Purchase detail read. | Future |
| Send confirmation request | Prepare an explicit supplier confirmation request for an existing Purchase order. | suppliers.purchase_coordination.request_confirmation | Suppliers / Purchase Coordination | Purchase; Supplier Connect | Valid PO reference + supplier contact → local outbound draft; delivery receipt unverified. | Proposed |
| Record supplier acknowledgement | Capture acknowledged/rejected terms as a supplier communication event, then notify Purchase-owned workflow. | suppliers.purchase_coordination.record_acknowledgement | Suppliers / Purchase Coordination | Purchase | Supplier response → local event → Purchase-owned status validation. | Proposed |
| Expected delivery commitment | Record supplier-promised date/time with source and changed-date history. | suppliers.purchase_coordination.delivery_commitment | Suppliers / Purchase Coordination | Purchase; Inventory | Supplier promise → local schedule; receipt not yet posted. | Proposed |
| Supplier dispatch update | Record bill of lading, dispatch notice or tracking reference without treating it as received stock. | suppliers.purchase_coordination.dispatch_reference | Suppliers / Purchase Coordination | Purchase; Inventory | Supplier dispatch evidence → coordination timeline only. | Proposed |
| Partial delivery status view | Display Purchase-owned partial fulfilment and Inventory-owned accepted receipts. | purchase.receipts.partial_receipt_status | Purchase / Receipts | Suppliers / Purchase Coordination; Inventory | Purchase receipt reference → Inventory accepted movement status; read only. | Future |
| Received stock link | Delegate goods receipt and stock increase to Purchase/Inventory; dispatch does not automatically post inventory. | inventory.stock_ledger.record_purchase_receipt | Inventory & Stock / Stock Ledger | Suppliers / Purchase Coordination; Purchase | Purchase-approved receipt → Inventory-owned local stock movement; provisional key. | Future |
| Quantity or quality discrepancy | Record supplier discussion and link to Purchase/Returns owner for formal adjustment. | suppliers.purchase_coordination.delivery_discrepancy_note | Suppliers / Purchase Coordination | Purchase; Returns & Refunds | Supplier issue note + receipt/return references → owner action, no payable adjustment. | Proposed |
| PO cancellation / amendment | Use Purchase's authorized order change lifecycle; Supplier only presents outcome. | purchase.orders.amend_or_cancel_order | Purchase / Orders | Suppliers / Purchase Coordination | PO reference → Purchase validation and local status update. | Future |
| Overdue supplier follow-up | Queue unconfirmed or late commitments with communication history. | suppliers.purchase_coordination.follow_up_queue | Suppliers / Purchase Coordination | Purchase; Supplier Connect | Order age and supplier contact timeline → follow-up. | Proposed |
| Delivery notification integration | Receive future verified supplier-to-shop progress notifications without trusting remote status as final receipt. | suppliers.purchase_coordination.inbound_delivery_notification | Suppliers / Purchase Coordination | Supplier Connect; Purchase | Future authenticated supplier event → locally reviewable coordination status. | Future |

### 6. Supplier Credit & Ledger

**Purpose:** Present supplier-facing payable terms and linked statements, while Credit & Dues owns balances/allocation, Cash Handling owns actual payment posting, and Returns owns credit adjustment decisions.

**Display items:** Supplier terms, payable readout, due ageing, purchase invoices, itemized statement, advances, payment links, owner-confirmed collection status, credit adjustments and discrepancy flags.

**Submodule visibility key:** `suppliers.supplier_credit_ledger` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Supplier credit tab landing | Open a gated supplier-centric credit presentation surface, never a duplicate payable engine. | suppliers.supplier_credit_ledger.open | Suppliers / Supplier Credit & Ledger | Credit & Dues; Suppliers | Eligible local supplier identity → Credit-owned summary and links. | Proposed |
| Supplier payment terms display | Show locally approved relationship terms from Supplier Directory; do not use them to calculate independent balances. | suppliers.supplier_credit_ledger.payment_terms_view | Suppliers / Supplier Credit & Ledger | Supplier Directory; Purchase; Credit & Dues | Supplier relationship terms → read-only payment preference. | Proposed |
| Supplier credit limit | Display only Credit-owned supplier limit/exposure and approval state. | credit.accounts.supplier_credit_limit | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Purchase | Credit-approved current-branch supplier policy → local view. | Future |
| Outstanding balance | Show posted-payable minus allocated payment/approved adjustment balance from one Credit ledger. | credit.accounts.supplier_outstanding | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Dashboard | Credit-owned branch-scoped ledger calculation → read-only amount. | Future |
| Invoice-wise due ageing | Show invoice-linked due buckets from Credit, not a separately computed Supplier ledger. | credit.accounts.supplier_due_ageing | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Reports | Credit-owned due schedule → authorized ageing view. | Future |
| Purchase invoice reference | Open Purchase-posted supplier invoice without allowing Supplier-side invoice edits. | purchase.invoices.supplier_invoice_history | Purchase / Invoices | Suppliers / Supplier Credit & Ledger; Reports | Purchase invoice references → filtered history. | Future |
| Supplier itemized statement | Show a Credit-owned consolidated supplier statement with invoice/payment/credit references. | credit.accounts.supplier_statement | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Reports | Credit-ledger view → local statement and filter. | Future |
| Pay supplier handoff | Launch Cash Handling's single authorized disbursement flow; Supplier module does not execute payments. | cash.payments.make_supplier_payment | Cash Handling / Payments | Suppliers / Supplier Credit & Ledger; Credit & Dues | Eligible payable reference → Cash payment confirmation → Credit allocation. | Future |
| Payment allocation view | Display Credit-owned invoice allocation and avoid applying one payment twice. | credit.settlements.allocate_supplier_payment | Credit & Dues / Settlements | Suppliers / Supplier Credit & Ledger; Cash Handling | Confirmed Cash transaction reference → Credit idempotent invoice allocation. | Future |
| Supplier advance tracking | Display advances separately until Credit explicitly allocates them to an invoice. | credit.accounts.supplier_advances | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Purchase | Authorized advance source → Credit-owned separate balance → later allocation. | Future |
| Collector-payment owner acceptance | Track direct or collection-person payment acknowledgement: supplier-owner acceptance confirms; rejection remains declined. Do not self-certify sender claims. | credit.settlements.supplier_owner_payment_acceptance | Credit & Dues / Settlements | Suppliers / Supplier Credit & Ledger; Cash Handling; Supplier Connect | Locally recorded claim → verified approval/rejection workflow → Cash/Credit finalization; future identity contract. | Future |
| Supplier return credit note | Open Returns-owned approved return/credit adjustment, with Credit consuming it once. | returns.purchase_returns.supplier_credit_adjustment | Returns & Refunds / Purchase Returns | Suppliers / Supplier Credit & Ledger; Credit & Dues | Approved supplier return/credit note → idempotent Credit adjustment. | Future |
| Statement discrepancy request | Record a supplier statement disagreement as a case; financial adjustment remains with its owner. | suppliers.supplier_credit_ledger.statement_discrepancy_case | Suppliers / Supplier Credit & Ledger | Credit & Dues; Purchase; Returns | Supplier objection + linked immutable transaction references → review queue. | Proposed |
| Credit payment alert | Present due-date alerts sourced from Credit; Supplier module may only route to eligible actions. | suppliers.supplier_credit_ledger.due_attention | Suppliers / Supplier Credit & Ledger | Dashboard; Credit & Dues | Credit-owned due ageing → locally filtered notification and navigation. | Future |

### 7. Supplier Connect & Performance

**Purpose:** Manage supplier-specific communication and delivery/quality performance, and define a future opt-in supplier-to-retailer collaboration channel without exposing other-branch operations.

**Display items:** Supplier communication timeline, quality and timeliness score, issue history, opt-in connection, catalog availability, price alerts, shared orders, shipment proposals, recipient review and partner permission status.

**Submodule visibility key:** `suppliers.supplier_connect_performance` (**Proposed**; a locally effective `0` hides this tab, all entry points and its content; `1` permits evaluation of every function's own gate, not automatic access).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Performance landing | Display eligible supplier-specific quality and fulfilment indicators for this branch. | suppliers.supplier_connect_performance.open | Suppliers / Supplier Connect & Performance | Suppliers; Reports | Branch-scoped supplier activity → simple summary. | Proposed |
| On-time delivery score | Compare supplier promise and verified local accepted-delivery timestamps; disclose sample size. | suppliers.supplier_connect_performance.on_time_delivery_score | Suppliers / Supplier Connect & Performance | Purchase; Reports; Overview | Supplier commitments + Purchase receipt events → supplier performance. | Proposed |
| Delivery completion rate | Show completion/partial-delivery trends using Purchase-owned order facts. | suppliers.supplier_connect_performance.completion_rate | Suppliers / Supplier Connect & Performance | Purchase; Reports | Current-branch Purchase fulfilment references → rate. | Proposed |
| Quality and defect score | Calculate supplier-specific quality indicator only from confirmed local receipts/returns. | suppliers.supplier_connect_performance.quality_score | Suppliers / Supplier Connect & Performance | Returns & Refunds; Inventory; Reports | Accepted stock/approved supplier return references → quality indicator. | Proposed |
| Supplier issue register | Track communication and corrective-action follow-up, not Returns' formal credit/refund processing. | suppliers.supplier_connect_performance.issue_register | Suppliers / Supplier Connect & Performance | Purchase; Returns & Refunds | Supplier complaint and Purchase/Returns references → local case. | Proposed |
| Communication timeline | Record supplier calls, emails and explicitly user-shared messages with timestamp and actor. | suppliers.supplier_connect_performance.communication_history | Suppliers / Supplier Connect & Performance | Purchase Coordination; Directory | Local supplier contact events → privacy-filtered timeline. | Proposed |
| Preferred-partner review | Offer a manual preferred/at-risk assessment using transparent supplier-specific criteria. | suppliers.supplier_connect_performance.partner_review | Suppliers / Supplier Connect & Performance | Supplier Catalog; Quotations | Supplier performance and user-approved criteria → advisory status. | Proposed |
| Partner connection request | Allow future opted-in supplier and shop to exchange identity-only connection requests. | suppliers.supplier_connect_performance.connection_request | Suppliers / Supplier Connect & Performance | Future Integration: Supplier KALLAH application | Consent and identity validation → centrally transported request → local authorized partner link. | Future |
| Supplier-shop sharing consent | Enable owner-approved permissions for catalog, price, availability or order exchange independently; default to no sharing. | suppliers.supplier_connect_performance.sharing_consent | Suppliers / Supplier Connect & Performance | Future Integration: Supplier KALLAH application; Administration | Explicit current-branch owner permission → limited scopes; no customer/sales data exposure. | Future |
| Permissioned supplier catalog updates | Review partner-shared items and price changes; do not overwrite Inventory product or pricing automatically. | suppliers.supplier_connect_performance.shared_catalog_inbox | Suppliers / Supplier Connect & Performance | Supplier Catalog; Inventory; Purchase | Future supplier feed → local authenticated proposal → explicit approval. | Future |
| Live availability indicator | Display shared supplier availability only with source timestamp and non-guaranteed status. | suppliers.supplier_connect_performance.shared_availability | Suppliers / Supplier Connect & Performance | Supplier Catalog; Purchase | Permitted supplier message → local cached availability label. | Future |
| Supplier-to-shop purchase request | Send future retailer-originating approved purchase requests to linked supplier without turning them into confirmed PO until Purchase authorizes. | suppliers.supplier_connect_performance.partner_order_request | Suppliers / Supplier Connect & Performance | Purchase; Future Integration: Supplier KALLAH application | Approved branch request → sync-mediated supplier delivery → Purchase canonical state. | Future |
| Supplier-shipped quantity proposal | Receive supplier-entered product/quantity sent to shop's KALLAH ID as a branch-addressed proposal, not uncontrolled inventory mutation. | suppliers.supplier_connect_performance.shipment_proposal | Suppliers / Supplier Connect & Performance | Purchase; Inventory; Future Integration: Supplier KALLAH application | Authenticated partner shipment → authorized branch-specific local inbox → Inventory/Purchase acceptance. | Future |
| Auto-inward policy handoff | If owner later approves automatic receipt, invoke Inventory's canonical safeguarded receipt exactly once, with mismatch/return recovery; no Supplier-owned stock engine. | inventory.stock_ledger.record_purchase_receipt | Inventory & Stock / Stock Ledger | Supplier Connect & Performance; Purchase | Verified shipment and accepted auto-post policy → Inventory local durable stock movement; conflict policy pending. | Future |
| Partner payment acknowledgement | Show supplier-owner accept/reject outcome for collector or direct payment claims, without changing Cash/Credit until authenticated. | credit.settlements.supplier_owner_payment_acceptance | Credit & Dues / Settlements | Supplier Connect & Performance; Cash Handling; Supplier Credit & Ledger | Authorized owner confirmation event → Cash/Credit settlement finalization; future integration. | Future |
| Performance reporting handoff | Open Reports-owned supplier period trends/export rather than building a second report engine. | reports.suppliers.supplier_performance_report | Reports & Analytics / Suppliers | Supplier Connect & Performance; Dashboard | Reports reads local branch supplier/Purchase/Returns facts → detailed analysis. | Future |


## C. Cross-Module Dependency Matrix

Each row describes **one interaction**. A consumer cannot create a duplicate canonical key or bypass the owning module's local permission validation. External owner keys without a published owner contract are provisional and marked **Needs Verification**.

| Function Key | Owner | Consumers | Expected interaction |
| --- | --- | --- | --- |
| suppliers.supplier_directory.create_supplier | Suppliers / Supplier Directory | Purchase; Administration; Supplier Catalog | Directory owns the supplier profile; Purchase selects an authorized active-branch supplier. |
| suppliers.supplier_directory.branch_eligibility | Suppliers / Supplier Directory | Purchase; Quotations; all Suppliers tabs | No route or local record may resolve another branch's partner operations. |
| suppliers.supplier_directory.relationship_terms | Suppliers / Supplier Directory | Purchase; Credit & Dues | Commercial defaults may be consulted; Credit alone governs posted dues. |
| admin.data_management.confirm_local_import | Administration / Data Management | Suppliers / Supplier Directory | Existing local Owner/Manager-gated importer; no duplicate Supplier import implementation. |
| admin.data_management.duplicate_record_check | Administration / Data Management | Suppliers / Supplier Directory | Reuse current import matching; resolve unsafe tenant-wide identity collisions. |
| suppliers.supplier_catalog.link_product | Suppliers / Supplier Catalog | Inventory; Purchase | Link an Inventory-owned item to Supplier commercial offers. |
| inventory.products.product_lookup | Inventory & Stock / Products | Supplier Catalog; Quotations; Purchase | Use Inventory master identity and units; provisional external key. |
| suppliers.supplier_catalog.supplier_price | Suppliers / Supplier Catalog | Purchase; Quotations; Inventory | Supplier offer feeds sourcing; only owning module posts final cost/stock changes. |
| suppliers.supplier_catalog.minimum_order_quantity | Suppliers / Supplier Catalog | Purchase | MOQ is advisory input to Purchase-owned PO validation. |
| suppliers.supplier_catalog.inbound_catalog_review | Suppliers / Supplier Catalog | Supplier Connect; Purchase | Permissioned partner update requires local review before use. |
| suppliers.quotations_comparison.price_comparison | Suppliers / Quotations & Comparison | Purchase; Reports | Normalized comparison supports supplier choice, not purchase posting. |
| suppliers.quotations_comparison.select_offer | Suppliers / Quotations & Comparison | Purchase | Qualified quote selection supplies only a proposed PO input. |
| purchase.orders.create_purchase_order | Purchase / Orders | Quotations & Comparison; Purchase Coordination | Only Purchase creates, edits, validates and commits POs. |
| purchase.orders.pending_supplier_orders | Purchase / Orders | Suppliers / Overview | Show Purchase-owned pending supplier orders read-only. |
| purchase.orders.purchase_order_detail | Purchase / Orders | Suppliers / Purchase Coordination | Supplier tab deep-links to canonical PO view. |
| suppliers.purchase_coordination.record_acknowledgement | Suppliers / Purchase Coordination | Purchase | Supplier acknowledgement is evidence; Purchase authorizes final order status. |
| suppliers.purchase_coordination.delivery_commitment | Suppliers / Purchase Coordination | Purchase; Inventory | Delivery promises inform schedules but do not create stock. |
| purchase.receipts.partial_receipt_status | Purchase / Receipts | Suppliers; Inventory | Use Purchase-owned receipt progress and Inventory accepted quantities. |
| inventory.stock_ledger.record_purchase_receipt | Inventory & Stock / Stock Ledger | Purchase; Purchase Coordination; Supplier Connect | One guarded stock movement owner for accepted deliveries or future auto-inward. |
| returns.purchase_returns.supplier_credit_adjustment | Returns & Refunds / Purchase Returns | Suppliers / Credit & Ledger; Credit & Dues | Returns approves credit-note effect; Credit applies an adjustment once. |
| credit.accounts.supplier_outstanding | Credit & Dues / Accounts | Suppliers / Overview; Supplier Credit & Ledger; Dashboard | One source for posted supplier payable balance; supplier pages only display. |
| credit.accounts.supplier_due_ageing | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Reports | Credit owns due schedule and ageing methodology. |
| credit.accounts.supplier_statement | Credit & Dues / Accounts | Suppliers / Supplier Credit & Ledger; Reports | Credit assembles statement from posted references. |
| cash.payments.make_supplier_payment | Cash Handling / Payments | Suppliers / Supplier Credit & Ledger; Credit & Dues | Cash performs validated payment posting, not Suppliers. |
| credit.settlements.allocate_supplier_payment | Credit & Dues / Settlements | Suppliers / Supplier Credit & Ledger; Cash Handling | Credit allocates the confirmed Cash transaction once. |
| credit.settlements.supplier_owner_payment_acceptance | Credit & Dues / Settlements | Suppliers / Supplier Credit & Ledger; Supplier Connect; Cash Handling | Supplier-owner accept/reject of direct or collection-person claim; no self-confirmed settlement. |
| suppliers.supplier_connect_performance.quality_score | Suppliers / Supplier Connect & Performance | Purchase; Returns; Reports | Supplier rating consumes authoritative received/returned activity. |
| suppliers.supplier_connect_performance.connection_request | Suppliers / Supplier Connect & Performance | Future supplier application; Administration | Future connection permission is explicit and minimally scoped. |
| suppliers.supplier_connect_performance.sharing_consent | Suppliers / Supplier Connect & Performance | Future supplier application; Administration | Owner-approved category-by-category data exchange; no cross-branch operations. |
| suppliers.supplier_connect_performance.shipment_proposal | Suppliers / Supplier Connect & Performance | Inventory; Purchase; future supplier application | Supplier-shipped quantities stay unposted until accepted by Inventory/Purchase rules. |
| reports.suppliers.supplier_performance_report | Reports & Analytics / Suppliers | Supplier Connect; Dashboard | Reports owns detailed trend analysis and export; Supplier owns relationship facts. |
| admin.access_security.access_denied_feedback | Administration / Access & Security | All Suppliers tabs | Use one shared denial/upgrade feedback contract when permission fails. |

### Future Integration boundaries

- **Purchase and Inventory:** A supplier quotation/dispatch is not a PO, posted purchase invoice or goods receipt. The Purchase owner must authorize procurement state and Inventory must own accepted stock movements. The proposed supplier-entered shipment-to-shop-KALLAH-ID workflow may lead to automated stock inward **only after** future local consent, authenticity, exact branch mapping, product/quantity matching, idempotency and reversal rules are approved.
- **Credit & Dues and Cash Handling:** Supplier payment may be made directly or via a collection person. A supplier's claimed receipt remains pending until an authenticated supplier owner accepts; a rejected request remains declined. The eventual Cash payment state and Credit allocation must follow one validated local contract; no Supplier-ledger duplicate. Posted payable derives from eligible Purchase invoices and approved settlement/return adjustments; neither an unfulfilled PO nor an unallocated advance is an invoice settlement.
- **Returns & Refunds:** Return authorization, receipt/credit-note decision and financial correction belong to Returns, with one Credit adjustment and any relevant Inventory movement executed by their respective owners.
- **Administration and data import:** Existing Supplier master imports remain under Administration. Supplier pages may deep-link to it only after same entitlement checks; do not replicate file parsing/limits/role verification. Existing supplier phone matching can identify a tenant-level record from another branch, so **no safe cross-branch edit/read may be assumed** until a separate branch-isolation resolution.
- **Reports and Dashboard:** Overview/Performance are lightweight supplier indicators. Historical price trends, full period comparison, statements/export and comprehensive dashboards go through their owner module; neither module may show another branch's operational or monetary data.
- **Supplier-to-shop B2B:** Owner-controlled opt-in to catalog, offered price, availability, PO messages and shipment evidence is **Future Integration**. No live supplier connection, remote pricing guarantee, cross-app sync protocol or automatic local stock posting has been verified. Revocation, delays, offline conflicts, authenticity and role restrictions require approval.
- **SystemSync / SyncEngine:** An hourly centrally governed module/feature/plan refresh does not become a business-transaction API. Supplier business changes remain local-first with queued sync where authorized; system catalogs are not business PUSH events. No changes to APIs, hosted databases or centrally controlled feature configuration are authorized here.

## D. Functional Acceptance Criteria (for separately approved implementation)

1. The Suppliers module shows only if its activated local SQLite module setting permits it. Each of the seven proposed tabs appears only when its effective `suppliers.<submodule>` key and actor/device/plan role permit it.
2. Every function key set to `0` removes every related control, menu, shortcut, chart and entry path across Suppliers and other consumers. Direct service/route invocation fails closed and uses consistent restricted/upgrade feedback.
3. Every supplier list, quote, catalog link, PO pointer, payable indicator, performance metric and cached B2B message remains confined to the activated, authorized branch. Tests with a foreign branch ID or a tenant-level duplicate do not leak or mutate foreign operations.
4. On Android and Windows, every permitted local Supplier-owned business operation succeeds without network once activation policy is available; sync replay is idempotent and does not re-create events or reference another branch.
5. Seven Supplier screens reuse the common submodule navigation and theme without changing unrelated module templates. Overview remains first/non-reorderable; swiping moves the visible active tab into view; five-second idle auto-hide and scroll/activity reveal work without truncated long labels.
6. Supplier profiles enforce validation, local authorized duplicate review, sensitive-field masking, lifecycle history, and owner/manager/employee role rules once approved. Existing Administration bulk import continues as the single upload engine.
7. Supplier catalog links Inventory-owned products without creating another product master, overwriting retail selling price or changing stock. MOQ, unit and price comparisons use qualified, explicitly labelled commercial assumptions.
8. RFQ, quotation, sourcing and supplier acknowledgements do not automatically create, change or pay Purchase documents. Only the Purchase owner can authorize a PO and receipt-document lifecycle.
9. Only verified owner-module acceptance can result in an Inventory stock inward; supplier dispatch or remote shipment claims by themselves cannot change on-hand quantity. Future auto-inward must have explicit consent, matching, duplicate protection and mismatch handling.
10. Supplier payables, invoice ageing, advances, credit notes, payments and statement allocations have exactly one authoritative Credit/Cash/Returns owner. A PO alone never creates outstanding and a return/advance/settlement cannot count twice.
11. Direct/collection-person supplier payment claims remain pending until authenticated supplier-owner acceptance or declined on rejection; their Cash and Credit effects are not assumed without an approved contract.
12. Supplier performance is attributable to local Purchase/Returns evidence and displays denominator/time definitions. Detailed trend analytics/export route to Reports, while Dashboard owns general branch-level KPIs.
13. No supplier collaboration is silently activated. Owner approval, explicit data-sharing categories, authenticated KALLAH identity, active-branch scope and revocation all precede any future partner data exchange.
14. Missing owner modules, proposed keys, schema designs, hosted APIs and permission mappings remain documented as dependencies; this document is not evidence that those implementations exist.
15. Implementation needs its own approved change list, precise path scope, automated tests, device checks and commit verification; the documentation-only commit does not claim Flutter test or build execution.

## E. Open Decisions / Conflicts / Needs Verification

| ID | Unresolved reference, ownership decision or approval | Status |
| --- | --- | --- |
| NV-01 | None of the seven Supplier tab pages or Supplier-specific business service exists in the inspected folder; current code is a `.gitkeep` placeholder. The visual template style and tab-order persistence are not approved. | Needs Verification |
| NV-02 | The actual synchronized `app_features` supplier submodule/function keys and entitlement mappings were not read from a live activated device. All `suppliers.*` IDs in this document are proposed. | Needs Verification |
| NV-03 | The `suppliers` ID is verified in bundled JSON, while the hosted `Supplier` feature-group label and actual remotely published namespace may differ. Match catalog keys without renaming active contracts. | Needs Verification |
| NV-04 | Credit & Dues is discussed as a separate hosted feature group, but the 15 approved direct folders do not include a Credit folder or Credit module functional document. All `credit.*` keys and final owner interfaces require verification. | Needs Verification |
| NV-05 | Earlier Supplier-module discussion placed supplier credit/ledger inside Suppliers, but the later separate Credit module owns authoritative payable calculations and settlements. This document makes the Supplier tab a consumer; confirm final Credit contract. | Needs Verification |
| NV-06 | Purchase, Cash Handling, Returns & Refunds and Reports folders have no matching committed Functional Expectation document in the inspected tree. Their external canonical keys are provisional and must be reconciled with their future owner documents. | Needs Verification |
| NV-07 | The approved import service's supplier identity matching can reuse an existing tenant-level same-phone party without checking that party's operational branch. This conflicts with strict active-branch isolation; resolve before Supplier Directory is implemented. | Needs Verification |
| NV-08 | Manual supplier creation/edit, supplier profile role matrix, duplicate/merge policy, supplier-specific quotas and protected tax/bank fields require separate approval and implementation tests. | Needs Verification |
| NV-09 | Supplier Catalog product mapping, MOQ, cost tiers, pack conversions, preferred supplier tie-breaks and price-validity rules require explicit business definitions and Inventory/Purchase coordination. | Needs Verification |
| NV-10 | RFQ, quote expiry, negotiated price approval, freight/tax estimate and quotation attachment policy are proposals; no verified Purchase integration contract exists. | Needs Verification |
| NV-11 | Partial delivery, supplier acknowledgement, Purchase order amendment and accepted goods-receipt workflow keys require owner-module verification; neither dispatch nor supplier assertion may directly mutate stock. | Needs Verification |
| NV-12 | Supplier balances, advances, invoices, due ageing and statement reconciliation require a single Credit-owned ledger contract. No payable amount may be inferred from an unposted PO. | Needs Verification |
| NV-13 | Direct versus collection-person payment acknowledgement requires authenticated supplier-owner identity, acceptance/rejection evidence, offline reconciliation and a decision on when Cash posting becomes final. | Needs Verification |
| NV-14 | B2B supplier-to-shop connection, retail-shop KALLAH ID, data-sharing scope, consent, partner verification, message delivery and revocation are Future Integration without a deployed end-to-end contract. | Needs Verification |
| NV-15 | Automatic retailer stock increase from supplier-shipped quantities conflicts with safe local receipt/quantity validation unless a separate approved auto-acceptance policy, duplicate protection and mismatch recovery exist. | Needs Verification |
| NV-16 | Supplier KPI weighting, quality defect attribution, on-time measurement, thresholds, report export ownership and the definition of preferred partner are not approved. | Needs Verification |
| NV-17 | Supplier data can be intentionally branch-specific, while the existing import and some party identities are tenant-linked. Any shared identity must not expose other-branch contact associations, invoices, dues, prices, stock, orders or payments. | Needs Verification |
| NV-18 | Complete verbatim transcripts of all 15 other module conversations were not available. Cross-check used project-level decisions and the four committed functional expectation documents; inaccessible details remain unverified. | Needs Verification |
| NV-19 | No Supplier UI, feature-catalog runtime check, local database execution, Flutter analyzer, unit/widget test, Android build or Windows build was performed for this documentation-only change. | Needs Verification |

### Explicit ownership resolutions

- **Suppliers versus Credit:** The current seven-tab Supplier proposal includes “Supplier Credit & Ledger,” but the later separately proposed Credit & Dues business owner must calculate and allocate liabilities. Keep the Supplier tab as a permission-aware statement and navigation surface, not a second ledger or payment engine. Resolve final canonical `credit.*` keys when the Credit owner specification is approved.
- **Suppliers versus Purchase:** “Purchase Coordination” includes supplier-facing status, confirmations and dates; the Purchase module exclusively owns order posting and accepted purchase-document lifecycle. A quote recommendation is not automatically an order.
- **Suppliers versus Inventory:** A supplier-confirmed shipment is not stock on hand. Any future supplier-to-shop automatic inward must invoke the same Inventory-owned guarded stock operation and is conditional on explicit approval and data verification.
- **Registered versus hosted key:** Existing seed module ID `suppliers` is verified. Supplier submodule/function namespace is proposed as `suppliers.*`. Hosted feature-group names and actual `app_features` values must be confirmed; do not silently migrate or duplicate a deployed key.
- **Branch isolation versus supplier identity reuse:** Existing Administration importer may match tenant-level supplier phone and update an existing party. The later owner rule forbids foreign-branch operational access. Resolve scope and legal identity-sharing separately before using that behavior from a Supplier Directory.
- **Documentation versus delivery:** The seven submodules and B2B scenarios in this document are proposed or future; implementation still requires specific file-by-file approval. The existing folder remains structurally unchanged by adding this document.

## F. Source References

### Inspected repository source on `v1.0.1`

- [`.ai/AGENT_RULES.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/AGENT_RULES.md) — approved repository/path controls, reuse, direct 15-folder structure, local-first requirements.
- [`.ai/PROJECT_CONTEXT.md`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/.ai/PROJECT_CONTEXT.md) — chronological project decisions; active branch constraints, SystemSync, architecture and approved common UI changes.
- [`Suppliers.json`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/Data%20Inject/Modules/Suppliers.json) and [`suppliers/.gitkeep`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/suppliers/.gitkeep) — verified module ID/metadata and the previously empty Supplier feature folder.
- [`app.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/app.dart), [`app_data_provider.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/app_data_provider.dart), [`app_database.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/app_database.dart) — current activated local module navigation and SQLite branch-scoped catalog access.
- [`system_sync.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/system_sync/system_sync.dart) and [`sync_engine.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/sync_engine.dart) — centralized configuration refresh versus queued business sync.
- [`sub_module_navigation.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/ui_kit/sub_module_navigation.dart) — fixed Overview, active swipe/tab scroll, idle and activity behavior.
- [`data_import_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/data_import_page.dart), [`data_import_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/data_import_service.dart) — implemented Supplier dataset import and existing tenant-level phone matching.
- [Administration Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/Functional%20Expectation.md), [Branches Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/branches/Functional%20Expectation.md), [Employees Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/employees/Functional%20Expectation.md), [Customers Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/customers/Functional%20Expectation.md) — committed ownership, key conventions, import and branch-permission cross-references.
- Existing Inventory, Orders and Sales source code was located; their Supplier integration behavior is not inferred to be implemented. Purchase, Cash, Returns and Reports had no equivalent active pages in the inspected branch.

### Conversation and decision topics cross-referenced

- **Suppliers Module Development (21 November 2026, this conversation):** Seven proposed submodules; supplier-specific ownership; procurement, payment, stock, return and expense separation; opted-in Supplier-to-Shop Smart Connect concept. No Suppliers implementation approval was issued in this conversation.
- **Project-wide supplier B2B and payment discussions (20 November 2026):** Supplier entry of shipped products/quantities addressed to a retailer KALLAH ID; direct or collection-person supplier payment with supplier-owner acceptance/rejection. Treated as Future Integration, not deployed functionality.
- **Dashboard Module Overview, Branches and System Sync discussions (19–21 November 2026):** strict one-branch POS, inter-branch transfer exception, no other-branch operational data, and local synchronized module/feature visibility.
- **Shared Sub Module Template (21 November 2026):** Overview first and fixed, active-tab visibility, swipe navigation and five-second idle hide.
- **Administration, Customer, Employee, Inventory & Stock, Purchase, Cash Handling, Credit & Dues, Returns & Refunds, Expenses and Reports & Analytics module discussions:** high-level responsibility boundaries cross-checked where available. Complete independent transcripts/links for all other module conversations were not available; do not infer additional approval from their names.

## G. Documentation Counts and Scope

- **Supplier submodules:** 7 proposed; **Supplier submodules implemented:** 0.
- **Functional table rows:** 94; **distinct canonical keys referenced:** 91; **Supplier-owned function rows:** 71; **cross-owned function rows:** 23.
- **Status distribution:** Implemented 2 (existing Administration import only); Proposed 61; Future 31.
- **Cross-module dependency matrix entries:** 32; **Open Decisions / Needs Verification:** 19.
- **Scope of this delivery:** Only `lib/features/suppliers/Functional Expectation.md` is created/updated in `v1.0.1`. No other folder, source file, database, API, module/feature configuration, CI setting or hosted environment is changed. No Flutter/analyzer/device tests were executed.
