# KALLAH POS — Plan Benefits by ChatGPT

**Date:** 26 November 2026  
**Status:** Proposed commercial plan for review; not an implementation or entitlement approval.

## 1. Pricing and limits

All prices are in INR, per branch. Annual pricing offers twelve months of access for the price of ten monthly payments.

| Benefit | Mini | Silver | Gold | Diamond |
| --- | ---: | ---: | ---: | ---: |
| Monthly subscription | ₹149 | ₹349 | ₹599 | ₹999 |
| Annual subscription | ₹1,490 | ₹3,490 | ₹5,990 | ₹9,990 |
| Annual savings | ₹298 | ₹698 | ₹1,198 | ₹1,998 |
| Authorized devices per branch | 1 | 3 | 6 | 12 |
| Hosting/cloud backup retention | 45 days | 3 months | 6 months | 12 months |

Backup retention refers to the proposed hosting backup policy, not a limit on local business history.

## 2. Mini — Essential billing

**Target customers:** Small shops, tea shops and street vendors.

- One device.
- 45-day cloud backup retention.
- Offline billing.
- Product and category management.
- Cash and UPI billing.
- GST and non-GST invoices.
- Receipt printing.
- Basic sales dashboard.
- Daily sales history.
- Local data backup.
- Tamil and English support.

## 3. Silver — Basic business management

**Target customers:** Grocery stores, bakeries and retail shops.

**Everything in Mini, plus:**

- Three devices.
- Three-month cloud backup retention.
- Multi-device synchronization within the authorized branch.
- Complete basic inventory management.
- Manual stock in and stock out.
- Automatic stock deduction when sales are posted.
- Sales returns and stock adjustments.
- Low-stock alerts.
- Barcode scanning and printing.
- Customer and supplier directories.
- Basic customer and supplier credit tracking.
- Basic cash and expense tracking.
- Excel import and export.
- Basic role permissions.
- Sales and inventory reports and an appropriate operational dashboard.

## 4. Gold — Advanced business management

**Target customers:** Supermarkets, restaurants, hardware shops and textile stores.

**Everything in Silver, plus:**

- Six devices.
- Six-month cloud backup retention.
- Advanced inventory management.
- Purchase order management.
- Goods receiving and purchase invoices.
- Supplier price comparison.
- Advanced customer receivable and supplier payable tracking, payment allocation and settlements.
- Customer loyalty and rewards.
- Discounts and quotations.
- Table and order management.
- Kitchen Order Tickets (KOT).
- WhatsApp invoice sharing.
- Instagram product sharing.
- Cash register and shift management.
- Profit and loss reports.
- Recurring expenses and budgets.
- Advanced role permissions.

## 5. Diamond — Complete business management

**Target customers:** Department stores, large restaurants and growing businesses.

**Everything in Gold, plus:**

- Twelve devices.
- Twelve-month cloud backup retention.
- Complete access to the approved business feature catalog, subject to authorization and implementation availability.
- Employee management.
- Attendance and shift tracking.
- Leave management.
- Salary and payroll.
- Staff advances and bonuses.
- Employee performance tracking.
- Asset and equipment management.
- Warranty and AMC tracking.
- Maintenance management.
- Authorized branch transfers.
- Advanced approval workflows.
- Detailed audit logs.
- Advanced analytics and reports.
- Custom Report Studio.
- Priority customer support.

## 6. Common benefits across all plans

- Unlimited products, customer records and billing (proposed commercial policy; subject to enabled functions).
- Offline-first operation.
- Android and Windows support.
- Encrypted local database.
- Free software updates.
- Excel/PDF data export access for authorized data.
- No advertisements.

Basic data export should be distinguished from Silver's broader Excel import/export workflows and Gold/Diamond reporting capabilities.

## 7. Market positioning

The preceding pricing discussion considered Indian billing software alternatives such as Vyapar, myBillBook and Zoho POS. KALLAH's proposed positioning is affordable entry-level billing, progressive business management capabilities, offline-first operation and multi-device access. Competitor prices and promotional offers are not permanent pricing commitments and should be rechecked before public launch.

- **Mini:** Customer acquisition and affordable entry.
- **Silver:** Mainstream local-shop adoption.
- **Gold:** Primary revenue-generating plan and best-value positioning.
- **Diamond:** Premium business customers requiring broader operational controls.

Hardware, paid SMS and automated WhatsApp API charges should be billed separately. Manual sharing through an installed application is not a promise of automated delivery.

## 8. Relationship to the feature catalog and authorization

The proposal is based on the 564-key owner catalog (104 submodule visibility keys and 460 canonical function keys) in [Function Backend & Database Mapping.md](../.ai/Function%20Backend%20%26%20Database%20Mapping.md). Consumer-only visibility keys are outside that count.

The tiers are cumulative, but device limits and backup retention are replaced by each higher tier's values. A separate, reviewed function-by-function entitlement matrix must assign every canonical key to the applicable plan(s).

The intended authorization layers are plan entitlements, customer/branch module and feature overrides, and role/user permissions. Plan eligibility alone must not grant an otherwise unauthorized action. POS operation remains restricted to its active, authorized branch; Diamond branch transfers do not permit unrestricted cross-branch data access.

## 9. Approval and release boundaries

- These benefits are proposed commercial commitments, not a claim that every mapped function is currently implemented.
- Verify actual Android/Windows behavior, synchronization, backup retention, device limits, report accuracy and relevant permission gates before advertising or enabling a capability.
- Validate hosting and support costs, GST treatment, storage requirements and margins before locking prices.
- Resolve existing API compatibility with legacy permission keys before enabling the new catalog.
- This document does not authorize changes to the database, plan entitlements, application source, API or Admin repositories.
- Obtain owner approval for the detailed feature-to-plan mapping and any implementation changes.
