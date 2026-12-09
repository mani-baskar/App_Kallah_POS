# Deployment Testing - reusable test design

[Main checklist](<../Testing Check list.md>) = quick rules + appended summaries. [First Level 40](<First Level 40.md>) = readable baseline. [cases.json](cases.json) = reusable definitions. [Previous Checklist](<Previous Checklist.md>) preserves the old 26 groups/35 suites and history.

**DEV implementation:** `run.ps1`/`run.py` execute all 35 existing suites and preserve sanitized per-test results. `vm_probe.dart` inspects DEV debug identity/sync and uses existing app interfaces; it does not certify all 40 live cases. Live/offline acceptance and R2 script lock remain incomplete. Local PASS never enables promotion.

Run locally: `& '.\Deployment Testing\run.ps1' -Python '<python.exe>' -Flutter '<flutter.bat>'`. Parser checks: add `-SelfTest`. JSON-array diagnostics, skipped/missing/incomplete tests and framework errors cannot produce local PASS. Raw logs stay in TEMP; sanitized immutable attempts live in `runs/`. Exit 2 means acceptance still blocked, including a successful local-only run. Device connection files contain private VM URLs and stay outside Git.

## Reuse and low-token execution

- Planned entry point: `Deployment Testing/run.ps1`; cases.json drives stable case IDs/steps/assertions, reusable Android/Windows/API/domain adapters do the work. Add/update only affected handler + case revision; AI must not generate fresh 40-test scripts for every run. Reuse all existing 35 test suites, domain/sync engines and logging first; no duplicate business logic/direct DB writes to imitate app use.
- First read quick checklist + latest run summary + pinned Git changed paths. Select relevant existing adapters/cases; load only needed details/log excerpts. Avoid full-repository scans, repeated screenshots/table dumps and full logs in chat. Baseline is compulsory, not replaced by impacted-only tests; batch each existing suite once, reuse safe read-only preflight snapshots, and run impacted/new cases after old cases within each phase.
- Every deployment starts fresh results. Resume successful checkpoints only within the SAME candidate/API/artifact/catalogue/runner/device identity, and only if intervening edits/test data do not invalidate them. New runtime code/API/config/build => new run and required regression rerun. Failure => localize affected graph, fix authorized scope, rerun affected dependencies; never discard earlier failure or suppress tests.
- Future artifacts: `runs/<Run-ID>/result.json` + sanitized summary/evidence references; main checklist appends one short row per attempt. Latest pointer is convenience only; immutable run records remain authoritative. Actual credentials/raw business data stay outside Git. Newly added run files must be sanitized.
- Case edit: same ID, next revision at end of JSON array/Markdown index; old definition/results retained. New case uses next unused ID. Only latest approved revision executes. Keep existing QA-* legacy IDs and provenance; feature retirement needs recorded reason/approval. Target branch keeps its own history during promotion.

## Two emulators + one Windows app

Preflight discover A/B actual ADB serials (expected emulator-5554 / emulator-5556) and W executable/session. Verify target package, version/artifact hash, API, approved test tenant/branch and already-active account on ALL THREE. Never trust a window title/visible account name alone; do not mix DEV/TST/PRD app data.

Open existing authorized emulator/app if safe and available. Missing/unready device/app => finish independent checks, record WAITING_DEVICE, then give ONE precise request, e.g. `emulator-5556-la KALLAH POS TST app open panni approved test account dashboard-la ready pannunga; Run-ID ...`. If Windows is missing specify its verified environment/build path. Resume after readiness is verified. Never silently drop a device or reset/uninstall/rotate/deactivate keys to hide a failure. Unexpected reactivation is a test failure to investigate.

## Repeatable sync scenario / monitoring

1. Use approved test data; stable Run-ID+Case-ID fixture/command identity. A creates ONE bill line/change through UI or existing supported domain interface; read-only queries/API validate it. Raw hosting/SQLite inserts are not app E2E proof. A retry reuses its identity rather than creating another bill.
2. Record local UID/version/line count/totals, pending command/receipt state. Poll hosting acknowledgement then B/W visible data at 2s intervals, with configured deadline (default 30s). Finish immediately on matching predicate; do not blindly sleep/retry forever. Repeat with B-origin and W-origin changes (FL-28..31).
3. Assert exact same business graph/totals once; inspect stock/cash/credit effects, not just row count. Timeout/review/rejection => FAIL + concise diagnostics (last receipt/error/cursor/evidence); no new write just to get green. Monitor page update interval/latency separately (FL-34); an API-only read cannot certify visible UI refresh.
4. Observe client queue/ACK + canonical hosting state + peer readback; queue empty/green badge alone is not sync proof. Preserve existing pending IDs before recovery. Snapshot counts/read queries remain tenant+branch bounded; never delete existing data to recover.

## Offline last / human fallback

- Complete preflight/online independent work first (FL-01..36); offline FL-37..40 last. Within each phase: unchanged regressions -> changed/new cases. Baseline offline failures still block final acceptance even if new online features passed.
- If safe device-scoped network control works, isolate only that test device and VERIFY API unreachable; never disconnect the host/SSH/other apps blindly. If unavailable, checkpoint WAITING_USER and request `Run ...: emulator-5554-la internet OFF pannunga; app open-a vechurunga`. Do not ask user to expose keys/passwords or reactivate.
- After user confirmation, verify actual offline state, save/restart and assert local bill + durable pending, no false synced and no premature peer data. Then request ON, verify reconnect, hosting ACK and A/B/W exactly-once readback. Manual toggling is acceptable evidence only with observed app/hosting results; missing reply or elapsed time never counts as OFF/ON confirmation.
- Preserve phase/UIDs/checkpoints so another AI resumes SAME run without duplicate writes. W gets its own offline cycle; do not infer Windows offline-first from Android results. No network-switch ability => WAITING_USER, not PASS or automatic NOT_APPLICABLE.

## Exact-candidate promotion and R2 lock (required implementation)

| Move/action | Required verified evidence |
| --- | --- |
| DEV -> TST | DEV ACCEPTED run covers exact proposed POS source code + deployed DEV API/schema + tested A/B/W artifacts; TST Deployment Tracker links/verifies that run BEFORE target edits/promotion |
| TST -> PRD | Same rule using exact TST candidate and its ACCEPTED run; production still needs scoped owner approval |
| PRD -> public R2 | PRD candidate built once, installed locally on approved test devices, all required checks and G6 acceptance complete; publish those SAME verified artifacts only |

A recent DATE/PASS from an older commit is invalid. Pin full tested code SHA, API deployed SHA/environment, runtime/config/schema fingerprint, catalogue+runner hashes, device/build identities, Android APK and final Windows bundle/installer SHA256. Promotion target has its own commit/environment differences and must be tested again. Source code changed after acceptance => previous gate stale.

Evidence-only commits must not cause an endless retest loop: keep tested code SHA separate from evidence commit SHA, and prove via exact file allowlist that later commits change only checklist/tracker/context/report Markdown or sanitized run evidence. `.ai/Scripts`, test code, case definitions, dependencies, assets, native/config/code changes are NOT exempt. Pin and revalidate catalogue/runner hashes separately; acceptance criteria changes require affected reruns. No broad `.ai/` or whole-folder exclusion.

Future gate must fail closed on missing/stale evidence, missing required case/platform, any FAIL/BLOCKED/WAITING_USER/WAITING_DEVICE/WAITING_OUTPUT/NOT_STARTED, or unapproved NOT_APPLICABLE. A manual `enabled=true`/PASS flag is insufficient. Gate checks immutable run evidence + owner acceptance + current manifest; no inherited source-env PASS for target acceptance.

R2 guard belongs in BOTH `.ai/Scripts/Build_Android_R2.ps1` and `Build_Windows_R2.ps1` publish paths plus their `android-publish.bat` / `windows-publish.bat` entry points; direct PowerShell invocation must not bypass it. Check BEFORE auto version bump, rebuild, upload, latest.json or notifications. Existing scripts auto-bump/rebuild on publish, so they need a separate prepare/test/publish-tested-artifact flow; a post-test rebuild/version/signature change invalidates approval/hash. Local testing/installation happens BEFORE public release; no new release notification needed to install a local candidate.

FL-27 prepublish checks use approved channel fixtures/read-only current release and candidate manifest validation. After authorized publication, append real downloaded-artifact hash/channel/update-delivery confirmation; do not pretend this postpublish observation existed before upload. No BAT was changed or run by this documentation task; this specification is not an enforced release lock yet.

## Minimal run record contract (future runner)

Record Run-ID/attempt/timezone/tester, source code/evidence SHAs, exact deployed API SHA+environment/schema, artifact hashes/versions, runtime/catalogue/runner hashes, A/B/W identities and approved fixture scope. Each current case revision has phase/platform/device, expected+actual observation, status, duration, evidence reference, defect/fix SHA and next attempt. Totals reconcile required/pass/fail/waiting/blocked/not-started/justified-NA/automated exclusions. Missing adapter => NOT_IMPLEMENTED and run BLOCKED.

Machine output planned: result.json + short summary, nonzero exit on failure/block/wait; never fabricate metrics or mark the whole run PASS because local suites passed. Human toggle requests/checkpoints must be explicit and resumable. G2/G3/G4 cPanel checks remain exact target-verified fail-fast blocks, actual owner output reviewed before next layer. Shared .env, Hosting_v01 gateway, other environments/Publish and existing data/keys stay protected.
