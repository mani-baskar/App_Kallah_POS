# KALLAH POS — Customers Module Functional Expectation

> **Repository:** `mani-baskar/App_Kallah_POS`  
> **Branch:** `v1.0.1`  
> **Output:** `lib/features/customers/Functional Expectation.md`  
> **Review date:** 2026-11-21  
> **Code baseline inspected:** `f3b341cf914cb3b479504f73a8455b9f4338ffff`  
> **Scope:** Functional contract only. No Dart source, configuration, SQL/hosting schema, API, migrations, file structure or runtime behavior is authorized by this document.

## A. Module Overview

**Module:** Customers (Customer Management). **Existing module ID:** `customers`. **Existing folder:** `lib/features/customers/`. **Purpose:** Maintain a trustworthy, privacy-aware relationship with customers served by the device's **one activated and authorized POS branch**, and provide reusable customer identity, group, loyalty, consent and feedback functions to Sales, Orders and other owner modules. Customers does **not** own invoice creation, payment posting, credit collection, refund settlement, multi-branch reporting or global customer data.

**Total proposed submodules: 7. Existing implemented Customers submodules: 0.** At the inspected baseline, this existing folder contains only `.gitkeep`. The seven entries below are functional proposals from the Customer Module conversation; they are not implemented Customer pages. Credit & Dues remains a linked customer presentation submodule while the business ledger and collection workflows belong to the separately proposed Credit module.

| # | Submodule | Proposed visibility key | Customer screen state |
| 01 | Overview | `customers.overview` | Not implemented in Customers |
| 02 | Customer Directory | `customers.customer_directory` | Not implemented in Customers |
| 03 | Customer Groups | `customers.customer_groups` | Not implemented in Customers |
| 04 | Loyalty & Rewards | `customers.loyalty_rewards` | Not implemented in Customers |
| 05 | Credit & Dues | `customers.credit_dues` | Not implemented in Customers |
| 06 | Communication & Engagement | `customers.communication_engagement` | Not implemented in Customers |
| 07 | Feedback & Insights | `customers.feedback_insights` | Not implemented in Customers |

### Verified implementation baseline and status interpretation

- **Implemented shared foundations, not Customer submodules:** bundled `Customers.json` identifies the `customers` module; `AppDataProvider` loads activated module and feature snapshots from SQLite; `SystemSync` distributes locally applicable module/feature/plan/roster configuration; `UiSubModuleNavigation` has pinned Overview, swipe/active-tab scrolling and five-second idle hide. None of these by itself implements a Customer page.
- **Implemented Customer-related consumers:** `SalesService.customers()` provides a locally queried customer picker for Sales, and Administration's `DataImportService` has Customers XLSX/CSV validation, duplicate matching and confirmed local import. A verified service does not imply a working Customer Directory button or the proposed feature key is already enforced.
- **Implemented:** The explicitly described operation was found in inspected code. It may be owned by another module. Its listed canonical function key can still be a **proposed identifier** awaiting catalog activation; code existence is not proof that the key is installed.
- **Proposed:** Defined functional expectation; Customer UI/permissions and most business flows are not yet implemented or approved for code delivery.
- **Future:** Deferred integration needing separate module owner, permissions, product rules, data design or service approval. **Needs Verification** is tracked under Open Decisions.

### Architecture, visibility, privacy and UI requirements

1. **Offline-first:** Every Customer-owned business decision, read and write operates against the activated, encrypted local SQLCipher SQLite through the existing `AppDatabase` patterns. Network calls cannot be required for a valid local customer operation. Approved backups, business synchronization and centrally managed configuration distribution are separate concerns, not remote business processing.
2. **Strict branch isolation:** Resolve the authorized active `branch_id` and tenant identity from activation/local SQLite for every list, profile, receipt link, reward, message, feedback and analytic. Never accept a foreign branch ID from a filter, QR link, imported worksheet or navigation route. No other branch's activity, staff, financials, dues, customer notes or customer operations may be displayed, imported or synchronized into the POS.
3. **Customer identity across branches:** A previously discussed tenant-level common profile conflicts with the later, stricter single-branch POS rule. A profile may use only identity records explicitly authorized for the active branch, with no cross-branch behavior or history. Tenant-wide deduplication and common profiles are **Needs Verification** or a future separately authorized application.
4. **Module visibility:** `customers` is the verified legacy module key. Effective activated local SQLite `app_modules` (user-facing “modules”) controls display (`enabled=0`: Hide; `enabled=1`: eligible to show). Bundled `Customers.json` is seed/preview metadata, not final runtime authority. The later unfiltered Hosting feature-group design keeps disabled modules in local SQLite but hidden from the normal menu.
5. **Submodule visibility:** Each proposed `customers.<submodule>` is resolved through the local `app_features` (“features”) catalog and local role/plan/device access. Value `0` hides the tab and every entry point; `1` is necessary but insufficient. Actual catalog existence/namespace must be verified.
6. **Function visibility:** Every function uses its owner-defined `<owner_module>.<owner_submodule>.<function>` key, lowercase snake_case, dot-separated. Value `0` hides or disables **all** copies of its button, menu, shortcut, option, action, chart or linked entry point. A `1` does not bypass role/plan permissions. A disabled Credit key never becomes available merely because `customers.credit_dues` is visible.
7. **Direct invocation protection:** Every command and sensitive read must revalidate the effective local module/submodule/function, active branch, authenticated actor, linked device, role and plan. On denial, fail closed and show the appropriate access restriction or plan-upgrade guidance, without revealing suppressed customer data.
8. **Single canonical owner:** Shared business actions are not duplicated in Customers. Sales owns invoices/bill adjustments and invoice text. Orders owns order execution. Cash owns payment posting. Credit owns receivables, collections and due follow-ups. Returns owns return/refund lifecycle. Administration owns the existing Excel/CSV engine and access policy. Reports owns deep analytical reporting. Customers owns relationship identities, groups, loyalty, consent and feedback.
9. **Permission and data minimization:** Employee, Senior Employee, Manager and Owner are the four established role types. The exact Customer action matrix is not approved. Mask private fields by role; collect DOB, special dates, GST details and notes only for approved purposes. Never expose personal notes in an invoice, WhatsApp text or public receipt.
10. **Shared UI:** When Customer pages are separately approved, reuse `UiSubModuleNavigation` and the app theme instead of inventing another tab framework. Overview is pinned first and cannot be reordered. The active swiped tab should scroll into view, labels must remain readable, the tab strip auto-hides after five seconds of idle time, user scrolling reveals it, and interaction follows the shared hide/show behavior. Customer-specific tab-order persistence and visual template style have **not** been implemented or selected.
11. **Owner handoffs and sync safety:** Local writes are durable first and carried by the already existing business sync mechanism when available. Linked transaction references must remain idempotent: no repeated loyalty award, collection, refund or import from a retry. Customer screens never write another module's monetary balances directly.
12. **External communications:** A manual share opens the user's device composer/share intent; it does not prove a message was sent or delivered. Promotional engagement always respects explicit customer consent and opt-out. Automated messaging and cloud/customer self-service are separate Future Integrations.

## B. Submodule Functional Tables

### 1. Overview

**Purpose:** A current-branch customer relationship snapshot and safe navigation, not a second business-wide Dashboard or Reports engine.  
**Display items:** Customer total, new/regular/inactive summaries, repeat-visit indicator, upcoming birthdays, attention queue, recent permitted activity, guarded shortcuts.  
**Visibility key:** `customers.overview` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Overview landing | Open a branch-limited customer landing page with safe zero-data and loading states. | `customers.overview.overview_landing` | Customers / Overview | Customers | Local current-branch customer projections to read-only screen. | Proposed |
| Customer count | Count eligible customers belonging to the activated branch only; do not count another branch's activity. | `customers.overview.customer_count` | Customers / Overview | Customers; Dashboard | Current-branch customer records to aggregate count. | Proposed |
| New customer count | Show customers first registered in the selected local period without implying sales activity. | `customers.overview.new_customer_count` | Customers / Overview | Customers | Authorized branch customer registration dates to count. | Proposed |
| Regular customer count | Show repeat visitors using a clearly displayed configurable branch-local threshold. | `customers.overview.regular_customer_count` | Customers / Overview | Customers; Reports & Analytics | Current-branch completed-sale references to unique customer frequency projection. | Proposed |
| Inactive customer count | Count customers with no eligible current-branch activity over the approved inactivity interval. | `customers.overview.inactive_customer_count` | Customers / Overview | Customers; Communication & Engagement | Local last-activity dates and approved inactivity rule to classification. | Proposed |
| Repeat customer rate | Display customer repeat percentage with a documented denominator and no global comparison. | `customers.overview.repeat_customer_rate` | Customers / Overview | Customers; Reports & Analytics | Local qualified customer visits to distinct-customer calculation; advanced period analysis stays in Reports. | Proposed |
| Birthday reminders | Show upcoming birthdays only when date of birth is authorized to display and communication consent is respected. | `customers.overview.birthday_reminders` | Customers / Overview | Customers; Communication & Engagement | Protected customer dates and approved local date calculation to reminder card. | Proposed |
| Recent customer activity | Display recent registered or visited customers as safe summaries; never recreate invoice posting. | `customers.overview.recent_customer_activity` | Customers / Overview | Customers; Sales & Billing | Directory updates and Sales-owned posted sale references to customer summary. | Proposed |
| Relationship attention queue | Group unresolved feedback, inactive customers and eligible follow-ups without performing a credit collection. | `customers.overview.relationship_attention_queue` | Customers / Overview | Customers; Feedback & Insights; Credit & Dues | Local customer-owned follow-ups plus Credit-owned due references to gated action links. | Proposed |
| Customer search shortcut | Open permitted directory search using the shared customer lookup, preserving the active branch. | `customers.overview.customer_search_shortcut` | Customers / Overview | Customers; Sales & Billing | Overview action to Customers / Customer Directory with locally bound identity. | Proposed |
| Permission-aware quick actions | Render only authorized Add Customer, Groups, Loyalty, Feedback and linked Credit actions. | `customers.overview.permission_aware_quick_actions` | Customers / Overview | Customers; Administration | Effective module, submodule, function, role, plan and device policy to filtered shortcuts. | Proposed |

### 2. Customer Directory

**Purpose:** Own customer master identity and current-branch relationship profile; serve other modules without owning their transactions.  
**Display items:** Searchable customer list, profile details, phone, name, date of birth, language, tax fields, addresses, consent, tags, active status, local histories and import link.  
**Visibility key:** `customers.customer_directory` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Directory landing | Open the directory with current-branch rows and empty, loading and denied states. | `customers.customer_directory.directory_landing` | Customers / Customer Directory | Customers; Sales & Billing; Orders & Tables | Activated local customer identities to list. | Proposed |
| Customer directory list | Show only profiles eligible for the active branch, with minimal role-appropriate columns. | `customers.customer_directory.customer_directory_list` | Customers / Customer Directory | Customers; Sales & Billing | Local customer master to scoped paginated list. | Proposed |
| Name and phone search | Search by customer name, normalized phone or locally approved customer reference; avoid full-dataset network search. | `customers.customer_directory.name_and_phone_search` | Customers / Customer Directory | Customers; Sales & Billing; Orders & Tables | Entered query to branch-local index-backed identity lookup. | Proposed |
| Instant phone identification | Resolve an entered customer phone to permitted existing profiles and require choice for ambiguity. | `customers.customer_directory.instant_phone_identification` | Customers / Customer Directory | Customers; Sales & Billing | Normalized phone to branch-permitted candidate profiles; no automatic cross-branch match. | Proposed |
| Customer profile view | Show authorized identity, addresses, preferences and safe relationship summary. | `customers.customer_directory.customer_profile_view` | Customers / Customer Directory | Customers; Sales & Billing | Directory selection to branch-scoped master details and permitted linked summaries. | Proposed |
| Add customer | Create a branch-associated customer only after phone/identity, consent and permission validation. | `customers.customer_directory.add_customer` | Customers / Customer Directory | Customers; Sales & Billing; Orders & Tables | Validated draft to local SQLite transaction to sync capture. | Proposed |
| Edit customer | Update permitted current-branch customer fields with audit attribution and stale-record protection. | `customers.customer_directory.edit_customer` | Customers / Customer Directory | Customers; Administration | Local profile plus authorized changes to one durable local update. | Proposed |
| Phone validation | Validate country code and allowed phone formats; avoid assuming every customer has a WhatsApp account. | `customers.customer_directory.phone_validation` | Customers / Customer Directory | Customers; Administration / Data Management | Entered phone to normalized comparable identity; UI rules must reconcile with existing import validator. | Proposed |
| Duplicate customer warning | Warn about eligible same-branch duplicate matches before creating a profile; never silently merge unrelated people. | `customers.customer_directory.duplicate_customer_warning` | Customers / Customer Directory | Customers; Administration / Data Management | Current-branch identity candidates to review and explicit customer selection. | Proposed |
| Customer category badge | Display retail/wholesale/regular labels from Customer Groups, not from a competing classification engine. | `customers.customer_directory.customer_category_badge` | Customers / Customer Directory | Customers; Customer Groups; Sales & Billing | Customer-owned group assignments to profile badges. | Proposed |
| Date of birth and special dates | Store only consented birthday or optional special dates; allow unknown date and minimize exposure. | `customers.customer_directory.date_of_birth_and_special_dates` | Customers / Customer Directory | Customers; Communication & Engagement | Protected optional dates to current-branch profile and reminder projection. | Proposed |
| Addresses and preferred address | Maintain permitted local billing/contact/delivery addresses and an explicit default without creating an order. | `customers.customer_directory.addresses_and_preferred_address` | Customers / Customer Directory | Customers; Orders & Tables; Sales & Billing | Authorized address edits to customer profile; sales/orders copy a selected snapshot when needed. | Proposed |
| Tax identity | Maintain optional customer GST/tax identifier and only share necessary fields with Sales-owned invoices. | `customers.customer_directory.tax_identity` | Customers / Customer Directory | Customers; Sales & Billing | Validated customer tax identity to billing customer selection. | Proposed |
| Preferred language | Keep an optional communication language per customer for consented templates. | `customers.customer_directory.preferred_language` | Customers / Customer Directory | Customers; Communication & Engagement | Customer preference to local template renderer. | Proposed |
| Customer preferences | Record non-sensitive product/service preferences used to assist the next local sale or order. | `customers.customer_directory.customer_preferences` | Customers / Customer Directory | Customers; Orders & Tables; Feedback & Insights | Customer-owned preferences to read-only reference in consumers. | Proposed |
| Consent status indicator | Show opt-in/opt-out and last locally recorded consent decision without sending a message. | `customers.customer_directory.consent_status_indicator` | Customers / Customer Directory | Customers; Communication & Engagement | Customer communication permission to profile badge and campaign eligibility. | Proposed |
| Internal notes | Store restricted staff notes with access controls and audit; do not expose them on receipts or customer shares. | `customers.customer_directory.internal_notes` | Customers / Customer Directory | Customers; Administration / Access & Security | Authorized staff input to protected current-branch notes. | Proposed |
| Deactivate or reactivate profile | Soft-disable or re-enable the relationship without deleting historical bills, payments or returns. | `customers.customer_directory.deactivate_or_reactivate_profile` | Customers / Customer Directory | Customers; Sales & Billing | Manager-approved status change to local customer master and consumer visibility. | Proposed |
| Purchase history link | Open Sales-owned posted invoice history filtered to selected current-branch customer; no duplicate invoice engine. | `sales.history.customer_purchase_history` | Sales & Billing / History | Customers / Customer Directory | Selected customer and active branch to Sales-owned read-only invoice list. | Future |
| Order history link | Open Orders-owned history and preferences for the selected customer in this branch. | `orders.history.customer_order_history` | Orders & Tables / History | Customers / Customer Directory | Selected customer to Orders-owned current-branch order summary. | Future |
| Return and refund history link | Open Returns-owned customer return/refund status without initiating duplicate settlements. | `returns.history.customer_return_history` | Returns & Refunds / History | Customers / Customer Directory | Selected customer to Returns-owned current-branch references. | Future |
| Admin customer import handoff | Reuse the existing local Customers CSV/XLSX importer; a Customer screen must not fork parsing or commits. | `admin.data_management.confirm_local_import` | Administration / Data Management | Customers / Customer Directory; Administration | Customer import request to DataImportPage / DataImportService / locally verified Owner or Manager transaction. | Implemented |
| Admin duplicate import check | Reuse the implemented importer matching by customer phone; broader cross-branch collision policy still needs review. | `admin.data_management.duplicate_record_check` | Administration / Data Management | Customers / Customer Directory; Administration | Admin-import preview to existing local record matcher, then safe upsert. | Implemented |
| Reviewed profile merge | Allow authorized reviewed duplicate consolidation only after dependent invoice, consent and loyalty references are protected. | `customers.customer_directory.reviewed_profile_merge` | Customers / Customer Directory | Customers; Administration | Manual collision review to non-destructive, audited merge workflow. | Future |
| QR customer self-registration | Accept a customer-provided QR entry request without automatically trusting external profile claims or sharing other-branch data. | `customers.customer_directory.qr_customer_self_registration` | Customers / Customer Directory | Customers; Communication & Engagement | Opt-in customer registration intent to validated local draft through approved onboarding flow. | Future |

### 3. Customer Groups

**Purpose:** Own customer relationship group definitions, segmentation and assignments, not sale pricing or discount calculation.  
**Display items:** VIP, Regular, Retail, Wholesale, branch-defined groups, membership labels, assignment controls, safe filters, eligible counts.  
**Visibility key:** `customers.customer_groups` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Groups landing | Show local current-branch group list with counts and permission-aware create options. | `customers.customer_groups.groups_landing` | Customers / Customer Groups | Customers; Customer Directory | Group definitions and eligible customer assignments to group overview. | Proposed |
| Create group | Create a unique branch-local business label with an approved purpose and visibility. | `customers.customer_groups.create_group` | Customers / Customer Groups | Customers | Validated group name to local grouping metadata. | Proposed |
| Edit group | Change group label/description without mutating past sale prices or invoice snapshots. | `customers.customer_groups.edit_group` | Customers / Customer Groups | Customers | Authorized label update to future grouping display. | Proposed |
| Archive group | Hide obsolete group from new assignment while preserving history and references. | `customers.customer_groups.archive_group` | Customers / Customer Groups | Customers; Sales & Billing | Group status transition to selectable-list filtering. | Proposed |
| Assign group | Attach one or more eligible current-branch customers to an approved group. | `customers.customer_groups.assign_group` | Customers / Customer Groups | Customers; Sales & Billing | Scoped customer selection and group ID to local assignment. | Proposed |
| Remove group assignment | Remove a relationship label without altering invoices, rewards or dues. | `customers.customer_groups.remove_group_assignment` | Customers / Customer Groups | Customers | Selected customer membership to local assignment removal. | Proposed |
| VIP group label | Maintain a business-defined VIP group; do not grant security roles or automatic discounts. | `customers.customer_groups.vip_group_label` | Customers / Customer Groups | Customers; Loyalty & Rewards | Approved group membership to Customer Directory badge and loyalty eligibility. | Proposed |
| Retail and wholesale classification | Assign non-exclusive retail/wholesale tags; pricing rules remain Sales-owned. | `customers.customer_groups.retail_and_wholesale_classification` | Customers / Customer Groups | Customers; Sales & Billing | Group assignment to optional billing context, never implicit price override. | Proposed |
| Group search and filters | Filter branch customers by groups without disclosing invisible customer records. | `customers.customer_groups.group_search_and_filters` | Customers / Customer Groups | Customers | Current-branch group and role filters to permitted list. | Proposed |
| Group member count | Show accurate distinct-customer membership count within the branch. | `customers.customer_groups.group_member_count` | Customers / Customer Groups | Customers; Overview | Local group assignments to unique membership total. | Proposed |
| Inactive customer segment | Provide a dynamic view based on a documented last-activity interval, without rewriting the master status. | `customers.customer_groups.inactive_customer_segment` | Customers / Customer Groups | Customers; Communication & Engagement | Branch-local activity projection to inactive eligible group view. | Proposed |
| Group-specific notes | Record administrative guidance for a group without placing personal notes in outgoing messages. | `customers.customer_groups.group_specific_notes` | Customers / Customer Groups | Customers; Communication & Engagement | Local group metadata to staff-only display. | Proposed |
| Automated smart segments | Support configurable eligibility filters only after conflicting loyalty, consent and reporting rules are approved. | `customers.customer_groups.automated_smart_segments` | Customers / Customer Groups | Customers; Reports & Analytics | Approved saved segment conditions to branch-local evaluated membership. | Future |

### 4. Loyalty & Rewards

**Purpose:** Own the customer rewards ledger and eligibility, while Sales retains pricing, invoices and transaction posting.  
**Display items:** Points balance, earn/redeem rules, tier badge, eligibility, history, expiry, offers and referral visibility.  
**Visibility key:** `customers.loyalty_rewards` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Loyalty landing | Show branch-scoped reward status and permitted actions, with no server dependency for local decisions. | `customers.loyalty_rewards.loyalty_landing` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Current branch customer and locally captured reward events to summary. | Proposed |
| Loyalty program rules | Maintain versioned branch-local earning and redemption policy subject to plan and role authority. | `customers.loyalty_rewards.loyalty_program_rules` | Customers / Loyalty & Rewards | Customers; Administration | Approved local reward settings to deterministic calculation. | Proposed |
| Reward balance | Calculate available, pending, redeemed and expired points without interpreting points as cash. | `customers.loyalty_rewards.reward_balance` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Current-branch reward events to balance projection. | Proposed |
| Earn points on eligible sale | Grant points once for an eligible posted Sales bill using a unique owner reference. | `customers.loyalty_rewards.earn_points_on_eligible_sale` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Sales-owned accepted invoice reference to validated local reward award and sync queue. | Proposed |
| Reverse points for return or void | Reverse only the portion attributable to an approved Sales reversal or Returns event. | `customers.loyalty_rewards.reverse_points_for_return_or_void` | Customers / Loyalty & Rewards | Customers; Returns & Refunds; Sales & Billing | Owner-issued posted correction reference to idempotent loyalty reversal. | Proposed |
| Redemption eligibility | Check sufficient points, expiry, exclusions, user rights and bill status before offering a reward. | `customers.loyalty_rewards.redemption_eligibility` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Local program rules and customer point balance to allowed redemption quote. | Proposed |
| Redeem points | Reserve/consume approved points once; Sales owns actual invoice total and discount posting. | `customers.loyalty_rewards.redeem_points` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Authorized redemption decision to reward movement plus Sales-owned bill adjustment. | Proposed |
| Loyalty history | List awards, redemptions, reversals and expiry events for this customer and branch. | `customers.loyalty_rewards.loyalty_history` | Customers / Loyalty & Rewards | Customers; Feedback & Insights | Current-branch reward references to local timeline. | Proposed |
| Point expiry notice | Show points approaching their configured expiry and exclude expired balances. | `customers.loyalty_rewards.point_expiry_notice` | Customers / Loyalty & Rewards | Customers; Communication & Engagement | Local reward issue/expiry rules to reminder, subject to communication consent. | Proposed |
| Manual reward correction | Allow restricted, explained correction with immutable audit and a single compensating event. | `customers.loyalty_rewards.manual_reward_correction` | Customers / Loyalty & Rewards | Customers; Administration | Owner/Manager exception to validated adjustment; no silent balance overwrite. | Proposed |
| Membership tier badge | Display a locally defined tier based on explicit reward/relationship rules. | `customers.loyalty_rewards.membership_tier_badge` | Customers / Loyalty & Rewards | Customers; Customer Groups | Current branch reward status to customer profile badge. | Proposed |
| Customer-specific offer eligibility | Determine which configured loyalty offers can be shown; Sales decides applied bill price. | `customers.loyalty_rewards.customer_specific_offer_eligibility` | Customers / Loyalty & Rewards | Customers; Sales & Billing; Communication & Engagement | Customer tier and branch campaign rules to eligible offers. | Proposed |
| Referral reward tracking | Track eligible referral registration and avoid repeated awards for the same approved referral. | `customers.loyalty_rewards.referral_reward_tracking` | Customers / Loyalty & Rewards | Customers; Communication & Engagement | Consented referral identity to verified local referral event and reward award. | Future |
| Loyalty benefit preview | Preview effect of a reward before cashier confirmation; never post payment here. | `customers.loyalty_rewards.loyalty_benefit_preview` | Customers / Loyalty & Rewards | Customers; Sales & Billing | Draft bill context from Sales to non-posting local points/benefit calculation. | Proposed |
| Cross-channel loyalty program | Allow future app/web redemption only with centrally approved identity and safe offline conflict handling. | `customers.loyalty_rewards.cross_channel_loyalty_program` | Customers / Loyalty & Rewards | Future Integration: Booking platform | Local point events and future shared loyalty identity to approved reconciliation. | Future |

### 5. Credit & Dues

**Purpose:** A linked customer-facing view of the separately owned Credit & Dues domain; it must not own receivable, collection or settlement processing.  
**Display items:** Customer current-branch outstanding, credit limit, due-date indicators, local statement links, reminders and guarded handoffs. All credit business keys below are provisional pending the Credit module contract.  
**Visibility key:** `customers.credit_dues` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Credit linked tab | Open a permission-gated navigation surface only when Customer and Credit entitlements both allow it. | `customers.credit_dues.credit_linked_tab` | Customers / Credit & Dues | Customers; Credit & Dues | Local customer identity plus effective credit module/submodule permissions to linked tab. | Proposed |
| Current outstanding balance | Display Credit-owned customer outstanding by verified current-branch customer reference. | `credit.accounts.customer_outstanding` | Credit & Dues / Accounts | Customers / Credit & Dues; Dashboard | Credit-owned current-branch ledger to read-only balance. | Future |
| Credit limit view | Display Credit-approved customer credit limit and availability; Customer cannot change the limit. | `credit.accounts.customer_credit_limit` | Credit & Dues / Accounts | Customers / Credit & Dues; Sales & Billing | Credit-owned approved limit to read-only customer badge. | Future |
| Due date and ageing | Show approved due dates and overdue buckets from Credit; no independent ageing engine. | `credit.accounts.customer_due_ageing` | Credit & Dues / Accounts | Customers / Credit & Dues; Reports & Analytics | Credit-owned due schedule to local read-only ageing display. | Future |
| Customer credit statement | Open Credit-owned itemized statement with branch-scoped invoice and settlement references. | `credit.accounts.customer_statement` | Credit & Dues / Accounts | Customers / Credit & Dues | Customer ID and active branch to Credit-owned statement. | Future |
| Credit invoice source | Follow the Sales-owned credit bill to its accepted invoice without editing billing in Customers. | `sales.billing.create_credit_bill` | Sales & Billing / Billing | Customers / Credit & Dues; Credit & Dues | Sales-approved invoice reference to Credit receivable creation. | Future |
| Collection entry | Navigate to Credit-owned debt collection, with Cash Handling responsible for payment recording. | `credit.collections.record_customer_collection` | Credit & Dues / Collections | Customers / Credit & Dues; Cash Handling | Credit collection intent to Cash-owned confirmed payment and Credit ledger allocation. | Future |
| Customer payment allocation | Display allocation and settlement result owned by Credit, not a Customer-written balance. | `credit.collections.allocate_customer_payment` | Credit & Dues / Collections | Customers / Credit & Dues; Cash Handling | Confirmed Cash reference to Credit-owned due allocation. | Future |
| Due reminder action | Use Credit-owned overdue reason, with Customer consent and communication policy checked before sharing. | `credit.follow_up.customer_due_reminder` | Credit & Dues / Follow-up | Customers / Credit & Dues; Communication & Engagement | Credit follow-up eligibility plus consent to user-initiated message handoff. | Future |
| Credit restriction badge | Display Credit-owned hold/release status at customer selection; no second limit engine. | `credit.accounts.customer_credit_status` | Credit & Dues / Accounts | Customers / Credit & Dues; Sales & Billing | Local Credit policy to warning badge and permitted Sales action. | Future |
| Limit change request | Hand off a manager-authorized credit limit change to Credit's approval workflow. | `credit.accounts.credit_limit_change_request` | Credit & Dues / Accounts | Customers / Credit & Dues | Customer request and local permission to Credit-reviewed limit decision. | Future |
| Credit settlement and write-off | Use Credit-owned authorized close/write-off or dispute workflow; never call a generic Customer edit. | `credit.collections.settle_customer_due` | Credit & Dues / Collections | Customers / Credit & Dues; Cash Handling; Reports | Credit-approved settlement to Cash confirmed posting and ledger status. | Future |
| Credit dispute handoff | Refer contested amounts to Credit without modifying posted Sales or Returns transactions. | `credit.follow_up.dispute_customer_due` | Credit & Dues / Follow-up | Customers / Credit & Dues; Feedback & Insights | Customer complaint reference to Credit-owned dispute state. | Future |
| Credit note or refund reference | View Returns-owned adjustment only after Returns accepts it; Credit reflects the resulting due. | `returns.refunds.customer_credit_adjustment` | Returns & Refunds / Refunds | Customers / Credit & Dues; Credit & Dues | Returns-approved adjustment to Credit-owned outstanding recalculation. | Future |

### 6. Communication & Engagement

**Purpose:** Own customer consent and relationship communications; invoice generation remains in Sales and due-collection messaging remains in Credit.  
**Display items:** Contact consent, channel/language preferences, greetings, template previews, manual WhatsApp/SMS share, opt-outs and message history.  
**Visibility key:** `customers.communication_engagement` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Communications landing | Show consent-gated permitted actions, upcoming greetings and local message history. | `customers.communication_engagement.communications_landing` | Customers / Communication & Engagement | Customers; Overview | Current-branch customer profile, dates and consent to eligibility dashboard. | Proposed |
| Record communication consent | Record customer choice, channel, purpose, date and actor without inferring consent from a phone number. | `customers.communication_engagement.record_communication_consent` | Customers / Communication & Engagement | Customers; Customer Directory | Explicit customer opt-in to protected local permission state. | Proposed |
| Withdraw consent | Immediately exclude opted-out customers from promotional actions and preserve an auditable change reason. | `customers.communication_engagement.withdraw_consent` | Customers / Communication & Engagement | Customers; Customer Directory; Loyalty & Rewards | Customer opt-out to local eligibility recalculation and queued-message cancellation rules. | Proposed |
| Channel preferences | Store permitted WhatsApp, SMS or manual-contact preference without asserting delivery capability. | `customers.communication_engagement.channel_preferences` | Customers / Communication & Engagement | Customers; Feedback & Insights | Customer choice to local rendering and eligibility. | Proposed |
| Greeting template management | Maintain reusable editable, branch-approved templates with safe variable substitution. | `customers.communication_engagement.greeting_template_management` | Customers / Communication & Engagement | Customers; Administration | Local approved template text and allowed customer fields to preview. | Proposed |
| Birthday greeting | Prepare an optional greeting only when the local date and permission support it. | `customers.communication_engagement.birthday_greeting` | Customers / Communication & Engagement | Customers; Overview | Consent and birthday data to device-share draft; no automatic send. | Proposed |
| Festival greeting | Prepare a region-appropriate festival greeting for eligible opted-in customers. | `customers.communication_engagement.festival_greeting` | Customers / Communication & Engagement | Customers | Approved local occasion/calendar and consent to rendered draft. | Proposed |
| Offer announcement | Prepare a message for an eligible Customer Group without creating a second discount engine. | `customers.communication_engagement.offer_announcement` | Customers / Communication & Engagement | Customers; Customer Groups; Loyalty & Rewards | Local group membership and loyalty offer eligibility to manual share draft. | Proposed |
| Preview before send | Show exactly the content and recipient before invoking a device sharing intent. | `customers.communication_engagement.preview_before_send` | Customers / Communication & Engagement | Customers; Sales & Billing | Locally rendered template to confirmation screen; no network sending by business service. | Proposed |
| Manual WhatsApp sharing | Open user-selected WhatsApp share destination for a consented draft; do not scrape notifications or send silently. | `customers.communication_engagement.manual_whatsapp_sharing` | Customers / Communication & Engagement | Customers; Sales & Billing | Approved text to OS share interface, with user-controlled external send. | Proposed |
| Manual SMS sharing | Prepare an SMS draft for user review if an approved local platform integration is available. | `customers.communication_engagement.manual_sms_sharing` | Customers / Communication & Engagement | Customers | Rendered text and recipient to device composer; no automatic paid gateway usage. | Proposed |
| Communication interaction history | Log local intent, type, actor and result available to the POS; do not falsely mark unverified delivery as delivered. | `customers.communication_engagement.communication_interaction_history` | Customers / Communication & Engagement | Customers; Feedback & Insights | Approved share action and callback to local interaction audit. | Proposed |
| Do-not-contact override | Apply an unambiguous contact suppression state across all promotional message entry points. | `customers.communication_engagement.do_not_contact_override` | Customers / Communication & Engagement | Customers; Administration / Access & Security | Customer suppression decision to gated template actions. | Proposed |
| Invoice WhatsApp text handoff | Reuse Sales-owned invoice rendering and sharing instead of maintaining a Customer invoice template. | `sales.billing.share_invoice_text` | Sales & Billing / Billing | Customers / Communication & Engagement; Sales | Selected posted invoice to Sales-owned formatted content and user share intent. | Future |
| Credit due-message handoff | Request a Credit-owned reminder and verify Customer-owned consent before a manual share. | `credit.follow_up.customer_due_reminder` | Credit & Dues / Follow-up | Customers / Communication & Engagement; Credit | Credit outstanding reference and customer consent to guarded draft. | Future |
| Scheduled campaign automation | Plan repeat promotions only after explicit privacy, approval, opt-out and scheduling design is accepted. | `customers.communication_engagement.scheduled_campaign_automation` | Customers / Communication & Engagement | Future Integration: Messaging delivery | Approved local queued campaign intent to future vetted delivery transport. | Future |
| Message delivery status | Show trustworthy delivered/failed states only if a supported platform returns verifiable receipts. | `customers.communication_engagement.message_delivery_status` | Customers / Communication & Engagement | Future Integration: SMS/WhatsApp provider | Provider acknowledgements to local event status, not inferred from share launch. | Future |

### 7. Feedback & Insights

**Purpose:** Own relationship feedback, complaint follow-up and lightweight current-branch retention indicators; defer advanced analysis to Reports.  
**Display items:** Feedback ratings/notes, issue categories, complaint workflow, preference history, visit-frequency snapshot, retention flags and reports links.  
**Visibility key:** `customers.feedback_insights` (**Proposed**; 0 hides tab, all entry points and actions; 1 still requires local owner-function authorization).  
**Customer page implementation:** Not implemented in the inspected `customers/` folder. Cross-owned Implemented rows describe verified shared services only.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Feedback landing | Show permitted feedback, open issues, lightweight indicators and quick capture actions. | `customers.feedback_insights.feedback_landing` | Customers / Feedback & Insights | Customers; Overview | Local feedback and current-branch activity to read-only cards. | Proposed |
| Record customer feedback | Attach staff-recorded customer comments to the verified profile with date, source and consent. | `customers.feedback_insights.record_customer_feedback` | Customers / Feedback & Insights | Customers; Orders & Tables; Sales & Billing | Local customer identity and permitted feedback input to current-branch record. | Proposed |
| Customer satisfaction rating | Capture optional rating with a disclosed scale; avoid representing it as a public Google rating. | `customers.feedback_insights.customer_satisfaction_rating` | Customers / Feedback & Insights | Customers; Reports & Analytics | Branch-local rated interaction to customer feedback record. | Proposed |
| Feedback history | Display permitted feedback chronologically with author and issue status. | `customers.feedback_insights.feedback_history` | Customers / Feedback & Insights | Customers | Current-branch feedback history to privacy-filtered list. | Proposed |
| Create complaint | Register complaint reference, category and affected local sale/order when available. | `customers.feedback_insights.create_complaint` | Customers / Feedback & Insights | Customers; Sales & Billing; Orders & Tables | Customer-submitted issue to local case linked by valid owner references. | Proposed |
| Complaint assignment | Assign an issue to an eligible local staff role without changing employee security configuration. | `customers.feedback_insights.complaint_assignment` | Customers / Feedback & Insights | Customers; Employees | Unresolved case and current-branch staff roster to responsible person. | Proposed |
| Complaint status tracking | Move issue through defined open, in-progress and resolved steps with audit attribution. | `customers.feedback_insights.complaint_status_tracking` | Customers / Feedback & Insights | Customers; Overview | Case workflow event to current-branch status and attention queue. | Proposed |
| Complaint resolution notes | Record reason, outcome and customer confirmation; refund action must delegate to Returns. | `customers.feedback_insights.complaint_resolution_notes` | Customers / Feedback & Insights | Customers; Returns & Refunds | Authorized case resolution to local note and optional Returns-owned link. | Proposed |
| Escalation request | Flag sensitive or unresolved cases for Manager/Owner review with no cross-branch reassignment. | `customers.feedback_insights.escalation_request` | Customers / Feedback & Insights | Customers; Administration | Local escalation reason and role policy to review queue. | Proposed |
| Preferred products and interests | Display permitted relationship preferences from Customer Directory instead of creating a parallel profile. | `customers.feedback_insights.preferred_products_and_interests` | Customers / Feedback & Insights | Customers; Customer Directory; Orders | Existing customer preference to feedback-assisted context. | Proposed |
| Customer visit frequency | Show the selected customer's count of qualified current-branch visits; exclude voided activity. | `customers.feedback_insights.customer_visit_frequency` | Customers / Feedback & Insights | Customers; Sales & Billing | Sales-owned posted activity references to lightweight local frequency metric. | Proposed |
| Recent purchase indicator | Show last eligible current-branch purchase timestamp and recency band. | `customers.feedback_insights.recent_purchase_indicator` | Customers / Feedback & Insights | Customers; Communication & Engagement | Sales-owned posted bill dates to profile recency label. | Proposed |
| Repeat purchase indicator | Show one local repeat flag using the approved Overview frequency definition. | `customers.feedback_insights.repeat_purchase_indicator` | Customers / Feedback & Insights | Customers; Overview; Reports & Analytics | Current-branch qualified purchase references to boolean repeat indicator. | Proposed |
| Customer retention summary | Provide a small local customer-retention view without replacing Reports' detailed cohort analysis. | `customers.feedback_insights.customer_retention_summary` | Customers / Feedback & Insights | Customers; Reports & Analytics | Current-branch repeat and inactivity projections to overview summary. | Proposed |
| Complaint follow-up reminder | Prompt a staff member to check outstanding local service issues, not unpaid invoices. | `customers.feedback_insights.complaint_follow_up_reminder` | Customers / Feedback & Insights | Customers; Communication & Engagement | Open case and follow-up date to consent-aware staff task. | Proposed |
| Advanced customer analytics | Open Reports-owned cohorts, revenue segments and retention trends only when its feature is authorized. | `reports.customers.customer_retention_analysis` | Reports & Analytics / Customers | Customers / Feedback & Insights; Reports | Current branch customer references to Reports-owned metrics and export. | Future |
| Customer data minimization review | Support future retention/erasure request processing without deleting auditable financial documents. | `customers.feedback_insights.customer_data_minimization_review` | Customers / Feedback & Insights | Customers; Administration / Access & Security | Approved privacy request to controlled retention review and owner-specific archival. | Future |

## C. Cross-Module Dependency Matrix

The following 27 rows document distinct owner/consumer interactions. **Provisional owner keys** (especially `credit.*`, `cash.*`, `reports.*`, `orders.*`, `returns.*`, and some Sales functions) must be reconciled with the owner's approved feature catalog before implementation; do not create duplicate keys under `customers.*`.

| Canonical function key | Function owner | Consumers / cross-module links | Expected interaction |
| --- | --- | --- | --- |
| `customers.customer_directory.create_customer` | Customers / Customer Directory | Sales & Billing; Orders & Tables; Administration | Owner creates a branch-scoped profile locally; consumers select it, not recreate it. |
| `customers.customer_directory.instant_phone_identification` | Customers / Customer Directory | Sales & Billing; Orders & Tables | Provide scoped, normalized identity lookup to bill/order customer picker. |
| `customers.customer_directory.tax_identity` | Customers / Customer Directory | Sales & Billing | Expose only approved GST data to the Sales-owned invoice. |
| `customers.customer_directory.addresses_and_preferred_address` | Customers / Customer Directory | Orders & Tables; Sales & Billing | Provide permitted address snapshot; Orders owns fulfillment. |
| `customers.customer_groups.retail_and_wholesale_classification` | Customers / Customer Groups | Sales & Billing | Supply group label; Sales alone owns effective price/discount calculation. |
| `customers.loyalty_rewards.earn_points_on_eligible_sale` | Customers / Loyalty & Rewards | Sales & Billing; Returns & Refunds | Award once from posted Sales reference; reverse on approved return/void. |
| `customers.loyalty_rewards.redeem_points` | Customers / Loyalty & Rewards | Sales & Billing | Validate and consume points; Sales posts billing impact. |
| `customers.loyalty_rewards.customer_specific_offer_eligibility` | Customers / Loyalty & Rewards | Sales & Billing; Communication & Engagement | Offer eligibility used without duplicating invoice discount posting. |
| `customers.communication_engagement.record_communication_consent` | Customers / Communication & Engagement | Customer Directory; Credit; Sales & Billing | Evaluate purpose/channel consent before any customer-facing message. |
| `customers.communication_engagement.manual_whatsapp_sharing` | Customers / Communication & Engagement | Sales & Billing; Feedback & Insights | Prepare customer relationship text for explicit device-side share. |
| `customers.feedback_insights.create_complaint` | Customers / Feedback & Insights | Orders & Tables; Returns & Refunds | Record issue; related order/return owner performs its own action. |
| `customers.feedback_insights.customer_visit_frequency` | Customers / Feedback & Insights | Sales & Billing; Reports & Analytics | Read posted local Sales references; Reports owns detailed analysis. |
| `admin.data_management.confirm_local_import` | Administration / Data Management | Customers / Customer Directory; Suppliers; Employees | Existing import handles verified local CSV/XLSX preview and commit. |
| `admin.data_management.duplicate_record_check` | Administration / Data Management | Customers / Customer Directory | Reuse importer identity matching while resolving branch-scope conflict. |
| `sales.history.customer_purchase_history` | Sales & Billing / History | Customers / Customer Directory; Reports | Read branch-limited invoice history via Sales owner, not Customer engine. |
| `orders.history.customer_order_history` | Orders & Tables / History | Customers / Customer Directory; Feedback & Insights | Read customer-linked local orders under Orders ownership. |
| `returns.history.customer_return_history` | Returns & Refunds / History | Customers / Customer Directory; Credit | Read return status and posted adjustment; Returns retains lifecycle ownership. |
| `sales.billing.create_credit_bill` | Sales & Billing / Billing | Credit & Dues; Customers / Credit & Dues | Sales posts credit bill and passes receivable reference to Credit. |
| `credit.accounts.customer_outstanding` | Credit & Dues / Accounts | Customers / Credit & Dues; Dashboard | Credit supplies current-branch outstanding balance; Customers displays only. |
| `credit.collections.record_customer_collection` | Credit & Dues / Collections | Customers / Credit & Dues; Cash Handling | Credit owns collection allocation; Cash owns confirmed payment posting. |
| `credit.follow_up.customer_due_reminder` | Credit & Dues / Follow-up | Customers / Credit & Dues; Communication & Engagement | Credit owns due reason; Customer consent gates share. |
| `returns.refunds.customer_credit_adjustment` | Returns & Refunds / Refunds | Credit & Dues; Customers / Credit & Dues | Accepted return/refund adjustment contributes to Credit balance recalculation. |
| `sales.billing.share_invoice_text` | Sales & Billing / Billing | Customers / Communication & Engagement | Use Sales-generated WhatsApp invoice text; do not create second invoice formatter. |
| `reports.customers.customer_retention_analysis` | Reports & Analytics / Customers | Customers / Feedback & Insights; Dashboard | Reports owns deep retention/cohort breakdown and export. |
| `branches.overview.current_branch_identity` | Branches / Overview | Customers; all modules | Use active branch identity from locally verified activation; never a branch switcher. |
| `admin.access_security.access_denied_feedback` | Administration / Access & Security | Customers; all modules | Central access denial or plan upgrade feedback for disallowed direct invocation. |
| `employees.staff_directory.assignment_role_badge` | Employees / Staff Directory | Customers / Feedback & Insights | Read authorized current-branch staff assignment for complaint responsibility. |

### Shared future integration boundaries

- **Credit & Dues:** The separate Credit domain owns receivables, due dates, credit limit and allocation; a Customers credit-linked tab is a read-only consumer and gated navigation entry. Credit can be visible in the activated local module catalog even before a dedicated Credit Flutter page is approved.
- **Sales & Billing / Cash Handling:** Sales commits the sales invoice or credit bill; Cash commits genuine collections and reconciliations. Loyalty consumes posted references but never re-implements either transaction.
- **Returns & Refunds / Inventory & Stock:** Returns owns customer return decisions and payment adjustment; Inventory owns stock movements. Loyalty corrects only points corresponding to an authorized event.
- **Orders & Tables / Branches / Employees:** Orders uses current-branch customer details; Branches supplies only the activated branch context; Employees supplies current-branch staff identity for complaint assignment. No branch switcher or cross-branch aggregation is permitted in this POS.
- **Reports & Analytics / Dashboard:** Customers offers lightweight relationship cards. Advanced cohort, export, period comparison and report definitions belong to Reports; general branch KPIs belong to Dashboard.
- **Administration / SystemSync / SyncEngine:** Administration retains existing Customers bulk import and access settings. SystemSync distributes effective modules/features/plan/roster; SyncEngine transports permitted local changes. No new server endpoint or direct hosted-database customer processing is approved.
- **Future customer booking / online channels:** Self-registration, booking-service customer identity, web loyalty and automated messaging require a separately approved identity, consent, device and offline reconciliation design.

## D. Functional Acceptance Criteria (for a later separately approved implementation)

1. All seven proposed tabs render only after explicit implementation approval and only when the effective Customer module and relevant local feature/role/plan/device entitlements permit them; hidden commands are also rejected on direct call.
2. Every Customer list, profile, lookup, metric, reward, note, history and communication uses only the activated authorized branch, including when supplied an arbitrary foreign ID or imported/QR value.
3. On Android and Windows, a valid local Customer operation succeeds without internet once the device is activated and authorized; later sync retries do not create duplicates or change another branch.
4. Customers displays no fake invoices, credit balances, refund approvals, cash collections or deep analytics. Every linked action invokes one verified owner function and original canonical key.
5. Existing Administration customer import remains the only batch import execution engine; a Customers screen can deep-link to it but must not fork its validation, role gate, quota or transaction logic.
6. Disabling any module, submodule or function hides every corresponding chart, button, menu, quick action and navigation path; a stale route or direct service invocation is denied safely with a role/plan-specific explanation.
7. Customer phone duplicates must be reviewed without leaking or mutating another branch's profile. Conflicting tenant-wide import behavior is resolved before claiming the requirement is satisfied.
8. Loyalty awards/redemptions/reversals are durable, uniquely referenced and balance-consistent across voids, returns, retries and later sync. Purchase and settlement ownership stays with Sales/Cash/Returns/Credit.
9. Outgoing greetings, offers and reminders require appropriate consent, allow opt-out, show a reviewable text draft, and never claim delivery without a verified receipt.
10. Shared navigation keeps Overview fixed first; active swiped tab remains visible in the strip, long labels do not clip, and five-second idle hide/user-scroll reveal uses the existing UI Kit behavior.
11. Access-protected birthdates, phone numbers, notes, tax details and complaint history are minimized, masked and audited according to finalized role rules.
12. Functional tests, privacy checks, device UI checks and branch-isolation tests must be performed separately when Customer code is authorized; this Markdown change alone does not satisfy them.

## E. Open Decisions / Conflicts / Needs Verification

| ID | Unresolved decision or reference | Status |
| --- | --- | --- |
| NV-01 | Customer `customers.*` function keys and submodule identifiers are proposed. The current effective `app_features` catalog may not contain them; verify the actual catalog and naming rules before implementation. | Needs Verification |
| NV-02 | Credit & Dues is a separately managed Hosting feature group and is not one of the 15 committed direct feature folders. Its proposed `credit.*` submodules and function keys are not yet an approved implementation contract. | Needs Verification |
| NV-03 | Current module JSON identifies `customers`; Hosting feature group labels may be `Customer`. Verify the effective canonical namespace and preserve existing legacy module-key compatibility. | Needs Verification |
| NV-04 | `DataImportService` currently matches imported customer phone numbers at tenant scope, while the latest POS requirement forbids cross-branch operational data. Define collision/duplicate handling without showing, editing or importing another branch's customer record. | Needs Verification |
| NV-05 | `SalesService.customers()` accepts branch-unassigned shared profiles. Verify whether identity-only reuse is permitted; never expose the other branch's purchases, credit, loyalty, notes or transactions. | Needs Verification |
| NV-06 | No Customer screen, Customer-owned service, seven-tab binding or persisted Customers tab order exists in the inspected target folder. Documented UI remains a proposal. | Needs Verification |
| NV-07 | Customers profile field scope (DOB, GST, multiple addresses, custom fields, consent and notes), redaction policy, and minimum personal data retention are pending user approval. | Needs Verification |
| NV-08 | Customer Directory create/edit role matrix, manual merge permission, inactivity archive and change auditing need a finalized access policy. | Needs Verification |
| NV-09 | Group eligibility thresholds for VIP, regular, inactive and wholesale, and whether pricing is influenced by groups, must be agreed with Sales ownership. | Needs Verification |
| NV-10 | Reward earn/redeem ratio, points expiry, bill/return reversal behavior, caps, plan entitlement and offline conflict resolution require approval. | Needs Verification |
| NV-11 | WhatsApp/SMS provider policy, exact customer consent method, approved templates, language handling and delivery receipts are not verified. | Needs Verification |
| NV-12 | Customer QR registration and cross-channel loyalty are future integration concepts; no approved customer self-service onboarding contract was found. | Needs Verification |
| NV-13 | Credit account, follow-up and collections feature keys in this document are illustrative owner-scoped proposals, not proof of a Credit implementation or permission catalog. | Needs Verification |
| NV-14 | Sales, Orders, Returns, Cash, Reports and Credit full Functional Expectation documents were not all present on this branch; provisional cross-owned keys require owner-module reconciliation. | Needs Verification |
| NV-15 | Exact historical transcripts and links for all 15 other module conversations were not available; their high-level decisions were cross-checked against available project context and committed module documents. | Needs Verification |
| NV-16 | Customer analytics definitions (eligible visit, new/regular/inactive, repeat-rate denominator, reporting interval, complaint SLA) require business sign-off. | Needs Verification |
| NV-17 | No Flutter analyzer, unit tests, Android device test, Windows app test or real device-feature activation was run for this documentation-only update. | Needs Verification |

### Ownership resolution notes

- **Credit naming conflict:** The initial Customers conversation listed `Credit & Dues` as one of seven Customer tabs, while subsequent module design gives Credit an independent owner and feature group. This document retains the seventh-tab count and wording by making `customers.credit_dues` a permission-gated link/presentation surface, without assigning credit business logic to Customers.
- **Legacy ID versus feature label:** `Customers.json` uses `customers`. The separate Administration documentation uses the proposed `admin.*` namespace even though its module ID is `administration`. Customer keys use the *verified current module ID* `customers.*` for consistency; actual Hosting feature-code mapping must be checked before registration.
- **Cross-branch profile conflict:** An earlier profile-sharing concept cannot override the later explicit single-active-branch POS rule. No cross-branch sales, loyalty, credit, communication, reports or identity lookup is authorized merely because customers belong to the same tenant.
- **Module inventory:** The existing feature folder set contains 15 direct business modules, but the latest hosted feature-group design can add Credit to local config without creating a new folder. No folder creation is authorized by this document.

## F. Source References

### GitHub source inspected on `v1.0.1`

- `.ai/AGENT_RULES.md` — strict approved-path discipline, direct feature folders, reuse and local-first controls.
- `.ai/PROJECT_CONTEXT.md` — approved branch isolation, 15 direct folder structure, System Sync and unfiltered hosted feature-group registration including the separate Credit group.
- `lib/core/database/Data Inject/Modules/Customers.json` — exact registered local module seed ID `customers`; no Customer submodule metadata present.
- `lib/features/customers/.gitkeep` — existing empty Customer implementation folder, verified before documentation.
- `lib/app.dart`; `lib/core/common/app_data_provider.dart`; `lib/core/database/app_database.dart` — activated module navigation, feature reads and branch context.
- `lib/core/system_sync/system_sync.dart`; `lib/core/common/sync_engine.dart` — configuration distribution versus queued business synchronization.
- `lib/ui_kit/sub_module_navigation.dart` — shared tab swipe, Overview pin, active-tab autoscroll and idle behavior.
- `lib/features/administration/data_import_page.dart`; `lib/features/administration/data_import_service.dart`; `lib/features/administration/data_management_page.dart` — existing Customers dataset bulk-import engine, scope and access controls.
- `lib/features/sales/sales_service.dart`; `lib/features/sales/sales_page.dart` — current local Sales customer picker and posted invoice ownership.
- `lib/features/administration/Functional Expectation.md`; `lib/features/branches/Functional Expectation.md`; `lib/features/employees/Functional Expectation.md` — committed ownership and permission cross-references.
- `lib/features/orders/orders_service.dart`; `lib/features/inventory/inventory_service.dart` — existing owner-module code references; no Customer implementation inferred.

### Conversation decisions cross-referenced

- **Customer Module Development (current conversation, 21 November 2026):** Seven proposed submodules and explicit boundaries between Customer relationship data and Sales, Cash, Orders, Returns, Administration and Reports.
- **Credit & Dues Module Development / module planning (21 November 2026):** Credit as a separate receivable/collection owner rather than a second Customer ledger.
- **Dashboard and Branches discussions (21 November 2026):** strict single-branch POS scope; no all-branches filtering, operational comparison or foreign branch import.
- **Administration; Sales & Billing; Orders & Tables; Inventory & Stock; Employee; Reports & Analytics; Cash Handling; Returns & Refunds; Suppliers and System Sync discussions:** owner-level integration context. The exact complete transcripts/links for all discussions were not available for independent verification.
- **Shared Sub Module Template discussion (21 November 2026):** fixed Overview first, active tab auto-scroll, content-driven hide and five-second idle behavior.
- **Earlier global customer/profile and WhatsApp text invoice discussions:** treated only as background where they do not conflict with later branch isolation and single-owner rules.

## G. Documentation Scope and Counts

- **Submodules:** 7 proposed; **implemented Customers submodules:** 0.
- **Functional table entries:** 112; **distinct canonical keys referenced:** 111; **Customer-owned functions:** 91; **cross-owned function references:** 21.
- **Implemented cross-owned rows:** 2; **Proposed rows:** 83; **Future rows:** 27.
- **Cross-module dependency matrix:** 27 interactions; **unresolved items:** 17.
- **Changes authorized by this task:** create or update only this Markdown document. No source, database, feature configuration, hosting, API, tests or directory modifications.
