# First Level 40

Idhu definition/plan mattum; **40 tests run/PASS aagavillai**. Executable runner: NOT_IMPLEMENTED. [cases.json](cases.json) machine-readable source; paired rows-ai same revision-oda maintain pannavum. Legacy definitions/suites [Previous Checklist](<Previous Checklist.md>)-il preserved.

A = first emulator; B = second emulator; W = Windows. Actual serial/package/version/API/tenant/branch verify seithu thaan use pannavum. FL-01..36 mudithu offline FL-37..40 last-il. Existing regressions first, changed/new cases last within each phase. Every deployment: all required cases + existing 35 suites; exceptions/absent target features explicit approval+reason, never silent skip. Detailed steps/assertions go into reusable handlers and per-run evidence; below is the stable first-level index.

| ID@rev | Test / action | Expected |
| --- | --- | --- |
| FL-01@r1 | Environment: Package/branch/API/DB/R2 identity, live health and authenticated endpoint check; unauthorized fixture request verify pannu | Selected environment + deployed SHA match; health/auth endpoint valid; unauthorized request denied |
| FL-02@r1 | In-place update: Existing app-ai data retain panni candidate build-la update/restart pannu | Package/version/hash correct; SQLite/activation retained |
| FL-03@r1 | Activation retain: Already active A/B/W app close/open/restart pannu | Key unchanged-na activation page vara koodathu |
| FL-04@r1 | Session refresh: Token refresh + temporary network failure recovery verify pannu | Unrevoked session recover; unnecessary reactivation/session duplicates illai |
| FL-05@r1 | Role access: Owner + approved limited-role fixtures-la allowed/denied actions try pannu | Correct permissions; forbidden write denied |
| FL-06@r1 | System Sync: Module/permission/master config sync panni A/B/W compare pannu | Correct revisions; local pending business work overwrite aagathu |
| FL-07@r1 | Infrastructure / schema: Live capabilities, client schema, signed write lease verify pannu | Supported schema/domains; valid signatures; incompatible write safe-a block |
| FL-08@r1 | Data isolation: Approved other-tenant/branch fixtures + read-only other-env checks pannu | Cross-scope reads/writes denied; other environments-la data create panna koodathu |
| FL-09@r1 | Bulk Excel import: Small approved workbook-la valid rows + SKIP/DEMO + existing category reference import pannu | Exact accepted count; SKIP/DEMO ignored; correct category; no silent duplicate |
| FL-10@r1 | Product / regional name: Product/category/unit/price + supported regional-name edit pannu | Correct values/display; duplicate/invalid input handled; names sync |
| FL-11@r1 | Customer: Approved customer create/edit + linked history check pannu | Correct names, branch scope, balances/history |
| FL-12@r1 | Supplier: Approved supplier create/edit + purchase/payable check pannu | Correct names, branch scope, payable linkage |
| FL-13@r1 | Bill local save: One-item test bill save panni history open/restart pannu | Bill durable; unique readable bill no; save success local persistence-kku appuram |
| FL-14@r1 | Bill totals: Quantity, price, discount, tax, rounding fixture bill verify pannu | Expected paise totals match; duplicate taps duplicate bill create pannathu |
| FL-15@r1 | Payment + stock + cash: Cash/supported tender bill post panni linked entries compare pannu | Payment/stock/cash each once; transaction graph reconcile |
| FL-16@r1 | Purchase: Supplier purchase/receipt/payment fixture complete pannu | Stock + payment + payable correct; bidirectional graph preserved |
| FL-17@r1 | Cash register: Test register open, cash in/out, close/reconcile pannu | Expected balance/variance/permissions correct |
| FL-18@r1 | Expense: Approved expense save/pay panni ledger + history verify pannu | Amount/category/payment correct; no duplicate posting |
| FL-19@r1 | Credit and dues: Readable bill select panni credit capture/settlement pannu | Original sale UID retained; outstanding + allocations correct |
| FL-20@r1 | Order: Test order create/edit -> sale convert pannu | Status, lines, totals + linkage correct; no double conversion |
| FL-21@r1 | Return / refund: Posted test sale return/refund pannu | Correct refund/stock/credit effects once; source bill linkage |
| FL-22@r1 | Reports + staff/assets: Known-period totals + approved employee/asset branch fixtures verify pannu | Reports source totals-oda reconcile; staff/asset/branch rules work |
| FL-23@r1 | Android / Windows UI: Overviews, tabs, sidebar, resize/scroll/font size actions check pannu | No overflow/raw technical IDs; Windows tabs fixed + default menu expanded; Android behavior correct |
| FL-24@r1 | Receipt design: Sales + purchase/other supported document preview/real print pannu | Branch header/footer/logo correct; middle content readable; physical print verified |
| FL-25@r1 | Fonts / regional print: Built-in/custom branch font + regional-only mode supported target-la check pannu | Correct glyphs/name snapshot and font delivery on A/B/W; absent feature needs explicit reason |
| FL-26@r1 | Device printer dots: One device dot width change panni print; other device check pannu | Local hardware width retained; branch branding sync does not overwrite local printer settings |
| FL-27@r1 | Updates / notifications / voice: Correct-channel notification/update + supported voice fixtures run pannu | No other-env update delivery; permissions/fallback/dedup correct |
| FL-28@r1 | A -> Hosting -> B: A-la one-line test bill/allowed change create; UID note; hosting ACK; B-la bounded poll pannu | Same UID/lines/totals B-la varanum; canonical hosting proof required |
| FL-29@r1 | B -> Hosting -> A: Different B-origin bill/change create; hosting ACK; A-la bounded poll pannu | Same business graph A-la varanum; separate B-origin evidence |
| FL-30@r1 | Windows -> A and B: W-la unique approved bill/change save; hosting + A/B verify pannu | Windows write acknowledged; both emulators receive once |
| FL-31@r1 | A/B -> Windows: Separate A-origin and B-origin changes save; W history refresh/poll pannu | Both origin UIDs and totals W-la match; no local-only success claim |
| FL-32@r1 | Idempotent retry: Same command UID retry/interrupted ACK fixture replay pannu | One canonical record + ledger effect; receipt/queue ACK correct |
| FL-33@r1 | Conflict / soft delete: Approved concurrent edit + soft-delete/version fixture sync pannu | Expected conflict/review rules, monotonic versions/tombstones; no silent lost edit |
| FL-34@r1 | Active-page sync: A active page-la irukkumbothu B change; poll interval/delivery measure pannu | Configured ~2s page update checks; relevant data refresh; inactive pages unnecessary full sync pannathu |
| FL-35@r1 | Existing pending recovery: Pending IDs/counts before note; retry; receipts + hosting + peers reconcile pannu | Existing bills no loss/no new identities/no duplicate; zero pending-na zero-state proof |
| FL-36@r1 | Restart during sync: Checkpoint/pending fixture-la app stop/start panni resume pannu | Durable cursor/queue; no missing/duplicate graph; accepted receipt correctly shown synced |
| FL-37@r1 | A offline local work: A network OFF verify; test bill save + app restart; B/W compare pannu | A local bill usable + pending; no false synced; B/W unchanged until upload |
| FL-38@r1 | A reconnect upload: A network ON verify; same pending bill hosting + B/W poll pannu | Original UID accepted once; A pending clears only on ACK; B/W correct |
| FL-39@r1 | B offline backlog: B OFF; A/W changes; B restart then ON; backlog pull pannu | B receives missed changes/cursors safely; existing B pending retained |
| FL-40@r1 | Windows offline / manual fallback: W approved network isolation verify; local bill save/restart; reconnect; hosting + A/B verify pannu | Local durability/pending then exactly-once sync; cannot automate-na WAITING_USER then same Run-ID resume |

Update case-na old revision retain panni next revision cases.json list/table last-il append pannavum; new feature-na next unused FL-ID. Current revision mattum execute; prior result edit panna vendam. Online delivery timeout 30s is a configurable test budget, not a guaranteed sync SLA. Each actual run records the measured interval/deadline; timeout = FAIL with diagnostics, never unbounded wait/fake PASS.
