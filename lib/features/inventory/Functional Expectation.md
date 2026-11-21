# KALLAH POS — Inventory & Stock Module Functional Expectation

**Repository:** `mani-baskar/App_Kallah_POS`  
**Branch:** `v1.0.1`  
**File:** `lib/features/inventory/Functional Expectation.md`  
**Reviewed:** 21 November 2026  
**Document purpose:** Functional and ownership reference only. This document does not approve code, database, feature-configuration, API or folder changes.

## A. Module Overview

**Module:** Inventory & Stock  
**Verified module ID:** `inventory`  
**Approved submodules:** 7  
**Objective:** Manage product/category/unit references, active-branch pricing, local stock balances, physical counts, ledger history and replenishment alerts. Do not duplicate Purchase Orders, Sales invoices, returns/refunds, supplier profiles, credit settlements, inter-branch transfer requests, Dashboard assembly or Reports exports.

**Existing application state:** The seven Inventory Dart submodule pages are connected from `InventoryPage` through the shared Template 03 `UiSubModuleStyle.iconLabelTabs` UI. Data comes from `InventoryService` and the device's activated encrypted local SQLite. A long press can reorder tabs and `ui.inventory.tabs` persists the presentation order. The old temporary WhatsApp test now belongs to the developer Test gallery and is not an Inventory function.

### Seven submodule definitions

| # | Submodule | Dart file | UI tab ID | Proposed submodule visibility key | Source status |
| --- | --- | --- | --- | --- | --- |
| 01 | Overview | `inventory_overview_page.dart` | `overview` | `inventory.overview` | Implemented page |
| 02 | Products | `inventory_products_page.dart` | `products` | `inventory.products` | Implemented page |
| 03 | Categories & Units | `inventory_categories_units_page.dart` | `categories` | `inventory.categories_units` | Implemented page |
| 04 | Stock Balance | `inventory_stock_balance_page.dart` | `balance` | `inventory.stock_balance` | Implemented page |
| 05 | Stock Count & Adjustment | `inventory_count_adjustment_page.dart` | `count` | `inventory.count_adjust` | Implemented page |
| 06 | Stock Ledger | `inventory_stock_ledger_page.dart` | `ledger` | `inventory.stock_ledger` | Implemented page |
| 07 | Reorder & Alerts | `inventory_reorder_alerts_page.dart` | `alerts` | `inventory.reorder_alerts` | Implemented page |

### Status definition

- **Implemented:** The specific underlying UI or shared service operation is observable in the inspected branch source. This does **not** prove that the proposed canonical feature key is present in the live catalog, enforced everywhere, runtime-tested or deployed to devices.
- **Proposed:** Expected user-facing behavior, permission contract or integration has not been verified end to end.
- **Future:** Deferred capability requiring separate approved scope, compatibility rules and integration.
- **Needs Verification:** Source, deployed feature code, conflicting contract, runtime evidence or complete related conversation could not be confirmed.

### Canonical keys and mandatory visibility

1. **Module:** the existing local SQLite modules configuration is authoritative after activation. Module ID `inventory` with `0` must be hidden and denied; `1` means eligible for further authorization, not unconditional access.
2. **Submodule:** proposed local features settings `inventory.<submodule>` with `0` must remove the tab, quick link, menu entry and deep-link target. A value of `1` still requires role, device, plan and current-branch policy.
3. **Function:** one canonical dot-separated lowercase snake_case key `inventory.<submodule>.<function>` owns all button, option, context menu, chart/card, shortcut, gesture and consumer entry visibility. A `0` hides/disables every such entry. Consumers do not define alias feature keys for the same business operation.
4. **Direct invocation:** always recheck effective local module, submodule, function, actor/device, plan and branch access in the owning operation; reject with a role-restriction or plan-upgrade message where appropriate, without partial business writes.
5. **Runtime gap:** approved tab IDs are short identifiers (such as `balance` and `count`), not proof of hosted feature codes. Existing Inventory screens do not yet perform complete canonical feature-by-feature visibility checks. This document proposes effective `inventory.*` keys and does not claim that they are currently deployed.
6. **Dynamic catalog:** centrally managed feature groups and codes are replicated into the current activated branch's local configuration even if disabled; effective enabled status determines visible access, never whether the catalog row exists. Credit is an example of a new recognized group that may exist locally without a dedicated Dart module page.
7. **Single branch:** EVERY Inventory/business view and operation is limited to the authorized active `branch_id` and tenant. Other branches' stock, prices, people, finances, sales and operational details must not be shown or imported. A future addressed Branches-owned transfer handoff is the only narrow exception; it must not turn POS into an all-branches application.
8. **Offline-first:** all business calculations, reads and writes are local encrypted SQLite work. Hosting is used only for authorized backup, synchronization and centrally managed configuration distribution; it does not execute live POS stock decisions.
9. **Reuse:** Admin owns generic Excel/CSV import, role/plan controls and printer settings. Inventory owns product data and stock effects. Sales, Purchase, Returns and Branches own their respective business document/transfer lifecycle and may invoke one Inventory stock-movement contract only when approved.

### Verified implementation decisions

| Decision | Current behavior | Status |
| --- | --- | --- |
| Module navigation | Seven independent Inventory screens; Template 03; local tab reorder preference. | Implemented |
| Product masters | Product/category/unit editing and branch price/reorder settings reuse existing DataImportService validation, access and quotas. | Implemented |
| Stock quantity | Current branch balance is calculated from recorded signed movements; no independent editable stock total is displayed. | Implemented |
| Physical adjustment | Counted quantity minus recorded balance creates a reasoned signed adjustment; equal count creates no event. | Implemented |
| Stock Ledger | Read-only recent 200 movements with reason filters; complete history paging/source drill-down not present. | Implemented |
| Reorder | Local low/out alerts and simple minimum-gap suggestion; no Purchase Order creation. | Implemented |
| Granular function visibility | Effective feature key must hide both UI and direct business execution; not yet integrated in Inventory pages. | Proposed |
| Cross-module postings | Shared stock-once contracts for receipts/returns/transfers and centralized sale stock posting need owner integration. | Future |

## B. Submodule Functional Tables

Rows use the owning module's canonical key. Reusing the same function in another module does not create a second key. `Implemented` labels refer to observed underlying behavior only; per-key gate deployment remains `Needs Verification`.

### 1. Overview

**Purpose:** Summarize current-branch inventory conditions and offer navigation to Inventory operations, not a replacement for the global Dashboard or advanced Reports.

**Displayed items:** Inventory overview heading, four KPI cards, last six local movement previews, contextual messages, and Template 03 tab navigation.

**Submodule visibility key:** `inventory.overview` (proposed; runtime gating Needs Verification). **Current tab ID:** `overview`. **Existing page:** `lib/features/inventory/inventory_overview_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Overview landing | Load and present the active-branch Inventory snapshot and readable empty/error states. | `inventory.overview.open` | Inventory & Stock / Overview | Inventory; Home navigation | InventoryPage → InventoryService.load → InventorySnapshot → Overview UI. | Implemented |
| Seven-tab navigation | Use shared Template 03 tabs with synchronized selection by tapping or swiping content. | `inventory.overview.navigate_tabs` | Inventory & Stock / Overview | All Inventory submodules | InventoryPage → UiSubModuleNavigation.iconLabelTabs → corresponding page. | Implemented |
| Long-press tab reorder | Allow moving the seven Inventory tabs without affecting stock records or permissions. | `inventory.overview.reorder_tabs` | Inventory & Stock / Overview | All Inventory submodules | UI Kit reorder callback → InventoryPage local tab state. | Implemented |
| Restore saved tab order | Persist and restore the stable seven-tab order using existing device-local UI preference storage. | `inventory.overview.restore_tab_order` | Inventory & Stock / Overview | All Inventory submodules | InventoryPage ↔ AppDataProvider ui.inventory.tabs. | Implemented |
| Product count | Count active product masters in the loaded tenant catalog; distinguish them from branch-stocked products. | `inventory.overview.product_count` | Inventory & Stock / Overview | Inventory; Dashboard | InventorySnapshot.products → count KPI. | Implemented |
| Estimated stock value | Display current-branch stock quantity multiplied by saved cost price; label this an estimate, not accounting profit. | `inventory.overview.stock_valuation` | Inventory & Stock / Overview | Inventory; Dashboard; Reports | InventorySnapshot.stocked + current branch costs → value KPI. | Implemented |
| Low-stock count | Count positive-stock items at or below their positive configured minimum. | `inventory.overview.low_stock_count` | Inventory & Stock / Overview | Inventory; Dashboard; Branches | Current branch quantities + reorder threshold → low count KPI. | Implemented |
| Out-of-stock count | Count stocked items with zero or negative on-hand quantity. | `inventory.overview.out_of_stock_count` | Inventory & Stock / Overview | Inventory; Dashboard; Purchase | Current branch quantity → out count KPI. | Implemented |
| Recent stock activity | Show the six most recent loaded branch movements, with item, reason and signed quantity. | `inventory.overview.recent_activity` | Inventory & Stock / Overview | Inventory; Dashboard | InventorySnapshot.movements → read-only recent activity cards. | Implemented |
| Explicit active branch label | Show the actual authorized current branch name/code instead of a generic branch-scope caption. | `inventory.overview.active_branch_label` | Inventory & Stock / Overview | Inventory; Branches | Activation-bound local branch identity → non-switchable label. | Proposed |
| Permission-filtered summary | Hide KPI cards and deep links when a canonical function/submodule is disabled or actor access is denied. | `inventory.overview.permission_filtered_cards` | Inventory & Stock / Overview | Inventory; Dashboard | Local effective module/feature policy + role/plan → gated cards and links. | Proposed |
| Recent activity date window | Provide optional movement date filtering without altering the current on-hand totals. | `inventory.overview.activity_date_window` | Inventory & Stock / Overview | Inventory; Reports | Local period selection → read-only filtered movement list. | Future |

### 2. Products

**Purpose:** Maintain product identity, classification, barcode text, branch prices and thresholds, reusing Administration Data Import for validated local writes.

**Displayed items:** Search input, product cards, Add button, Edit product and Price / reorder level actions, product dialog and branch-pricing dialog.

**Submodule visibility key:** `inventory.products` (proposed; runtime gating Needs Verification). **Current tab ID:** `products`. **Existing page:** `lib/features/inventory/inventory_products_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Product directory | List active product records and current-branch details where associated pricing exists. | `inventory.products.list_products` | Inventory & Stock / Products | Inventory; Sales; Purchase; Suppliers | InventorySnapshot.products → list cards. | Implemented |
| Product search | Filter products by local name, product code and barcode text. | `inventory.products.search_products` | Inventory & Stock / Products | Inventory; Sales | Text search → existing loaded product list. | Implemented |
| Product lookup contract | Expose one reusable product identity/category/unit selection contract to consumers rather than copied masters. | `inventory.products.product_lookup` | Inventory & Stock / Products | Sales; Orders; Purchase; Suppliers | Inventory-owned lookup → consumer selection; reusable cross-module contract pending. | Proposed |
| Product summary details | Display code, assigned unit/category, barcode and branch selling/cost price where present. | `inventory.products.product_details` | Inventory & Stock / Products | Inventory; Sales | Local product snapshot → product card metadata. | Implemented |
| Create product | Create a valid product with code, name, active unit and optional category/barcode. | `inventory.products.create_product` | Inventory & Stock / Products | Inventory; Administration | Product dialog → InventoryService.saveMaster → DataImportService.commit. | Implemented |
| Edit product | Edit supported product fields while keeping the stable product code and historical references intact. | `inventory.products.edit_product` | Inventory & Stock / Products | Inventory; Sales; Purchase | Product editor → shared authorized import update → refresh. | Implemented |
| Assign category | Select an eligible active category or Uncategorized for a product. | `inventory.products.assign_category` | Inventory & Stock / Products | Inventory; Sales; Reports | Category master → product field → shared validation. | Implemented |
| Assign unit | Select an eligible active unit; do not imply editable quantity precision here. | `inventory.products.assign_unit` | Inventory & Stock / Products | Inventory; Sales; Purchase | Unit master → product field → authorized update. | Implemented |
| Barcode text capture | Enter or edit barcode/QR text manually; camera or hardware scanning is not yet present. | `inventory.products.barcode_text_entry` | Inventory & Stock / Products | Inventory; Sales | Product text input → product master. | Implemented |
| Barcode uniqueness | Reject conflicting barcode values through the already implemented Administration importer validation. | `inventory.products.barcode_uniqueness` | Inventory & Stock / Products | Inventory; Administration; Sales | InventoryService.saveMaster → DataImportService product validation. | Implemented |
| Branch selling price | Maintain selling price only for the device's authorized branch. | `inventory.products.selling_price` | Inventory & Stock / Products | Inventory; Sales; Reports | Price dialog → existing local import transaction → updated branch price. | Implemented |
| Branch cost price | Maintain the currently recorded branch cost for stock-value estimates; do not replace supplier quotes. | `inventory.products.cost_price` | Inventory & Stock / Products | Inventory; Purchase; Reports | Price dialog → local branch commercial values. | Implemented |
| Reorder threshold | Maintain the saved branch minimum level for stock alerts. | `inventory.products.reorder_level` | Inventory & Stock / Products | Inventory; Purchase; Dashboard | Price dialog → stored branch threshold → alert refresh. | Implemented |
| One-time opening stock | Capture optional initial stock once; reject any replay when movements already exist. | `inventory.products.opening_stock` | Inventory & Stock / Products | Inventory; Administration Data Management | Price import → existing opening-event guard → Stock Ledger. | Implemented |
| Master edit authorization | Reuse linked Owner/Manager device checks and synced plan limits before product/price edits. | `inventory.products.master_write_access` | Inventory & Stock / Products | Inventory; Administration | InventoryService.saveMaster → DataImportService.commit policy checks. | Implemented |
| Product deactivation | Permit safely authorized deactivation/reactivation while keeping historic transactions readable. | `inventory.products.product_lifecycle` | Inventory & Stock / Products | Inventory; Sales; Purchase | Approved lifecycle decision → local eligible product status → consumers. | Future |
| Product image and labels | Link approved media and print compatible barcode/shelf labels using shared device printer configuration. | `inventory.products.product_media_labels` | Inventory & Stock / Products | Inventory; Administration | Product identity → approved media + Admin printer configuration. | Future |
| Scanner lookup | Resolve approved camera/USB scanner input through the one Inventory-owned barcode registry. | `inventory.products.scanner_lookup` | Inventory & Stock / Products | Inventory; Sales | Scanner adapter → canonical barcode lookup → product selection. | Future |

### 3. Categories & Units

**Purpose:** Provide reusable product categories and units while keeping unit conversions, hierarchy editing and precision policy distinct from the currently implemented simple code/name editor.

**Displayed items:** Categories list and add/edit buttons; Units list and add/edit buttons; unit precision caption and unsupported-feature explanation.

**Submodule visibility key:** `inventory.categories_units` (proposed; runtime gating Needs Verification). **Current tab ID:** `categories`. **Existing page:** `lib/features/inventory/inventory_categories_units_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Category list | Display active category codes and names from the authorized local product catalog. | `inventory.categories_units.list_categories` | Inventory & Stock / Categories & Units | Inventory; Sales; Reports | InventorySnapshot.categories → category list. | Implemented |
| Create category | Create a category by code and name using existing Administration import permission/limit rules. | `inventory.categories_units.create_category` | Inventory & Stock / Categories & Units | Inventory; Administration | Category editor → InventoryService.saveMaster → shared import. | Implemented |
| Edit category name | Rename an existing category without changing its stable code. | `inventory.categories_units.edit_category` | Inventory & Stock / Categories & Units | Inventory; Sales; Reports | Category edit dialog → authorized local update. | Implemented |
| Unit list | Display active unit code, name and available precision metadata. | `inventory.categories_units.list_units` | Inventory & Stock / Categories & Units | Inventory; Sales; Purchase | InventorySnapshot.units → unit list. | Implemented |
| Create unit | Create a unit by code and name through the existing importer. | `inventory.categories_units.create_unit` | Inventory & Stock / Categories & Units | Inventory; Administration | Unit dialog → shared local import. | Implemented |
| Edit unit name | Edit an existing unit name without changing its stable code. | `inventory.categories_units.edit_unit` | Inventory & Stock / Categories & Units | Inventory; Sales; Purchase | Unit dialog → shared import update. | Implemented |
| Show unit precision | Display current stored precision; do not claim the UI edits precision. | `inventory.categories_units.display_unit_precision` | Inventory & Stock / Categories & Units | Inventory; Sales; Purchase | Unit metadata → descriptive read-only label. | Implemented |
| Active master filter | Present active categories and units in ordinary selection controls. | `inventory.categories_units.active_master_filter` | Inventory & Stock / Categories & Units | Inventory Products | Locally eligible master list → product editor choices. | Implemented |
| Reusable master lookup | Supply canonical category/unit options to Sales, Orders, Purchase and Supplier Catalog. | `inventory.categories_units.master_lookup` | Inventory & Stock / Categories & Units | Sales; Orders; Purchase; Suppliers | Inventory-owned selector contract → consumer form. | Proposed |
| Enforce unit precision | Apply unit-specific quantity precision consistently across product, sale, purchase, return and adjustment operations. | `inventory.categories_units.enforce_unit_precision` | Inventory & Stock / Categories & Units | Inventory; Sales; Purchase; Returns | Approved unit precision policy → shared quantity validator. | Proposed |
| Category hierarchy | Create, move and verify nested categories without cyclic parent relationships. | `inventory.categories_units.category_hierarchy` | Inventory & Stock / Categories & Units | Inventory; Sales; Reports | Future authorized category hierarchy workflow → catalog selection. | Future |
| Unit conversion | Maintain explicit pack-to-base-unit conversions with deterministic rounding and stock integrity. | `inventory.categories_units.unit_conversion` | Inventory & Stock / Categories & Units | Inventory; Suppliers; Purchase; Sales | Approved conversion policy → common quantity conversion. | Future |
| Bulk master import handoff | Open the Administration-owned Excel/CSV master import rather than implement a second Inventory uploader. | `inventory.categories_units.admin_import_handoff` | Inventory & Stock / Categories & Units | Administration; Inventory | Inventory navigation request → Admin Data Management import page. | Proposed |

### 4. Stock Balance

**Purpose:** Read the current branch's on-hand balance from accepted movements and provide fast availability filters without adding an editable independent stock counter.

**Displayed items:** Stock item search, All/In stock/Low/Out chips, recorded quantity, unit, stored branch cost/sell price, minimum level and status.

**Submodule visibility key:** `inventory.stock_balance` (proposed; runtime gating Needs Verification). **Current tab ID:** `balance`. **Existing page:** `lib/features/inventory/inventory_stock_balance_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Stock Balance screen | Show current-branch products configured for stock tracking and pricing. | `inventory.stock_balance.open` | Inventory & Stock / Stock Balance | Inventory; Sales | InventorySnapshot.stocked → Stock Balance page. | Implemented |
| On-hand quantity | Calculate local balance from accepted signed movements, never from another branch's operational activity. | `inventory.stock_balance.on_hand_quantity` | Inventory & Stock / Stock Balance | Inventory; Sales; Purchase; Returns; Reports | Current branch movements → InventorySnapshot balance. | Implemented |
| Stock search | Filter branch products by name, code or barcode. | `inventory.stock_balance.search_stock` | Inventory & Stock / Stock Balance | Inventory; Sales | Search text → loaded local stock. | Implemented |
| In-stock filter | Show products with positive recorded on-hand stock. | `inventory.stock_balance.in_stock_filter` | Inventory & Stock / Stock Balance | Inventory | Positive quantity → In stock chip results. | Implemented |
| Low-stock filter | Show positive-stock products at or below a positive minimum. | `inventory.stock_balance.low_stock_filter` | Inventory & Stock / Stock Balance | Inventory; Purchase | Quantity + saved minimum → Low chip results. | Implemented |
| Out-of-stock filter | Show zero and negative recorded quantities. | `inventory.stock_balance.out_of_stock_filter` | Inventory & Stock / Stock Balance | Inventory; Dashboard | On-hand quantity → Out chip results. | Implemented |
| Price and cost display | Display current-branch selling and cost prices without importing another branch's commercial values. | `inventory.stock_balance.display_prices` | Inventory & Stock / Stock Balance | Inventory; Sales; Purchase | Branch-priced stock snapshot → stock cards. | Implemented |
| Minimum-level display | Display the saved threshold beside each branch-stocked product. | `inventory.stock_balance.display_reorder_level` | Inventory & Stock / Stock Balance | Inventory; Purchase | Branch threshold → stock card. | Implemented |
| Unpriced product distinction | Keep product masters without a current branch price in Products but exclude them from stocked lists and count picker. | `inventory.stock_balance.branch_catalog_eligibility` | Inventory & Stock / Stock Balance | Inventory; Administration | Product master plus current-branch association → eligible items. | Implemented |
| Sale availability policy | Use an approved sellability and stock rule during Sales posting, accounting for stale data and permitted negative stock. | `inventory.stock_balance.sale_availability_check` | Inventory & Stock / Stock Balance | Sales & Billing; Orders | Authorized local balance policy → Sales transaction validation. | Proposed |
| Negative-stock attention | Flag unexpected negative balances and open an authorized investigation instead of quietly correcting them. | `inventory.stock_balance.negative_balance_attention` | Inventory & Stock / Stock Balance | Inventory; Reports | Negative balance detection → actionable review. | Proposed |
| Available-to-transfer validation | Check the authorized source branch's available units for a Branches Stock Transfer request only. | `inventory.stock_balance.available_to_transfer` | Inventory & Stock / Stock Balance | Branches / Stock Transfer | Current branch availability → guarded transfer draft validation. | Future |
| Reserved versus sellable | Distinguish on hand, order-reserved, committed and available-to-sell after a reservation policy is approved. | `inventory.stock_balance.reserved_available_quantity` | Inventory & Stock / Stock Balance | Orders; Sales; Branches | Local order commitments + inventory movements → availability. | Future |

### 5. Stock Count & Adjustment

**Purpose:** Allow a permitted actor to reconcile a physical count with recorded quantity by posting only an explained signed difference and retaining earlier ledger history.

**Displayed items:** Product dropdown, current recorded balance, counted quantity, reason input, Confirm count & adjust action and local success/error feedback.

**Submodule visibility key:** `inventory.count_adjust` (proposed; runtime gating Needs Verification). **Current tab ID:** `count`. **Existing page:** `lib/features/inventory/inventory_count_adjustment_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Count screen | Show the physical-count form for products with configured branch prices. | `inventory.count_adjust.open` | Inventory & Stock / Stock Count & Adjustment | Inventory | InventorySnapshot.stocked → count form. | Implemented |
| Select product | Choose only eligible items from the activated branch stock list. | `inventory.count_adjust.select_product` | Inventory & Stock / Stock Count & Adjustment | Inventory | Current branch product picker → selected local item. | Implemented |
| Current recorded balance | Display the ledger-derived quantity before a physical recount. | `inventory.count_adjust.show_recorded_balance` | Inventory & Stock / Stock Count & Adjustment | Inventory | InventorySnapshot current balance → read-only count context. | Implemented |
| Physical count input | Enter a nonnegative quantity as the physical total, not a direct ledger overwrite. | `inventory.count_adjust.enter_physical_quantity` | Inventory & Stock / Stock Count & Adjustment | Inventory | Form input → InventoryService.parseMilli. | Implemented |
| Fixed-point input validation | Reject malformed, negative or more-than-three-decimal current count inputs. | `inventory.count_adjust.validate_count_quantity` | Inventory & Stock / Stock Count & Adjustment | Inventory; Administration | Local fixed-point parsing and validation → accepted count. | Implemented |
| Mandatory reason | Require explanatory reason text before creating an adjustment event. | `inventory.count_adjust.require_reason` | Inventory & Stock / Stock Count & Adjustment | Inventory; Reports | Count reason → InventoryService.countAndAdjust validation. | Implemented |
| Linked Owner/Manager check | Use the existing locally cached Owner/Manager device permission checker; this is not complete canonical feature gating. | `inventory.count_adjust.verify_adjustment_access` | Inventory & Stock / Stock Count & Adjustment | Inventory; Administration | DataImportService.accessError → local allow/deny. | Implemented |
| Difference calculation | Derive counted total minus recorded balance inside the local operation. | `inventory.count_adjust.calculate_count_delta` | Inventory & Stock / Stock Count & Adjustment | Inventory; Reports | Count value + current branch ledger balance → signed delta. | Implemented |
| Post adjustment | Append only the difference as a stock adjustment and reload branch summary screens. | `inventory.count_adjust.post_adjustment` | Inventory & Stock / Stock Count & Adjustment | Inventory; Dashboard; Reports | Authorized service call → local atomic movement → snapshot refresh. | Implemented |
| Zero difference handling | Do not append a stock movement when physical and recorded quantities match. | `inventory.count_adjust.no_change_no_post` | Inventory & Stock / Stock Count & Adjustment | Inventory | Zero delta → no write and explanatory confirmation. | Implemented |
| Confirmation and errors | Report adjustment result, no-change confirmation or validation/access error. | `inventory.count_adjust.show_result` | Inventory & Stock / Stock Count & Adjustment | Inventory | Local service result → snackbar/form feedback. | Implemented |
| Concurrent count protection | Revalidate authorization and latest balance together at final commit to avoid stale counts or revoked roles. | `inventory.count_adjust.concurrency_and_permission_review` | Inventory & Stock / Stock Count & Adjustment | Inventory; Administration; Sync | One guarded local operation → recheck policy and balance → commit or request recount. | Proposed |
| Full cycle-count approval | Support scheduled counts, reviewed discrepancies, damaged/wasted categories and multi-person approvals. | `inventory.count_adjust.cycle_count_approval` | Inventory & Stock / Stock Count & Adjustment | Inventory; Employees; Reports | Count assignment → approval → audited delta posting. | Future |

### 6. Stock Ledger

**Purpose:** Own the stock movement history contract and expose traceability, with other modules remaining owners of their business documents.

**Displayed items:** Last 200 branch movements, reason filter, item identity, timestamp, optional notes, signed quantity and unit.

**Submodule visibility key:** `inventory.stock_ledger` (proposed; runtime gating Needs Verification). **Current tab ID:** `ledger`. **Existing page:** `lib/features/inventory/inventory_stock_ledger_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Recent movement list | Show the current branch's latest 200 movement records without presenting that as complete history. | `inventory.stock_ledger.recent_movements` | Inventory & Stock / Stock Ledger | Inventory; Dashboard; Reports | InventorySnapshot.movements → ledger list. | Implemented |
| Reason filter | Filter the loaded movement records by opening, purchase, sale, adjustment and return reasons. | `inventory.stock_ledger.filter_reason` | Inventory & Stock / Stock Ledger | Inventory; Reports | Reason dropdown → local list filter. | Implemented |
| Newest-first ordering | Order the recent movement preview by recorded event time and stable tie-break. | `inventory.stock_ledger.chronological_history` | Inventory & Stock / Stock Ledger | Inventory; Reports | Local branch movement history → recent-first list. | Implemented |
| Signed quantity | Display positive and negative unit quantities with correct fractional sign. | `inventory.stock_ledger.signed_quantity_display` | Inventory & Stock / Stock Ledger | Inventory; Sales; Purchase; Returns | Movement delta → InventoryService.quantity → text. | Implemented |
| Movement notes | Show an optional reason/explanation beside product and event type. | `inventory.stock_ledger.movement_notes` | Inventory & Stock / Stock Ledger | Inventory; Reports | Local recorded notes → ledger subtitle. | Implemented |
| Opening stock audit | Display opening stock events created through the existing approved Administration import path. | `inventory.stock_ledger.opening_stock_trace` | Inventory & Stock / Stock Ledger | Inventory; Administration | Admin Stock & Prices import → Inventory movement history. | Implemented |
| Canonical sale stock posting | Provide a unified once-only Inventory movement contract consumed by Sales posting; do not duplicate invoice posting. | `inventory.stock_ledger.record_sale_post` | Inventory & Stock / Stock Ledger | Sales & Billing | Sales-approved posted bill → Inventory movement; current Sales service writes events directly. | Proposed |
| Accepted goods receipt | Increase stock only after Purchase-owned goods receipt approval, not on a supplier dispatch claim. | `inventory.stock_ledger.record_purchase_receipt` | Inventory & Stock / Stock Ledger | Purchase; Suppliers | Accepted Purchase receiving → Inventory inward event. | Future |
| Sale return acceptance | Restock only when Returns approves a sellable physical return; damaged items need a separate approved treatment. | `inventory.stock_ledger.record_sale_return` | Inventory & Stock / Stock Ledger | Returns & Refunds; Sales | Approved sale return → Inventory inward event. | Future |
| Purchase return dispatch | Decrease stock only after a supplier-return dispatch is authorized and physically completed. | `inventory.stock_ledger.record_purchase_return` | Inventory & Stock / Stock Ledger | Returns & Refunds; Purchase | Approved purchase return → Inventory outward event. | Future |
| Transfer dispatch movement | Decrease stock only for a Branches-approved transfer outbound from this active branch. | `inventory.stock_ledger.record_transfer_out` | Inventory & Stock / Stock Ledger | Branches / Stock Transfer | Approved local source dispatch → Inventory outward event. | Future |
| Transfer receipt movement | Increase only the receiving active branch's stock on authorized addressed receipt. | `inventory.stock_ledger.record_transfer_in` | Inventory & Stock / Stock Ledger | Branches / Stock Transfer | Approved addressed receiving acknowledgement → Inventory inward event. | Future |
| Source-document drill-down | Open the owning Sale, Purchase, Return or Transfer with separate function and branch permission checks. | `inventory.stock_ledger.open_source_document` | Inventory & Stock / Stock Ledger | Sales; Purchase; Returns; Branches | Ledger event → owning document view. | Future |
| Full history paging | Read beyond 200 events and reuse Reports' export capability without a second report engine. | `inventory.stock_ledger.full_history_and_export` | Inventory & Stock / Stock Ledger | Reports & Analytics | Paginated current-branch ledger → Reports-owned export. | Future |
| Idempotent posting | Prevent replay of the same movement source or retry, and use explicit compensation for later reversals. | `inventory.stock_ledger.idempotent_posting` | Inventory & Stock / Stock Ledger | Sales; Purchase; Returns; Branches; Sync | Stable event identity + local atomic posting → once-only balance effect. | Future |

### 7. Reorder & Alerts

**Purpose:** Present simple current-branch low/out-stock alerts and suggestions while Purchase owns purchase planning/orders and Suppliers owns quoted supplier offers.

**Displayed items:** Alert cards sorted by current quantity, min/current levels, suggested top-up, no-alert empty card and guidance to adjust product thresholds.

**Submodule visibility key:** `inventory.reorder_alerts` (proposed; runtime gating Needs Verification). **Current tab ID:** `alerts`. **Existing page:** `lib/features/inventory/inventory_reorder_alerts_page.dart`.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Alert screen | Display the current branch's low/out stock products without creating purchasing documents. | `inventory.reorder_alerts.open` | Inventory & Stock / Reorder & Alerts | Inventory; Dashboard | InventorySnapshot.lowStock → alert list. | Implemented |
| Low-stock summary | Provide a single reusable current-branch alert count/state to Dashboard and Branches. | `inventory.reorder_alerts.low_stock_summary` | Inventory & Stock / Reorder & Alerts | Dashboard; Branches; Purchase | Stock balance and positive minimum → local low-stock state; consumer links not yet verified. | Implemented |
| Out-of-stock alert | Flag stock at zero or below, even when the minimum is not positive. | `inventory.reorder_alerts.out_of_stock_alert` | Inventory & Stock / Reorder & Alerts | Inventory; Purchase | Quantity-on-hand check → stockout alert. | Implemented |
| Threshold breach | Flag positive stock no higher than the saved positive reorder threshold. | `inventory.reorder_alerts.threshold_alert` | Inventory & Stock / Reorder & Alerts | Inventory; Purchase | Local minimum + quantity → low-stock item. | Implemented |
| Suggested add quantity | Show the nonnegative gap to the configured minimum as a suggestion, not an approved PO quantity. | `inventory.reorder_alerts.suggested_top_up` | Inventory & Stock / Reorder & Alerts | Inventory; Purchase Planning | Minimum minus current quantity → read-only suggestion. | Implemented |
| Sort alert urgency | Place lowest-current-balance alerts first. | `inventory.reorder_alerts.urgency_sort` | Inventory & Stock / Reorder & Alerts | Inventory | Alert collection → ascending quantity sort. | Implemented |
| No-alert empty state | Display an informative message when no current branch alert is triggered. | `inventory.reorder_alerts.empty_state` | Inventory & Stock / Reorder & Alerts | Inventory | Empty alert list → no-alert card. | Implemented |
| Threshold editor handoff | Link an alert to the existing Inventory product reorder editor with the same function permission. | `inventory.reorder_alerts.edit_threshold_handoff` | Inventory & Stock / Reorder & Alerts | Inventory / Products | Selected alert → authorized Products price/minimum editor. | Proposed |
| Dashboard handoff | Allow a permission-aware Dashboard card to use Inventory's summary and open Inventory alerts. | `inventory.reorder_alerts.dashboard_alert_handoff` | Inventory & Stock / Reorder & Alerts | Dashboard | Inventory low-stock summary → Dashboard card → gated navigation. | Proposed |
| Purchase planning handoff | Pass suggested item quantities to Purchase Planning; Inventory must not create purchase orders. | `inventory.reorder_alerts.purchase_replenishment_handoff` | Inventory & Stock / Reorder & Alerts | Purchase; Suppliers | Inventory suggestion → Purchase-owned draft flow. | Future |
| Supplier offer preview | Display Supplier-owned quote/lead-time or pack data as information, never an automatic price change. | `inventory.reorder_alerts.supplier_offer_context` | Inventory & Stock / Reorder & Alerts | Suppliers; Purchase | Supplier Catalog offer → read-only replenishment context. | Future |
| Notification rules | Define local alert severity, acknowledgement, reminders and actor-visibility preferences. | `inventory.reorder_alerts.notification_policy` | Inventory & Stock / Reorder & Alerts | Administration; Dashboard | Approved branch notification policy + alert state → notification. | Future |
| Threshold and negative-balance policy | Set explicit rules for zero minimums, unpriced products, negative balances and seasonal threshold changes. | `inventory.reorder_alerts.minimum_policy` | Inventory & Stock / Reorder & Alerts | Inventory; Purchase; Reports | Approved stock alert policy → consistent local evaluations. | Proposed |

## C. Cross-Module Dependency Matrix

Inventory-owned functions use the same canonical key in every consumer. External functions keep their owner namespace; referenced external keys that have not been verified against the hosted catalog are provisional. **Future Integration** means the owner-to-consumer link is not claimed as active.

| Function Key | Owner | Consumers | Expected interaction |
| --- | --- | --- | --- |
| `inventory.overview.stock_valuation` | Inventory / Overview | Dashboard; Reports & Analytics | Show current-branch estimated cost value; Reports owns advanced valuation analysis. |
| `inventory.overview.low_stock_count` | Inventory / Overview | Dashboard; Branches | Display only authorized current-branch low-stock counts. |
| `inventory.overview.out_of_stock_count` | Inventory / Overview | Dashboard; Purchase | Provide stockout summary; Purchase decides sourcing actions. |
| `inventory.products.product_lookup` | Inventory / Products | Sales; Orders; Purchase; Suppliers | Use one product identity and unit lookup, never duplicate product masters. |
| `inventory.products.barcode_uniqueness` | Inventory / Products | Administration; Sales | Use the same barcode validation for import and product forms. |
| `inventory.products.selling_price` | Inventory / Products | Sales & Billing | Read the current-branch selling price; Sales owns posted invoice snapshots. |
| `inventory.products.cost_price` | Inventory / Products | Purchase; Reports & Analytics | Use saved cost for Inventory estimates, distinct from supplier offers and accounting policies. |
| `inventory.products.opening_stock` | Inventory / Products | Administration / Data Management | Admin-owned importer writes initial inventory event through the validated existing pathway. |
| `inventory.categories_units.master_lookup` | Inventory / Categories & Units | Sales; Orders; Purchase; Suppliers | Provide shared categories/units for item selection. |
| `inventory.categories_units.enforce_unit_precision` | Inventory / Categories & Units | Sales; Purchase; Returns | Apply one approved quantity precision policy across posting flows. |
| `inventory.stock_balance.on_hand_quantity` | Inventory / Stock Balance | Sales; Orders; Purchase; Returns; Dashboard; Reports | Share only active-branch balance; do not read other branches. |
| `inventory.stock_balance.sale_availability_check` | Inventory / Stock Balance | Sales & Billing; Orders & Tables | Validate sellability inside an authorized local Sales posting transaction. |
| `inventory.stock_balance.available_to_transfer` | Inventory / Stock Balance | Branches / Stock Transfer | Check source-branch available quantity without destination stock access. |
| `inventory.count_adjust.post_adjustment` | Inventory / Stock Count & Adjustment | Dashboard; Reports; Administration | Consume posted adjustment history, not a duplicate adjustment writer. |
| `inventory.stock_ledger.recent_movements` | Inventory / Stock Ledger | Dashboard; Reports | Reuse branch movements for read-only summaries/drill-down. |
| `inventory.stock_ledger.record_sale_post` | Inventory / Stock Ledger | Sales & Billing | Future central movement contract for Sales posted bills; currently Sales writes its own events. |
| `inventory.stock_ledger.record_purchase_receipt` | Inventory / Stock Ledger | Purchase Goods Receiving; Suppliers | Post inward only from accepted Purchase receipt, not Supplier dispatch. |
| `inventory.stock_ledger.record_sale_return` | Inventory / Stock Ledger | Returns & Refunds; Sales | Restock only after an authorized physical sale return. |
| `inventory.stock_ledger.record_purchase_return` | Inventory / Stock Ledger | Returns & Refunds; Purchase; Suppliers | Decrease stock after an approved supplier return dispatch. |
| `inventory.stock_ledger.record_transfer_out` | Inventory / Stock Ledger | Branches / Stock Transfer | Post this source branch's authorized outbound movement. |
| `inventory.stock_ledger.record_transfer_in` | Inventory / Stock Ledger | Branches / Stock Transfer | Post only this receiving branch's accepted addressed transfer. |
| `inventory.reorder_alerts.low_stock_summary` | Inventory / Reorder & Alerts | Dashboard; Branches; Purchase | Consume one local low-stock alert definition. |
| `inventory.reorder_alerts.purchase_replenishment_handoff` | Inventory / Reorder & Alerts | Purchase Planning | Offer suggestions; Purchase exclusively owns PO creation. |
| `admin.data_management.verify_import_access` | Administration / Data Management | Inventory Products; Categories & Units; Count & Adjust | Reuse existing device-linked role checks; final function gate must also be enforced. |
| `admin.data_management.select_csv_dataset` | Administration / Data Management | Inventory; Customers; Suppliers; Employees | Reuse generic CSV/XLSX onboarding rather than add another Inventory uploader. |
| `admin.business_settings.barcode_printer_setup` | Administration / Business Settings | Inventory Products | Use centrally configured barcode printer; product identity stays Inventory-owned. |
| `suppliers.supplier_catalog.supplier_price` | Suppliers / Supplier Catalog | Purchase; Inventory Reorder & Alerts | Supplier cost offers are references; do not overwrite branch price automatically. |
| `branches.stock_transfer.confirm_dispatch` | Branches / Stock Transfer | Inventory Stock Ledger | Branches approves handoff; Inventory owns the local stock effect. |
| `branches.stock_transfer.confirm_receipt` | Branches / Stock Transfer | Inventory Stock Ledger | Branches accepts addressed goods; Inventory posts this branch's receipt. |
| `credit.accounts.supplier_outstanding` | Credit & Dues / Accounts (provisional) | Suppliers; Purchase; Inventory planning (future) | Supplier payable information remains Credit-owned and is not an Inventory balance. |

### Cross-module workflow boundaries

- **Sales & Billing:** Sales owns bills, invoices, holds and payments. Current Sales posting deducts product stock locally, but the unified Inventory-owned posting service is still Proposed. Historical sales import must not deduct stock twice; service-only lines must not reduce stock.
- **Purchase:** Purchase owns planning, orders, receiving approval and invoices. Drafts, supplier dispatch notifications and unaccepted receipts must not increase Inventory stock.
- **Suppliers:** Suppliers owns partner identity, catalog offers, quotations, delivery coordination and performance. Supplier-originated auto-inward is Future and must require authenticated, branch-addressed, matched, idempotent local acceptance before any stock increase.
- **Returns & Refunds:** Returns owns return authorization, goods condition, refund/credit decisions; Inventory posts a stock movement only for physically authorized eligible stock.
- **Branches:** Branches owns source/destination transfer request lifecycle, approvals and discrepancies. Inventory reads only the local authorized branch; no live operational access to a different branch.
- **Credit & Dues:** Credit owns customer/supplier outstanding, ageing, collection and settlement confirmation. Inventory can consume a permitted procurement warning but must never modify credit balances.
- **Dashboard and Reports & Analytics:** Dashboard owns short branch KPI/alert presentation; Reports owns detailed analytics, variance, movement history and exports. They consume Inventory results, not duplicate Inventory business logic.
- **Administration and Employees:** Administration owns generic import, policy, devices and licensing; Employees owns staff/attendance/payroll. Adjustment actor attribution may refer to staff but remains Inventory's own stock action.
- **Orders, Cash Handling, Expenses and Assets & Maintenance:** Their business transactions and equipment lifecycle remain owned by those modules. Inventory data may be consumed only through approved current-branch read/stock contracts.

## D. Acceptance Criteria

1. The effective local `inventory` module status and actor/plan access determine visibility and direct-call authorization.
2. Every submodule/function key at `0` removes all its UI and consumer entry points and denies alternate/deep-link invocation before a business write.
3. All seven tabs keep stable identities, common UI Kit behavior, device-local long-press order persistence and no duplicate folder hierarchy.
4. Every stock/product operation respects the activated authorized current `branch_id`; other branches' operational data is never visible or writable.
5. Product, unit/category and branch-price edits reuse the existing Administration import validation, branch safety, access and plan limits.
6. Duplicate barcode conflicts and invalid/inactive master references are rejected with actionable feedback.
7. Stock balances derive only from accepted signed local movements; unpriced products are distinguished from locally stocked products.
8. Physical count validates nonnegative quantity and reason, posts only a signed difference and preserves all earlier stock history; zero difference produces no movement.
9. Before production approval of count/adjust, final policy and stale/concurrent count safety must be checked within the protected operation.
10. Overview KPIs are visibly current-branch summaries and current stock value is explicitly an estimate rather than profit or full accounting valuation.
11. Low/out alerts and top-up suggestions do not create POs or supplier payments; Purchase remains the owner of procurement documents.
12. Sales, Purchase, Returns and Branches cause stock movements only on their valid posted/approved physical event, at most once per approved source event.
13. Canonical product lookup, barcode validation, stock/alert functions are reused across consumers with one feature key and no duplicated business ownership.
14. Routine business reads/writes operate offline on encrypted local SQLite; hosting is restricted to backup, sync and policy distribution.
15. Test evidence distinguishes source inspection from Flutter analyzer/tests, Android/Windows device checks, effective feature-toggle checks and live integration acceptance.

## E. Open Decisions / Conflicts

| ID | Topic | Required verification or resolution |
| --- | --- | --- |
| NV-01 | Canonical deployed keys | Verify actual hosted feature codes and effective local submodule/function mappings; the inventory dot-separated keys are proposed contracts. |
| NV-02 | Runtime function visibility | Current Inventory pages do not enforce per-tab/per-function local visibility across every button, card, consumer entry and direct call. |
| NV-03 | Adjustment permission race | Existing count operation performs Administrator permission checking separately; confirm unified final transaction permission and stale-count rules. |
| NV-04 | Sales ledger ownership | Sales currently writes stock deductions inside its own transaction; central Inventory-owned once-only posting contract is not yet integrated. |
| NV-05 | Purchase receipts | Purchase Goods Receiving, partial receipt, mismatch handling and once-only Inventory stock-in integration need approval and verification. |
| NV-06 | Returns integration | Returns-owned approval, restock condition and supplier return outward movement contracts are unverified. |
| NV-07 | Credit module namespace | Credit feature group exists conceptually and locally as a module registry entry, but a dedicated feature folder and final credit function namespace are not verified. |
| NV-08 | Inter-branch transfer exception | The separately owned transfer envelope, authorization, idempotency and local handoff to Inventory are not finalized. |
| NV-09 | Unit/conversion policies | Unit-specific precision enforcement, pack conversion and category hierarchy modification are not delivered by the current simple editor. |
| NV-10 | Inventory alerts and valuation policy | Decide negative stock/valuation, zero thresholds, effective availability flags, costs, notification frequency and replenishment quantity policy. |
| NV-11 | Related documentation gaps | At review time, expected Functional Expectation documents for Assets, Cash, Dashboard, Expenses, Orders, Purchase, Reports, Returns and Sales were unavailable on the checked branch. |
| NV-12 | Runtime and business-sync testing | Flutter analyzer/test runs, device acceptance, effective feature-toggle behavior and live business synchronization were not performed in this documentation-only task. |
| NV-13 | Administration key namespace conflict | Administration document proposes admin.*, whereas related Branches text contains administration.*; final deployed canonical prefix requires verification. |
| NV-14 | Other conversation URLs | Complete transcripts and verified direct links for all referenced module conversations were not available; missing links must not be invented. |

**Conflict rule:** Preserve current approved behavior when owner documents or deployed feature namespaces differ. Resolve the source-of-truth owner and external key mapping explicitly; do not create duplicate visibility aliases or modify code based solely on this document.

## F. Source References

### Verified source and shared utilities

- [InventoryPage](./inventory_page.dart) and [InventoryService](./inventory_service.dart): seven approved tabs, active-branch snapshot and local adjustment behavior.
- [Overview](./inventory_overview_page.dart), [Products](./inventory_products_page.dart), [Categories and Units](./inventory_categories_units_page.dart), [Stock Balance](./inventory_stock_balance_page.dart), [Count and Adjustment](./inventory_count_adjustment_page.dart), [Stock Ledger](./inventory_stock_ledger_page.dart), [Reorder and Alerts](./inventory_reorder_alerts_page.dart): per-tab Dart implementation.
- [Inventory test source](../../../test/inventory_module_test.dart): authored tests; not evidence of executed runtime verification.
- [App routing](../../app.dart), [Shared UI Kit](../../ui_kit/sub_module_navigation.dart), [AppDataProvider](../../core/common/app_data_provider.dart), [Administration importer](../administration/data_import_service.dart), [SystemSync](../../core/system_sync/system_sync.dart): verified shared dependencies.
- [Inventory module metadata](../../core/database/Data%20Inject/Modules/Inventory%20%26%20Stock.json): stable initial module ID.
- [Agent rules](../../../.ai/AGENT_RULES.md), [Project context](../../../.ai/PROJECT_CONTEXT.md), [Folder structure guide](../../../docs/FOLDER_STRUCTURE_TAMIL.md): approval restrictions, module structure, and implementation history.

### Related Functional Expectation documents inspected

- [Administration](../administration/Functional%20Expectation.md), [Branches](../branches/Functional%20Expectation.md), [Suppliers](../suppliers/Functional%20Expectation.md), [Customers](../customers/Functional%20Expectation.md), [Employees](../employees/Functional%20Expectation.md). Their keys are cross-reference proposals, not proof of final hosted feature codes.

### Relevant project conversation topics

- Inventory & Stock Module Development: approved seven submodules, Template 03, implemented workflow and GitHub delivery in the current conversation.
- Administration, System Sync, Dashboard, Branches, Suppliers, Customers, Employees, Sales & Billing, Orders & Tables, Purchase, Reports & Analytics, Returns & Refunds, Cash Handling, Expenses, Assets & Maintenance, and Credit & Dues: related boundaries and planned integrations from available project context.
- Complete independent transcripts and verified direct URLs for every other module conversation were not available. Missing conversation links are marked Needs Verification, never invented.

## G. Coverage Summary

- **Submodules:** 7
- **Functional table entries:** 97
- **Cross-module dependency entries:** 30
- **Unresolved references / decisions:** 14
- **Delivery scope:** This Markdown file only. No implementation, feature configuration, schema, API or other repository file is changed by this documentation task.
