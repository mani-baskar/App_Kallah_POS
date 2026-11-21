# KALLAH POS — Orders & Tables Module Functional Expectation

> Repository: `mani-baskar/App_Kallah_POS` · Branch: `v1.0.1` · Module folder: `lib/features/orders/`
>
> Document purpose: Define the functional expectations, current implementation boundary, ownership and shared dependencies of Orders & Tables. Statuses are grounded in inspected code and accessible project discussions; they do not certify runtime, permission or multi-device acceptance.

## A. Module Overview

**Module name:** Orders & Tables. **Canonical module ID:** `orders`. **Purpose:** Manage the life of a branch-local restaurant or takeaway order from intake and table assignment through kitchen visibility, service amendments and handoff into Sales & Billing. Orders must never independently finalize a tax invoice, receive payment, post cash, deduct stock, create a supplier purchase, manage staff payroll, settle credit or post a refund.

**Total existing submodules: 7.** The entry point is `OrdersPage` in `orders_page.dart`, wired into the existing app shell in `lib/app.dart`. The file names and UI tab IDs are verified; the dot-separated feature namespaces below are the required target convention, not proof that Orders currently enforces local feature flags.

| # | Existing submodule | Current UI tab ID | Intended submodule visibility key | Current implementation |
|---|---|---|---|---|
| 1 | Overview | `overview` | `orders.overview` | `orders_overview_page.dart` exists |
| 2 | New Order | `new` | `orders.new_order` | `orders_new_order_page.dart` exists |
| 3 | Live Orders | `live` | `orders.live_orders` | `orders_live_orders_page.dart` exists |
| 4 | Tables & Seating | `tables` | `orders.tables` | `orders_tables_page.dart` exists |
| 5 | Kitchen / KOT | `kitchen` | `orders.kitchen` | `orders_kitchen_page.dart` exists |
| 6 | Order Management | `management` | `orders.management` | `orders_management_page.dart` exists |
| 7 | Order History | `history` | `orders.history` | `orders_history_page.dart` exists |

### Scope, statuses and ownership rules

- **Implemented:** The cited Dart UI/service behavior exists on the inspected branch. This means source-code presence, not verified device execution, end-to-end sync, feature-level access control or deployment.
- **Proposed:** An agreed or necessary functional design expectation whose full UI, authorization, persistence or integration is not yet present.
- **Future:** A later-phase feature or integration needing new accepted business lifecycle, independent service contract or approval.
- **Needs Verification:** A key, owner boundary, historical claim, runtime behavior or reference that was not authoritatively confirmed from the available source. It is **not** an additional implementation status.
- **Branch rule:** Each Orders operational read, action, table assignment, kitchen view and history result is limited to the device's single authorized active branch. No all-branch switcher, comparison, other-branch imports, figures, staff, customers, sales, cash or operational details are allowed. Inter-branch stock transfers remain an exceptional separate Branches/Inventory workflow and may expose only permitted transfer details.
- **Offline-first rule:** Business operations use local encrypted SQLite immediately. Existing `AppDatabase`, `AppDataProvider`, business sync and system configuration sync are reused according to their existing boundaries. Hosting supports backup, synchronization and centrally managed configuration distribution only; it must not become the runtime processor for an order.
- **Single-owner rule:** A function may appear in multiple views, but its canonical key and business implementation belong to exactly one owner module/submodule. For example, `orders.live_orders.send_to_billing` is invoked from both Live Orders and Kitchen, while the actual invoice posting is Sales-owned. No consumer-specific alias function keys are allowed.
- **Visibility rule:** The activated local SQLite module registry determines module visibility: `0 = Hide`, `1 = Show`. Target submodule visibility comes from the local SQLite feature registry, e.g. `orders.new_order`; function visibility comes from the same feature registry, e.g. `orders.new_order.save_open_order`. A value of 0 hides or disables **all** buttons, cards, menus, options, charts, actions, shortcuts, deep links and other entry points for that function. Direct service or deep-link invocation must independently validate device, active branch, role, module, feature and subscription policy; when disallowed, show a suitable access-denied or plan-upgrade explanation, never silently execute. A display flag is not itself a permission.
- **Current visibility gap:** The module-level enabled/device checks exist in `OrdersService`, but per-submodule and per-function feature visibility and authorization are **not** enforced by the seven-tab `OrdersPage`. The bundled module JSON identifies module `orders` but is not the activated source of truth. Feature key publication/activation is a **Proposed** shared integration.
- **UI kit reuse:** The module uses existing `UiSubModuleNavigation` / `UiSubModuleStyle.iconLabelTabs` (Template 03) rather than introducing a new navigation framework. Overview is intended to remain first. Tab reorder UI is present; saving `ui.orders.tabs` through `AppDataProvider` is currently unsupported, so persisted reorder is **Proposed**.
- **Data integrity rule:** A locally OPEN order is not collected revenue, a kitchen-completed job or a stock deduction. Sales alone posts invoice/payment/stock effects. Local row-version checks currently reject known stale edits; strong disconnected-device concurrency, conflict recovery and idempotency require verification.

## B. Submodule Functional Tables

Each table records the canonical key of the business function, including external owners where the Orders UI is only a consumer. An owner/consumer row does not imply the integration is implemented.

### 1. Overview

**Purpose:** Provide a quick operational snapshot of the authorized branch's current orders and seating without reproducing Dashboard analytics.

**Existing UI tab ID:** `overview`. **Submodule visibility key:** `orders.overview` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_overview_page.dart`.

**Display items:** Running-order count; occupied and free table counts; open-order estimated value; recent running-order cards; navigation to Live Orders or Tables.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Running orders count | Show the number of persisted OPEN orders for the active branch; do not count historical sales or purchase orders. | `orders.overview.active_orders_count` | Orders & Tables / Overview | Orders Overview; Branches / Branch Performance; Dashboard | OrdersService.load local order snapshot -> open count -> read-only tiles. | Implemented |
| Occupied tables count | Show how many active table resources are linked to a currently OPEN order. | `orders.overview.occupied_tables_count` | Orders & Tables / Overview | Orders Overview; Tables & Seating; Dashboard | OrdersService.load table occupancy -> count; no independent occupancy ledger. | Implemented |
| Free tables count | Show active tables without an OPEN order; inactive tables are excluded from available count. | `orders.overview.free_tables_count` | Orders & Tables / Overview | Orders Overview; Tables & Seating | Current-branch active table snapshot minus occupied count -> read-only tile. | Implemented |
| Open order estimated value | Display provisional open-order totals, explicitly not recognized revenue or collected payments. | `orders.overview.open_order_value` | Orders & Tables / Overview | Orders Overview; Dashboard | Local open-order prices and quantities -> provisional total; Sales owns posted revenue. | Implemented |
| Recent running orders | Show limited recent OPEN orders with order reference and assigned table or takeaway context. | `orders.overview.recent_running_orders` | Orders & Tables / Overview | Orders Overview; Live Orders | Local open-order snapshot -> recent cards; detail opens the Orders-owned list. | Implemented |
| Overview navigation | Open the appropriate Orders-owned tab from overview summary cards; do not create duplicate workflows. | `orders.overview.quick_navigation` | Orders & Tables / Overview | Live Orders; Tables & Seating | Overview selection -> OrdersPage tab navigation. | Implemented |
| Pending order breakdown | Separate new, acknowledged, preparation and ready counts only when genuine persisted states exist. | `orders.overview.pending_order_breakdown` | Orders & Tables / Overview | Kitchen / KOT; Dashboard | Kitchen lifecycle source -> distinct status counts; no fabricated state. | Future |
| Delayed order alert | Flag orders exceeding configurable preparation/service thresholds; do not infer late status solely from list order. | `orders.overview.delayed_order_alert` | Orders & Tables / Overview | Kitchen / KOT; Live Orders; Dashboard | Approved service targets + local order timestamps -> delayed state -> alert. | Proposed |
| Order mode mix | Show dine-in, parcel, takeaway, token and delivery counts once those modes are stored distinctly. | `orders.overview.order_mode_mix` | Orders & Tables / Overview | New Order; Reports & Analytics | Canonical saved order mode -> per-mode operational counts; detailed trends remain Reports-owned. | Proposed |
| Kitchen readiness summary | Present accepted/preparing/ready backlog without owning preparation-state mutations. | `orders.kitchen.preparation_status` | Orders & Tables / Kitchen / KOT | Orders Overview; Dashboard | Kitchen-owned verified status -> summary consumers; shared owner key reused. | Future |

### 2. New Order

**Purpose:** Capture and revise an unbilled order locally, including its items, quantities and optional table, without posting payment or consuming stock.

**Existing UI tab ID:** `new`. **Submodule visibility key:** `orders.new_order` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_new_order_page.dart`.

**Display items:** Create/edit heading; table or no-table selector; item search; product unit/price; increment/decrement controls; estimated amount; save and cancel-edit actions.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Open order form | Show a branch-local order entry surface in new or edit mode. | `orders.new_order.open_form` | Orders & Tables / New Order | New Order; Live Orders | OrdersPage selection -> current snapshot -> OrdersNewOrderPage. | Implemented |
| Select available table | Assign only an active table without a conflicting local OPEN order; allow the current order's existing table during editing. | `orders.new_order.select_table` | Orders & Tables / New Order | New Order; Tables & Seating | Current-branch table snapshot -> guarded table selection -> local save. | Implemented |
| No-table takeaway entry | Permit a running order without a table assignment, currently displayed as parcel/takeaway together. | `orders.new_order.no_table_order` | Orders & Tables / New Order | New Order; Live Orders; Kitchen / KOT | Optional table selection -> OPEN order; detailed mode distinctions are not yet stored. | Implemented |
| Menu item search | Filter the already loaded available items by name or code; do not create a second product catalog. | `orders.new_order.search_menu` | Orders & Tables / New Order | Inventory / Products; New Order | Inventory-owned local product references -> local UI text filter -> selection. | Implemented |
| Product selection and unit display | Show current-branch sellable items with price and unit for selection; share Inventory's product master rather than editing it. | `orders.new_order.select_product` | Orders & Tables / New Order | Inventory / Products; New Order; Live Orders | Local Inventory/branch item data -> Orders selection; shared lookup service consolidation is pending. | Implemented |
| Increase or decrease item quantity | Change the selected item in whole-unit steps and remove it when quantity reaches zero. | `orders.new_order.adjust_quantity` | Orders & Tables / New Order | New Order; Live Orders | Increment/decrement buttons -> in-memory form lines -> validated local order save. | Implemented |
| Order estimated total | Recalculate provisional line totals from selected quantity and existing price; taxes/discounts remain Sales-owned. | `orders.new_order.preview_total` | Orders & Tables / New Order | New Order; Sales & Billing | In-memory selected quantities and current prices -> estimated total preview. | Implemented |
| Save running order | Validate at least one selected item and persist an OPEN order atomically for the current active branch. | `orders.new_order.save_open_order` | Orders & Tables / New Order | Live Orders; Kitchen / KOT; Overview; Sales & Billing | OrdersService.saveOrder -> local durable order and lines -> existing change capture. | Implemented |
| Load existing order for editing | Rehydrate an OPEN order into the editor; reject a stale local version rather than silently overwriting it. | `orders.new_order.edit_open_order` | Orders & Tables / New Order | Live Orders; Order Management | Existing order selected in Live Orders -> order lines -> editor -> save with version check. | Implemented |
| Cancel edit without posting | Exit editing and return to running orders without writing the in-progress form. | `orders.new_order.cancel_edit` | Orders & Tables / New Order | New Order; Live Orders | Cancel button -> OrdersPage selection reset; existing saved order remains unchanged. | Implemented |
| Distinct service-mode picker | Offer dine-in, takeaway, parcel, token and delivery modes when enabled for this branch, each with appropriate validation. | `orders.new_order.service_mode_picker` | Orders & Tables / New Order | Branches / Branch Configuration; Kitchen / KOT | Branch-owned service-mode policy -> validated selection -> Orders-owned order classification. | Proposed |
| Item-specific cooking instructions | Save and display notes such as less sugar, no onion, extra spice or packing preference per item. | `orders.new_order.item_instructions` | Orders & Tables / New Order | Kitchen / KOT; Live Orders | Staff-entered instruction -> persistent order context -> authorized kitchen ticket. | Proposed |
| Add-ons and customization | Apply permitted extra toppings, sides or preparation options without inventing independent product identities/pricing. | `orders.new_order.item_customizations` | Orders & Tables / New Order | Inventory / Products; Sales & Billing; Kitchen / KOT | Inventory-defined sellable option/price policy -> order item choices -> Sales pricing handoff. | Proposed |
| Fractional quantity input | Support approved decimal quantities where inventory units permit it; retain accurate unit and price conversion. | `orders.new_order.fractional_quantity` | Orders & Tables / New Order | Inventory / Categories & Units; Sales & Billing | Inventory unit precision -> validated quantity input -> local order line. | Proposed |
| Customer selection link | Reuse Customers' own identity search or selection, without duplicating customer creation. | `customers.customer_directory.name_and_phone_search` | Customers / Customer Directory | New Order; Sales & Billing; Customers | Customer-owned branch-scoped identity lookup -> optional order association; no parallel master. | Proposed |
| Delivery details and fulfillment | Capture approved delivery/collection information, promised time and handoff actor separately from the no-table shortcut. | `orders.new_order.delivery_fulfillment` | Orders & Tables / New Order | Customers / Customer Directory; Live Orders; Kitchen / KOT | Approved mode + optional customer address -> local order fulfillment record; no external delivery claim. | Future |
| Customer table QR ordering | Accept externally initiated table-scanned requests only through an authenticated, branch-authorized local order acceptance workflow. | `orders.new_order.table_qr_order` | Orders & Tables / New Order | Tables & Seating; Kitchen / KOT; Future Customer Ordering | Future customer request -> validation and staff acceptance -> local order; no remote source of truth. | Future |

### 3. Live Orders

**Purpose:** Display and safely change unbilled OPEN orders and hand them to the Sales-owned billing workflow.

**Existing UI tab ID:** `live`. **Submodule visibility key:** `orders.live_orders` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_live_orders_page.dart`.

**Display items:** OPEN order cards; order number; table or takeaway label; current amount; Items; Edit; Send to Billing.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Running order list | List only current-branch OPEN orders and their provisional amount. | `orders.live_orders.running_order_list` | Orders & Tables / Live Orders | Orders Overview; Kitchen / KOT; Order Management | OrdersService.load -> OPEN order filter -> actionable list. | Implemented |
| Inspect ordered lines | Show saved names, units, quantities and line amounts without silently recalculating posted sales. | `orders.live_orders.inspect_order_lines` | Orders & Tables / Live Orders | Live Orders; Kitchen / KOT; Order History | Selected current-branch order -> OrdersService.orderLines -> read-only detail. | Implemented |
| Edit running order | Open the existing New Order form with current items and optimistic version for guarded changes. | `orders.live_orders.edit_running_order` | Orders & Tables / Live Orders | New Order; Order Management | Running order card -> New Order editor -> OrdersService.saveOrder. | Implemented |
| Send to Billing | Convert an OPEN order to the existing held DRAFT bill path without collecting payment or posting stock movements. | `orders.live_orders.send_to_billing` | Orders & Tables / Live Orders | Sales & Billing / Hold & Recurring; Kitchen / KOT; Overview | Confirmation -> OrdersService.sendToBilling -> Sales-owned resumable draft. | Implemented |
| Confirm billing handoff | Require a visible confirmation before changing an OPEN order's handoff state. | `orders.live_orders.confirm_billing_handoff` | Orders & Tables / Live Orders | Live Orders; Kitchen / KOT | Confirmation dialog -> guarded handoff action; cancellation makes no write. | Implemented |
| Local order edit conflict protection | Reject stale local edits and handoffs using the latest known order version; do not claim disconnected multi-device conflicts are solved. | `orders.live_orders.local_version_guard` | Orders & Tables / Live Orders | New Order; Order Management; Administration / Backup & Sync | Local order version -> transaction guard -> reject changed record and refresh. | Implemented |
| Filter and search active orders | Filter by table, order reference, service mode, assigned staff, priority and status as approved. | `orders.live_orders.search_and_filter` | Orders & Tables / Live Orders | Live Orders; Kitchen / KOT | Local branch order list and verified metadata -> user-selected filters. | Proposed |
| Priority handling | Mark high-priority orders for the kitchen and distinguish urgent work from ordinary queue order. | `orders.live_orders.priority_management` | Orders & Tables / Live Orders | Kitchen / KOT; Order Management | Authorized priority change -> local lifecycle metadata -> kitchen consumer. | Proposed |
| Hold and resume preparation | Pause an active order for operational reasons without converting it to a Sales held bill. | `orders.live_orders.hold_resume_service` | Orders & Tables / Live Orders | Kitchen / KOT; Order Management | Staff reason -> controlled active-order hold state -> later resume; independent of Sales draft hold. | Proposed |
| Item-level amendment reason | Require reason and permission for reducing or removing submitted items after kitchen acknowledgment. | `orders.live_orders.amendment_reason` | Orders & Tables / Live Orders | Kitchen / KOT; Order Management | Change request -> approval/audit policy -> amended order ticket. | Proposed |
| Assigned waiter | Display or change the responsible on-duty waiter when a verified staff assignment contract exists. | `orders.management.waiter_assignment` | Orders & Tables / Order Management | Live Orders; New Order; Employees | Orders-owned assignment -> Live Orders display; shared canonical key. | Proposed |
| Cross-device live refresh | Keep branch-authorized running orders current across devices while offline edits remain durable and conflicts visible. | `orders.live_orders.multi_device_refresh` | Orders & Tables / Live Orders | Kitchen / KOT; New Order; Administration / Backup & Sync | Local sync queue and inbound changes -> verified refresh; convergence/latency must be tested. | Future |

### 4. Tables & Seating

**Purpose:** Maintain the current branch's restaurant table master and occupancy derived from running orders; distinguish configured metadata from reservations.

**Existing UI tab ID:** `tables`. **Submodule visibility key:** `orders.tables` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_tables_page.dart`.

**Display items:** Add Table button; table cards; table code/name; floor/area label; seating capacity; Free/Occupied/Inactive status; edit dialog and active toggle.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Table directory | List branch-local table resources with name, code and seating details. | `orders.tables.table_directory` | Orders & Tables / Tables & Seating | Tables & Seating; New Order; Overview | OrdersService.load -> local table master -> cards. | Implemented |
| Derived table occupancy | Show Free or Occupied from current OPEN order assignment; never invent a manual occupancy state. | `orders.tables.derived_occupancy` | Orders & Tables / Tables & Seating | Tables & Seating; Overview; New Order | Local table plus open-order association -> read-only occupancy status. | Implemented |
| Create table | Add an identified table to the current branch subject to manager/owner device authorization and input validation. | `orders.tables.create_table` | Orders & Tables / Tables & Seating | Administration; New Order; Tables & Seating | Add dialog -> OrdersService.saveTable -> local table master. | Implemented |
| Edit table information | Update an existing table's code, display name, area or capacity without altering other resource attributes. | `orders.tables.edit_table` | Orders & Tables / Tables & Seating | Tables & Seating; Administration | Existing table -> guarded edit dialog -> local update. | Implemented |
| Activate or deactivate table | Toggle table availability; prevent deactivation while the table has a running order. | `orders.tables.set_table_active` | Orders & Tables / Tables & Seating | New Order; Live Orders | Manager/owner validation -> local active state; occupied table guard. | Implemented |
| Area and capacity metadata | Maintain the table's current area text and positive seating capacity for displays and selection. | `orders.tables.area_and_capacity` | Orders & Tables / Tables & Seating | New Order; Kitchen / KOT | Approved local table fields -> seating views and selection. | Implemented |
| Prevent duplicate table codes | Reject duplicate active code assignments within the current branch. | `orders.tables.unique_table_code` | Orders & Tables / Tables & Seating | Tables & Seating; Administration / Data Management | Validated table code -> local duplicate check -> reject conflicting save. | Implemented |
| Table master role guard | Require verified current-branch Owner/Manager device assignment for table creation or edits. | `orders.tables.manager_table_setup` | Orders & Tables / Tables & Seating | Administration / Access & Security; Tables & Seating | Active device and user mapping -> role check -> allow or reject write. | Implemented |
| Table floor and seating map | Arrange table cards by floor/zone and physical layout, optionally showing seat capacity and accessibility. | `orders.tables.floor_plan` | Orders & Tables / Tables & Seating | New Order; Branches / Branch Configuration | Local area layout preferences -> floor visualization; must not imply location tracking. | Proposed |
| Guest party capacity validation | Warn on party size exceeding table capacity, respecting authorized exception workflow. | `orders.tables.party_size_capacity_check` | Orders & Tables / Tables & Seating | New Order; Reservations | Party size + local seating capacity -> validation/warning; policy pending. | Proposed |
| Seating duration timer | Display elapsed time on occupied tables and alert for excessive dwell only from verified start times. | `orders.tables.seating_duration` | Orders & Tables / Tables & Seating | Overview; Order Management | Branch-local seating start event -> elapsed duration -> alert. | Proposed |
| Table reservation handling | Book, confirm, cancel and seat guests only after reservation ownership and data retention rules are defined. | `orders.tables.table_reservations` | Orders & Tables / Tables & Seating | New Order; Customers; Future Booking Service | Approved reservation request -> local branch seating allocation; no live reservation claim yet. | Future |
| Combine physical tables | Support joining tables for a large party without merging unrelated bills or losing individual table availability. | `orders.tables.combine_tables` | Orders & Tables / Tables & Seating | Order Management; New Order | Multi-table seating request -> guarded local assignment and release. | Proposed |
| Table QR identity | Generate unique branch-bound table QR references with tamper-resistant routing and revocation. | `orders.tables.table_qr_identity` | Orders & Tables / Tables & Seating | New Order; Future Customer Ordering | Table identifier + authorized branch context -> QR enrollment and validation. | Future |
| Bulk table master handoff | Extend Administration's common import workflow to table master with Orders-owned business validation; current importer does not support tables. | `admin.data_management.confirm_local_import` | Administration / Data Management | Tables & Seating; Administration / Data Management | Common CSV/XLSX review -> Orders table-specific validation -> approved local import; extension not implemented. | Proposed |

### 5. Kitchen / KOT

**Purpose:** Give kitchen operators visibility into OPEN orders while preserving a clear distinction between an existing read-only ticket preview and a future persisted KOT lifecycle.

**Existing UI tab ID:** `kitchen`. **Submodule visibility key:** `orders.kitchen` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_kitchen_page.dart`.

**Display items:** Open-order ticket previews; table/takeaway context; expandable saved line details; Ready / Send to Billing handoff button (currently only a billing handoff).

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Open kitchen ticket preview | Display local OPEN orders as read-only kitchen ticket cards; this is not a finalized printable KOT document. | `orders.kitchen.ticket_queue_preview` | Orders & Tables / Kitchen / KOT | Kitchen / KOT; Live Orders | Branch-local OPEN orders -> expandable ticket list. | Implemented |
| Ticket item details | Expand an order to show saved item names, quantities and units for kitchen review. | `orders.kitchen.ticket_item_details` | Orders & Tables / Kitchen / KOT | Kitchen / KOT; Live Orders | OrdersService.orderLines -> local read-only kitchen lines. | Implemented |
| Kitchen-side billing handoff | Offer the same confirmed Sales draft handoff from the kitchen view; no persisted READY state is created by this action. | `orders.live_orders.send_to_billing` | Orders & Tables / Live Orders | Kitchen / KOT; Live Orders; Sales & Billing | Kitchen confirmation -> shared OrdersService.sendToBilling -> Sales draft; never mark prep complete automatically. | Implemented |
| Cooking instruction display | Show the specific preparation notes captured by New Order once they are durably associated with a submitted item. | `orders.new_order.item_instructions` | Orders & Tables / New Order | Kitchen / KOT; New Order | Approved order item notes -> kitchen ticket; same owner key. | Proposed |
| Kitchen acknowledgment | Record when the station first accepts the ticket, including actor and time for audit. | `orders.kitchen.acknowledge_ticket` | Orders & Tables / Kitchen / KOT | Live Orders; Overview | Kitchen actor -> authorized local preparation state -> audit and sync. | Future |
| Preparation status lifecycle | Track queued, accepted, preparing, ready and handed-over states with safe and reversible rules where allowed. | `orders.kitchen.preparation_status` | Orders & Tables / Kitchen / KOT | Overview; Live Orders; Dashboard; Reports | Authorized kitchen state transition -> local order lifecycle -> consumers. | Future |
| Partial item readiness | Support prepared quantities or partially completed multi-item orders without prematurely completing the whole order. | `orders.kitchen.partial_item_ready` | Orders & Tables / Kitchen / KOT | Live Orders; Order Management | Item preparation events -> aggregated ticket readiness. | Future |
| KOT issue and sequence | Create an identifiable KOT dispatch with versioned item changes and idempotent generation. | `orders.kitchen.generate_kot` | Orders & Tables / Kitchen / KOT | New Order; Kitchen / KOT; Order History | Submitted order snapshot -> uniquely traceable kitchen dispatch. | Proposed |
| Kitchen station routing | Route items such as beverages, bakery and hot food to branch-configured preparation stations. | `orders.kitchen.station_routing` | Orders & Tables / Kitchen / KOT | New Order; Inventory / Products; Administration | Item-to-station policy -> authorized local ticket views; no duplicate order copy. | Future |
| KOT printing and reprint | Print/reprint only previously authorized kitchen ticket snapshots with duplicate/reprint indication and print failures visible. | `orders.kitchen.kot_print_reprint` | Orders & Tables / Kitchen / KOT | Administration / Business Settings; Branches / Branch Configuration | KOT snapshot + shared printer profile -> print adapter -> local print event. | Future |
| Preparation timer and delays | Alert on thresholds using actual kitchen acknowledgment and preparation timestamps. | `orders.kitchen.preparation_timer` | Orders & Tables / Kitchen / KOT | Overview; Live Orders; Reports | Local lifecycle times + approved service targets -> delay alert. | Future |
| Printer setup reuse | Use the Administration-owned print configuration; Orders must not create a second printer-settings engine. | `admin.business_settings.printer_setup` | Administration / Business Settings | Kitchen / KOT; Sales & Billing | Authorized device print profile -> Orders KOT print consumer; owner settings currently proposed. | Proposed |

### 6. Order Management

**Purpose:** Control exceptional changes to running orders, table reassignment and supervised service actions without taking ownership of invoices, stock or cash.

**Existing UI tab ID:** `management`. **Submodule visibility key:** `orders.management` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_management_page.dart`.

**Display items:** Current OPEN order list; assigned table label; Transfer button; transfer/unassign selection dialog; notices for unsupported merge/split and authorization workflows.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Manage running order list | Present branch-local OPEN orders eligible for service management. | `orders.management.running_order_list` | Orders & Tables / Order Management | Order Management; Live Orders | OrdersService.load -> OPEN orders -> service management list. | Implemented |
| Transfer order to free table | Move an OPEN order to another valid, available table while retaining the same order and its lines. | `orders.management.table_transfer` | Orders & Tables / Order Management | Tables & Seating; Live Orders; Kitchen / KOT | Select free table -> OrdersService.transferOrder -> guarded local update. | Implemented |
| Unassign table | Convert a running order to no-table mode while preserving its item lines, without implying a delivery-mode classification. | `orders.management.unassign_table` | Orders & Tables / Order Management | New Order; Tables & Seating | Transfer dialog no-table choice -> guarded local order update. | Implemented |
| Transfer safety validation | Reject inactive, unauthorized-branch or already-occupied targets and stale known order versions. | `orders.management.transfer_guard` | Orders & Tables / Order Management | Tables & Seating; Administration / Access & Security | Current branch/device identity + table availability + order version -> reject or commit transfer. | Implemented |
| Merge compatible orders | Combine explicitly selected running orders, with line and billing provenance preserved and duplicate financial events prevented. | `orders.management.merge_orders` | Orders & Tables / Order Management | Live Orders; Sales & Billing; Tables & Seating | Authorized merge request -> one active order with original references and audit trail. | Proposed |
| Split an order | Divide selected quantities or guests into distinct running orders without duplicating charges or stock consumption. | `orders.management.split_order` | Orders & Tables / Order Management | Sales & Billing; Live Orders; Tables & Seating | Original order -> partition lines and associations -> guarded local child orders. | Proposed |
| Cancel open order | Allow authorized cancellation of an unbilled order with reason and kitchen awareness; paid sales require Returns-owned reversal. | `orders.management.cancel_open_order` | Orders & Tables / Order Management | Live Orders; Kitchen / KOT; Returns & Refunds | Current OPEN order + reason + permission -> local cancellation and audit. | Proposed |
| Cancel individual item | Remove or cancel a submitted kitchen item with quantity and stage checks, notifying the affected kitchen station. | `orders.management.cancel_order_item` | Orders & Tables / Order Management | New Order; Kitchen / KOT; Sales & Billing | Item cancellation request -> validation -> local amended order/KOT. | Proposed |
| Cancellation reason catalogue | Offer controlled reasons with staff attribution for voids, waste and correction review. | `orders.management.cancellation_reason` | Orders & Tables / Order Management | Administration; Reports; Kitchen / KOT | Local policy and action reason -> verified cancellation audit. | Proposed |
| Supervisor cancellation approval | Require manager confirmation for high-risk or late-stage order cancellations. | `orders.management.cancel_approval` | Orders & Tables / Order Management | Administration / Access & Security; Employees | Verified manager credentials/role -> recorded approval decision -> authorized action. | Future |
| Assign waiter | Assign a branch-authorized on-duty waiter and retain change history; Employees owns the staff and shift master. | `orders.management.waiter_assignment` | Orders & Tables / Order Management | Live Orders; Employees / Staff Directory; Kitchen / KOT | Employees-owned eligible staff roster -> Orders assignment -> local order audit. | Proposed |
| Merge or split table linkage | Keep physical table allocations coherent when orders move, split or merge; one OPEN order per table until policy is explicitly extended. | `orders.management.table_order_consistency` | Orders & Tables / Order Management | Tables & Seating; New Order | Order grouping action -> atomic branch-local seating consistency. | Proposed |
| Service action audit trail | Record who transferred, merged, split, canceled or reallocated an order and why. | `orders.management.action_audit` | Orders & Tables / Order Management | Administration / Access & Security; Reports & Analytics | Authorized service action -> local actor/timestamp/reason audit -> owner review. | Future |
| Multi-device conflict resolution | Resolve duplicated table assignment or concurrent disconnected edits through review rather than last-write-wins overwrites. | `orders.management.sync_conflict_resolution` | Orders & Tables / Order Management | Administration / Backup & Sync; Live Orders | Sync conflict metadata -> Orders-owned safe reconciliation -> local accepted state. | Future |

### 7. Order History

**Purpose:** Allow staff to review locally retained order records from this branch while leaving invoice/receipt history and detailed analytics to Sales and Reports.

**Existing UI tab ID:** `history`. **Submodule visibility key:** `orders.history` (**target feature configuration; enforcement Proposed**). **Current file:** `lib/features/orders/orders_history_page.dart`.

**Display items:** Historical order cards; order number; current record status; last table label; provisional/final recorded amount; click-to-inspect line dialog.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| Order history list | Show retained non-OPEN Orders-origin records from the current branch only; never include ordinary POS sales just because they are bills. | `orders.history.order_list` | Orders & Tables / Order History | Order History; Customers; Reports & Analytics | Local Orders-origin record filter -> branch-scoped history list. | Implemented |
| Order status label | Display recorded DRAFT/POSTED/VOID status accurately; do not equate POSTED with kitchen delivery or DRAFT with completed service. | `orders.history.recorded_status` | Orders & Tables / Order History | Order History; Sales & Billing | Saved order-to-bill record state -> status text; fulfillment status remains unverified. | Implemented |
| Inspect historical items | Open read-only details with saved item names, quantity and line values. | `orders.history.inspect_order_lines` | Orders & Tables / Order History | Customers; Sales & Billing; Returns & Refunds | Selected historical order ID -> OrdersService.orderLines -> historical detail. | Implemented |
| History search and filters | Search by order reference, date range, mode, table, customer and outcome, with paging for long-lived branches. | `orders.history.search_filter` | Orders & Tables / Order History | Customers; Reports & Analytics | Current-branch local history -> filtered/paged result. | Proposed |
| Order lifecycle timeline | Display immutable creation, amendment, kitchen, transfer and billing handoff events in time order. | `orders.history.lifecycle_timeline` | Orders & Tables / Order History | Live Orders; Kitchen / KOT; Order Management | Verified service events -> chronological local timeline; absent data shown as unavailable. | Proposed |
| Billing handoff trace | Link an Orders-origin handoff to Sales' own finalized invoice without duplicating invoice ownership. | `orders.history.billing_handoff_trace` | Orders & Tables / Order History | Sales & Billing / History; Returns & Refunds | Orders-origin reference -> Sales-owned invoice display; no cloned financial record. | Proposed |
| Customer order history | Display only this branch's permitted orders for a selected customer profile and hide unauthorized customer data. | `orders.history.customer_order_history` | Orders & Tables / Order History | Customers / Customer Directory; Sales & Billing | Customers-owned selected identity -> branch-scoped Orders history -> consumer link. | Future |
| Cancelled order reasons | Show authorized cancellation actor, reason, affected items and decision history. | `orders.history.cancellation_audit` | Orders & Tables / Order History | Order Management; Administration; Reports | Order Management cancellation audit -> read-only history. | Future |
| Kitchen preparation metrics | Show actual preparation/ready intervals only after valid kitchen state times are retained. | `orders.history.kitchen_timings` | Orders & Tables / Order History | Kitchen / KOT; Reports & Analytics | Kitchen-owned preparation lifecycle -> elapsed-time history. | Future |
| Staff and waiter attribution | Display permitted order handling actors and link to Employees' staff profile without exposing protected HR fields. | `orders.history.staff_attribution` | Orders & Tables / Order History | Employees / Incentives & Performance; Reports | Orders assignment events + Employees identity policy -> read-only attribution. | Future |
| Returns and refund navigation | Deep-link a posted order's invoice into Returns & Refunds, which alone validates reversal and stock disposition. | `orders.history.returns_handoff` | Orders & Tables / Order History | Returns & Refunds; Sales & Billing | Orders-origin posted sale reference -> Returns-owned authorization and refund workflow. | Future |
| Owner reports handoff | Open Reports & Analytics filtered to this branch's permitted order facts, rather than generating a second advanced report engine. | `orders.history.reports_handoff` | Orders & Tables / Order History | Reports & Analytics; Dashboard | Orders local history filter -> Reports-owned metrics and export. | Future |


## C. Cross-Module Dependency Matrix

There are **28 documented owner/consumer interactions**. These are contracts, not evidence that all proposed/future modules are implemented. Existing owner-document keys are preserved; rows explicitly marked provisional require reconciliation before activation.

| Function Key | Owner | Consumers | Expected Interaction |
|---|---|---|---|
| `orders.overview.active_orders_count` | Orders & Tables / Overview | Branches / Branch Performance; Dashboard | Authorized current-branch open-order total reused in summary views. |
| `orders.live_orders.send_to_billing` | Orders & Tables / Live Orders | Sales & Billing / Hold & Recurring; Kitchen / KOT | Handoff produces a held draft only; Sales owns invoice posting, taxes, collection and stock validation. |
| `orders.new_order.select_product` | Orders & Tables / New Order | Inventory / Products; Inventory / Stock Balance | Orders presents a selector while Inventory maintains product identity and sellability policy. |
| `inventory.products.product_lookup` | Inventory & Stock / Products | New Order; Kitchen / KOT; Purchase; Sales | Reuse future canonical Inventory lookup service; currently Orders reads local product references through OrdersService. |
| `inventory.stock_balance.sale_availability_check` | Inventory & Stock / Stock Balance | Sales & Billing; New Order; Live Orders | Sales validates sellability at posting, not when an OPEN order is first saved. |
| `inventory.stock_balance.reserved_available_quantity` | Inventory & Stock / Stock Balance | New Order; Sales & Billing; Order Management | Future order-reservation policy determines committed vs available quantities; no implicit stock reservation. |
| `customers.customer_directory.name_and_phone_search` | Customers / Customer Directory | New Order; Sales & Billing | Customer-owned local lookup for optional order association; Orders must not clone identity master. |
| `customers.customer_directory.addresses_and_preferred_address` | Customers / Customer Directory | New Order / Delivery | Reuse permitted local address for future delivery mode; customer privacy remains Customers-owned. |
| `employees.overview.on_duty_now` | Employees / Overview | Order Management; Live Orders | Consume authorized current-branch duty roster for eligible waiter assignment. |
| `employees.staff_directory.employee_profile_view` | Employees / Staff Directory | Order History; Order Management | Follow protected staff profile link, not HR data replication. |
| `branches.branch_configuration.service_mode` | Branches / Branch Configuration | New Order; Tables & Seating | Approved branch-level available order modes drive Orders UI, not Orders-owned configuration copies. |
| `branches.branch_configuration.opening_hours` | Branches / Branch Configuration | Tables & Seating; New Order; Overview | Future scheduling and reservation limits consume branch hours. |
| `branches.branch_configuration.printer_binding` | Branches / Branch Configuration | Kitchen / KOT; Sales & Billing | Proposed branch-specific binding; reconcile with Administration's general printer setup. |
| `admin.business_settings.printer_setup` | Administration / Business Settings | Kitchen / KOT; Sales & Billing | Shared print destination and paper setup; Orders owns ticket output, not setup. |
| `admin.data_management.confirm_local_import` | Administration / Data Management | Tables & Seating; Inventory; Customers | Common local XLSX/CSV import approval; table-specific import adapter remains unimplemented. |
| `admin.backup_sync.business_sync_queue` | Administration / Backup & Sync | Live Orders; Overview; Kitchen / KOT | Reuse existing business sync state without implementing a second Orders network synchronizer. |
| `admin.backup_sync.sync_conflict_review` | Administration / Backup & Sync | Order Management; Live Orders | Show conflict metadata and delegate business reconciliation back to Orders. |
| `orders.management.waiter_assignment` | Orders & Tables / Order Management | Live Orders; Employees / Incentives & Performance | Orders owns assignment history; Employees owns staff identity and payroll attribution rules. |
| `orders.history.customer_order_history` | Orders & Tables / Order History | Customers / Customer Directory | Customers links into branch-scoped Orders history using one Orders-owned key. |
| `orders.history.returns_handoff` | Orders & Tables / Order History | Returns & Refunds; Sales & Billing | For posted invoices only; Returns owns refunds, reversal approvals and item disposition. |
| `orders.history.reports_handoff` | Orders & Tables / Order History | Reports & Analytics; Dashboard | Reports owns trends, exports and comparatives over one authorized branch. |
| `orders.kitchen.kot_print_reprint` | Orders & Tables / Kitchen / KOT | Administration / Business Settings; Branches / Branch Configuration | Future KOT output consumes shared profile; separate printing engines prohibited. |
| `orders.tables.table_reservations` | Orders & Tables / Tables & Seating | Customers; Future Booking Service | Future appointment/seat booking produces authorized branch-local table allocation. |
| `credit.accounts.customer_outstanding` | Credit & Dues / Accounts (provisional owner key) | Sales & Billing; Customers; Order History | Credit owns receivable balance and follow-up; Orders may only show owner-produced indicators. |
| `sales.billing.post_invoice` | Sales & Billing / New Billing (provisional key) | Orders / Live Orders; Cash Handling; Inventory | Sales resumes a handed-off draft, validates final totals and posts invoice exactly once. |
| `cash.drawer.record_cash_movement` | Cash Handling / Drawer (provisional key) | Sales & Billing; Orders / History | Cash owns drawer settlement linkage; Orders creates no cash movement. |
| `returns.refunds.process_refund` | Returns & Refunds / Refunds (provisional key) | Orders / History; Sales & Billing; Inventory | Returns owns posted-sale reversal and refund decision; Orders offers only a link. |
| `reports.orders.fulfillment_analysis` | Reports & Analytics / Order Analysis (provisional key) | Orders / History; Dashboard | Reports owns cross-period order analytics, restricted to active branch. |

### Responsibility boundaries and future integration

- **Sales & Billing:** Owns posted invoices, GST/taxes, discounts, invoice number, payment collection, receipt/WhatsApp sharing and final Sales history. Orders owns OPEN order entry and the guarded handoff to a Sales-held draft. Ordinary Sales bills and Orders-origin bills remain distinguishable.
- **Inventory & Stock:** Owns product codes, units, active-branch pricing/sellability, balance, ingredient consumption, stock adjustment and stock ledger. Orders may select products, but cannot silently reserve/deplete stock or create a second master; a future inventory reservation policy must be explicitly approved.
- **Customers:** Owns customer profiles, identity validation, contact permissions, addresses and loyalty/feedback. Orders may associate a locally authorized customer with a single-branch order and expose its own customer-filtered history, without duplicating profile management.
- **Employees:** Owns roster, attendance, payroll, incentives and protected identity. Orders owns waiter-to-order assignment once the on-duty person is validated; Employee incentives may consume verified completed-order actor references without modifying orders.
- **Administration / Branches:** Administration owns generic import flow, access policy, synced feature visibility, device printing defaults, backup and sync review; Branches owns the current branch's operational preferences and equipment binding. Orders owns table master/business validation and KOT issuance. Printer configuration ownership overlap needs resolution.
- **Cash Handling / Credit & Dues:** Cash owns drawer movement and shift reconciliation; Credit owns customer/supplier due balances, reminders and verified collection lifecycle. Neither belongs to Orders. The Sales posting/payment flow is the gateway to these owners.
- **Returns & Refunds:** Owns original-invoice-linked return eligibility, credit notes, refunds and stock disposition after an invoice is posted. Order cancellation before billing and post-sale refund must be separate, audited operations.
- **Purchase / Suppliers / Expenses / Assets & Maintenance:** Purchase and Suppliers manage procurement, goods, suppliers and sourcing; Expenses manages business costs; Assets manages equipment maintenance. Orders may display shared product, kitchen equipment readiness or service availability via owner APIs/services, never create another ledger.
- **Dashboard / Reports & Analytics:** Dashboard summarizes active-branch running-order status and alerts; Reports owns advanced historical analysis, drilldown and exports. Neither should own order changes. Historical cross-branch comparisons are outside the POS app.
- **Future Integration — customer QR ordering, booking service, kitchen stations, KOT printers, delivery and remote device order entry:** Accept branch-authorized inputs into local processing, with explicit consent, permissions and conflict handling. None is production-ready solely because a future consumer is identified here.

## D. Functional, Visibility and Architecture Acceptance Criteria

1. **Module visibility:** With local module state `orders = 0`, hide navigation, shortcuts, deep-link entry points and all Orders screens. With `orders = 1`, display only permitted submodules and functions; enabled must not bypass role/plan checks.
2. **Submodule/function visibility:** With a feature key set to 0, its entire UI/action surface is absent or disabled in every consumer, including Overview shortcuts, Kitchen duplicates, mobile and Windows UI. Reuse the same owner key when consumed in another module. Direct calls remain independently denied.
3. **Authorization:** Every mutating action validates the active authorized branch, current device, authenticated actor and applicable role/subscription policy before local commit. A Manager/Owner-only table master operation must reject a lower role even if a screen is directly invoked. Missing centrally distributed policy fails safely.
4. **Offline order capture:** With no internet, a permitted user can create an OPEN order locally, inspect lines and navigate its current table. Existing business synchronization retries later; no remote database call is required for initial save.
5. **No premature inventory or cash impact:** Creating, editing, transferring or canceling an OPEN order must not create a posted invoice, recorded sale, stock deduction or payment. Posting through Sales uses Inventory's current-branch validations and prevents duplicate effects.
6. **Table lifecycle:** Only current-branch active tables may be selected. Locally known occupied tables cannot be independently assigned twice; changing and deactivating a busy table is blocked. Simultaneous offline device edits require a documented, tested reconciliation policy before asserting global uniqueness.
7. **Handoff and billing:** A guarded OPEN-to-DRAFT handoff is visible to Sales' held-bill workflow. Sales must own the final tax, discounts, payments, receipt and stock posting. Duplicate clicking, retry or sync must not post twice.
8. **Kitchen honesty:** A read-only ticket preview may be shown now; Ready, Preparing, Printed and Delivered are unavailable until their actual lifecycle exists. The current Kitchen handoff button must not be used as proof of food readiness.
9. **Order changes:** Saved item edits and table transfer reject stale known local versions with a useful refresh message. Future merge/split/cancel actions require actor, reason, state guards, billing reconciliation and audit.
10. **Owner-key reuse:** Inventory product lookup, Customers profile search, Employee on-duty roster, Administration import/printer, Branches service modes, Sales billing, Cash collections, Credit ledger, Returns refunds and Reports analytics cannot be duplicated under Orders feature keys.
11. **Data protection:** Staff and customer personal data follows the owner modules' local access rules; no branch-wide or tenant-wide discovery from Orders. The active branch scope holds for every list, details dialog, search, export and sync operation.
12. **Configuration:** Table import is not considered done until the existing Administration engine supports a separately approved Orders table adapter. Orders tab reorder persistence is not considered done until the shared provider supports `ui.orders.tabs`.
13. **Cross-platform and quality:** Verify Flutter analyzer, Android/Windows builds, schema compatibility, local reopen persistence, branch isolation, permissions, disabled feature keys, role failures, handoff, duplicate attempts, real-device offline behavior and multi-device sync. No such test execution is claimed by this document.
14. **No unauthorized extensions:** Future submodules, folders, keys, storage migrations or API/admin edits require separate approval. This document is a specification only and authorizes no implementation outside the single documentation file.

## E. Open Decisions / Conflicts / Needs Verification

1. NV-01 — The seven Orders tabs are hardcoded in OrdersPage; `app_features` submodule/function 0/1 visibility is not currently read or enforced. Final feature catalog keys and gating adapter require owner approval and verification.
2. NV-02 — `AppDataProvider` implements `ui.inventory.tabs` and `ui.sales.tabs`, but not `ui.orders.tabs`. Drag reorder appears in UI, yet persistent Orders tab order is not implemented; do not represent it as persistent.
3. NV-03 — OrdersService guards module, device and branch identity; table-master writes additionally verify a Manager/Owner device. Per-function actor authorization, plan gates and direct invocation restrictions are not generally enforced for other order actions.
4. NV-04 — The local occupied-table check does not prove simultaneous uniqueness across disconnected devices. Reconciliation, inter-device conflict policy, retry idempotency and lost-update handling require multi-device verification.
5. NV-05 — Actual kitchen KOT acknowledgment, preparation stages, partial readiness, station routing and printer success states are absent. The currently labeled Ready / Send to Billing action only hands an order to Sales as a DRAFT; readiness must not be inferred.
6. NV-06 — Order type is currently inferred from whether a table is selected; parcel, takeaway, token, delivery and dine-in classifications, delivery address and customized preparation instructions are not separately verified as persistent.
7. NV-07 — Table reservation, floor plan, combine tables, guest count, occupancy start and table QR registration are not implemented; their operation and responsible booking integration require separate approval.
8. NV-08 — Order cancellation, line-level void, split/merge, supervisor approval, waiter assignment and detailed action audit require approval of workflow, permissions and immutable lifecycle semantics.
9. NV-09 — The Administration import engine is implemented for other master types, but the Tables import type, column mapping and Orders business validation are not yet present. `admin.data_management.confirm_local_import` must not be described as an implemented table import.
10. NV-10 — Sales and Orders share draft handoff, but an end-to-end Android/Windows round trip of order creation -> draft -> resumed invoice -> stock effects -> payment has not been runtime verified here; duplicate financial action protection needs tests.
11. NV-11 — The active-branch scope is mandatory for every feature and sync event; future reservation, QR, supplier and booking integrations must not surface another branch's operational data. Exceptions for approved inter-branch stock transfer are owned outside Orders.
12. NV-12 — Purchase, Suppliers, Customers, Employees, Branches, Administration and Inventory owner docs were accessible. Sales, Dashboard, Cash, Returns, Reports, Expenses, Assets and Credit & Dues owner Functional Expectation documents were not all available as repository files at inspection time.
13. NV-13 — Sales, Cash, Returns, Reports and Credit matrix keys explicitly marked provisional must be reconciled against authoritative owner feature catalogs before enabling consumer navigation or permissions.
14. NV-14 — Customer documents use both `customers.customer_directory.add_customer` and `customers.customer_directory.create_customer` in different places; choose one Customers-owned canonical key rather than copying either into Orders.
15. NV-15 — Branch-specific printer binding and Administration's printer setup overlap in presentation; define owner boundaries so Orders only consumes printing configuration and owns KOT ticket issuance.
16. NV-16 — `OrdersSnapshot.history` is a retained non-OPEN Orders-origin list, not a complete restaurant fulfillment audit. A billing POSTED state must not be presented as kitchen-delivered or served without an independent confirmed service event.
17. NV-17 — Only code inspection was performed for this documentation; Flutter analyzer, Windows/Android device build, real printer behavior, two-device sync and permission-regression tests were not run as part of this documentation-only change.

## F. Source References and Verification Scope

### Source code verified on the requested branch

- [`orders_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_page.dart) — current Orders implementation and its supported behavior.
- [`orders_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_service.dart) — current Orders implementation and its supported behavior.
- [`orders_overview_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_overview_page.dart) — current Orders implementation and its supported behavior.
- [`orders_new_order_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_new_order_page.dart) — current Orders implementation and its supported behavior.
- [`orders_live_orders_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_live_orders_page.dart) — current Orders implementation and its supported behavior.
- [`orders_tables_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_tables_page.dart) — current Orders implementation and its supported behavior.
- [`orders_kitchen_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_kitchen_page.dart) — current Orders implementation and its supported behavior.
- [`orders_management_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_management_page.dart) — current Orders implementation and its supported behavior.
- [`orders_history_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/orders/orders_history_page.dart) — current Orders implementation and its supported behavior.
- [`lib/app.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/app.dart) — existing Orders and Sales app-shell routing; module visibility is provided by the shared module catalog.
- [`lib/features/sales/sales_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_page.dart), [`sales_service.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_service.dart), [`sales_hold_recurring_page.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/sales/sales_hold_recurring_page.dart) — Sales-held draft, resumed billing and final payment responsibilities.
- [`lib/core/common/app_data_provider.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/app_data_provider.dart) — module/feature reads and currently supported UI tab order resource names; demonstrates missing Orders preference persistence.
- [`lib/core/common/sync_engine.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/common/sync_engine.dart), [`lib/core/system_sync/system_sync.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/system_sync/system_sync.dart) — existing separation of business sync and centrally managed configuration sync.
- [`lib/core/database/app_database.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/app_database.dart) — local encrypted database lifecycle and activated branch/device identity, cited only for architecture.
- [`Orders & Tables.json`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/core/database/Data%20Inject/Modules/Orders%20%26%20Tables.json) — bundled module metadata identifying the module ID `orders`; this is not proof of runtime feature-key enforcement.
- [`lib/ui_kit/sub_module_navigation.dart`](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/ui_kit/sub_module_navigation.dart) — shared navigation/reorder component reused by Orders.

### Related existing Functional Expectation documents cross-referenced

- [administration Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/administration/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [branches Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/branches/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [inventory Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/inventory/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [purchase Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/purchase/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [suppliers Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/suppliers/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [customers Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/customers/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.
- [employees Functional Expectation](https://github.com/mani-baskar/App_Kallah_POS/blob/v1.0.1/lib/features/employees/Functional%20Expectation.md) — read-only source for ownership boundaries, proposed keys and shared integration responsibilities.

The source folders for Dashboard, Sales, Cash, Returns & Refunds, Reports & Analytics, Expenses and Assets & Maintenance did not contain equivalent owner `Functional Expectation.md` files during this check. Credit & Dues was discussed as a separate module but did not have a verified direct `lib/features/credit/` folder/document in the inspected tree. These missing owner references remain **Needs Verification**, not invented sources.

### Related project conversations and approved decisions

- **Orders & Tables Module Development (current project conversation; November 21, 2026):** Approved seven-submodule ownership, Template 03, reuse of existing local storage/navigation, single-branch behavior, table and kitchen previews, billing handoff, and explicitly deferred advanced operations.
- **Sales & Billing Module Development (November 21, 2026):** Invoice posting, held drafts, payment/receipt and Sales history remain Sales-owned.
- **Inventory Module Development (November 21, 2026):** Inventory owns item masters, pricing and stock effects; Orders consumes current-branch references.
- **Dashboard, Branches and cross-branch policy discussions (November 21, 2026):** POS is strictly one authorized branch; another branch's operations are excluded.
- **Customer, Employee, Suppliers, Purchase, Administration, Reports, Returns, Cash, Assets & Maintenance, Expenses and Credit & Dues module discussions (November 20–21, 2026):** Owner boundaries and planned shared workflows were reviewed where project history was available. Full verbatim transcript links were not independently verified and therefore are not fabricated.
- **Native runtime/build tests and external API/admin behavior:** Not executed or changed during this documentation work; any production-readiness inference is **Needs Verification**.

## G. Coverage and Documentation-Only Change Boundary

- **Existing submodules:** 7
- **Functional table rows:** 92 (40 Implemented, 30 Proposed, 22 Future)
- **Unique canonical function keys across the seven tables:** 88; shared keys deliberately occur in more than one consumer table without minting duplicate owner keys.
- **Cross-module dependency matrix rows:** 28
- **Open decisions and verification items:** 17
- **Documentation boundary:** Only `lib/features/orders/Functional Expectation.md` is authorized for create/update/commit/push. No Dart, SQLite, hosting/API/admin configuration, folder structure or feature catalog change is part of this document.
