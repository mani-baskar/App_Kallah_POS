"""DEV regression runner. Local test success is not device/hosting acceptance."""
import argparse
import collections
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def git(*args):
    return subprocess.check_output(
        ["git", "-c", "safe.directory=" + ROOT.as_posix(), "-C", str(ROOT), *args],
        text=True, encoding="utf-8").strip()


def parse_log(path):
    """Accept Flutter machine events; ignore JSON arrays/non-event diagnostics."""
    suites, tests, outcomes, errors = {}, {}, {}, set()
    completed = None
    for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            e = json.loads(line)
        except (ValueError, TypeError):
            continue
        if not isinstance(e, dict):
            continue
        kind = e.get("type")
        if kind == "suite":
            s = e["suite"]
            # Store repository-relative suite paths only.
            try:
                suites[s["id"]] = Path(s["path"]).resolve().relative_to(ROOT).as_posix()
            except (KeyError, ValueError):
                suites[s["id"]] = "unknown-suite"
        elif kind == "testStart":
            tests[e["test"]["id"]] = e["test"]
        elif kind == "error":
            errors.add(e.get("testID"))
        elif kind == "testDone":
            outcomes[e["testID"]] = e
        elif kind == "done":
            completed = e.get("success") is True
    rows = []
    for ident, test in tests.items():
        outcome = outcomes.get(ident)
        if outcome and outcome.get("hidden"):
            continue
        status = "INCOMPLETE" if outcome is None else (
            "SKIP" if outcome.get("skipped") else (
                "PASS" if outcome.get("result") == "success" and ident not in errors else "FAIL"))
        rows.append({"suite": suites.get(test.get("suiteID"), "unknown-suite"),
                     "name": test["name"], "status": status})
    totals = dict(collections.Counter(r["status"] for r in rows))
    passed = completed is True and bool(rows) and set(totals) == {"PASS"}
    return {"framework_completed": completed is not None, "framework_success": completed,
            "status": "PASS" if passed else "FAIL" if completed is False else "INCOMPLETE",
            "totals": totals, "tests": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--flutter", default=shutil.which("flutter") or shutil.which("flutter.bat"))
    parser.add_argument("--suites", nargs="*", help="Default: all catalogue suites; impacted reruns preserve prior attempts")
    parser.add_argument("--import-log", type=Path, help="Import a private existing Flutter machine log without rerunning")
    parser.add_argument("--observed-source", help="Required tested source SHA when importing an earlier log")
    parser.add_argument("--run-id", help="New run identity; existing directories are never overwritten")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if git("branch", "--show-current") != "Dev_v01":
        parser.error("This runner is DEV-only. No other branch/environment is authorized.")
    catalogue = json.loads((HERE / "cases.json").read_text(encoding="utf-8"))
    all_suites = sorted({s for case in catalogue["cases"] for s in case["existing_suites"]})
    suites = args.suites or all_suites
    if set(suites) - set(all_suites):
        parser.error("Suites must be existing catalogue entries")
    now = dt.datetime.now().astimezone()
    run_id = args.run_id or now.strftime("DEV-%Y%m%d-%H%M%S")
    if not run_id.startswith("DEV-") or any(c not in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_" for c in run_id):
        parser.error("Invalid DEV Run-ID")
    if args.import_log and not args.observed_source:
        parser.error("An imported log needs its actual observed source SHA")
    run = HERE / "runs" / run_id
    run.mkdir(parents=True, exist_ok=False)
    source = args.observed_source or git("rev-parse", "HEAD")
    # Include worktree diff fingerprint so uncommitted code cannot masquerade as HEAD.
    patch = subprocess.check_output(["git", "-C", str(ROOT), "diff", "HEAD", "--", "lib", "test", "pubspec.yaml", "pubspec.lock", "windows", "android"])
    manifest = {"run_id": run_id, "started_at": now.isoformat(), "environment": "dev",
                "source_sha": source, "working_runtime_test_diff_sha256": None if args.import_log else hashlib.sha256(patch).hexdigest(),
                "imported_log": bool(args.import_log), "catalogue_sha256": digest(HERE / "cases.json"),
                "runner_sha256": digest(__file__), "requested_suites": suites, "status": "IN_PROGRESS"}
    (run / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    exit_code = None
    if args.import_log:
        log = args.import_log
    else:
        if not args.flutter or not Path(args.flutter).is_file():
            parser.error("Provide --flutter with the installed Flutter executable")
        log = Path(tempfile.gettempdir()) / (run_id + "-flutter-machine.log")
        with log.open("w", encoding="utf-8") as output:
            process = subprocess.Popen([args.flutter, "test", "--no-pub", "--machine", "--timeout", "90s", *suites],
                                       cwd=ROOT, stdout=output, stderr=subprocess.STDOUT)
            print("Running", len(suites), "suites; private log:", log, flush=True)
            try:
                exit_code = process.wait()
            except KeyboardInterrupt:
                process.terminate()
                process.wait()
                exit_code = 130
    local = parse_log(log)
    local["process_exit_code"] = exit_code
    local["raw_log_sha256"] = digest(log)
    if exit_code not in (None, 0):
        local["status"] = "FAIL"
    observed_suites = {t["suite"] for t in local["tests"]}
    local["unobserved_suites"] = sorted(set(suites) - observed_suites)
    local["full_baseline_requested"] = set(suites) == set(all_suites)
    if local["unobserved_suites"]:
        local["status"] = "INCOMPLETE"
    result = {"run_id": run_id, "acceptance": "BLOCKED", "promotion_allowed": False,
              "local_regression": local,
              "cases": [{"id": c["id"], "revision": c["revision"], "status": "NOT_STARTED",
                         "required_platforms": c["platforms"],
                         "note": "Local suite evidence alone does not establish live case acceptance"}
                        for c in catalogue["cases"]],
              "remaining": ["Verified deployed DEV API/schema/artifact identity",
                            "Actual required A/B/W online and offline evidence for all current cases",
                            "Existing pending recovery and bidirectional hosting/peer graph verification",
                            "Owner acceptance of exact candidate"]}
    (run / "result.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    (run / "summary.md").write_text(
        f"# {run_id}\n\nDEV only. Promotion: **BLOCKED**.\n\n"
        f"Local regression: **{local['status']}**, {json.dumps(local['totals'])}. "
        f"Full baseline requested: {local['full_baseline_requested']}.\n\n"
        "Local tests do not certify live API/device/offline acceptance. See result.json; "
        "raw logs remain private in TEMP. Prior attempts are preserved.\n", encoding="utf-8")
    manifest["status"] = "BLOCKED"
    manifest["finished_at"] = dt.datetime.now().astimezone().isoformat()
    (run / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(run_id, "local=" + local["status"], json.dumps(local["totals"]), "promotion=BLOCKED")
    return 2  # A local-only run can never enable promotion.


def self_test():
    with tempfile.TemporaryDirectory() as temp:
        log = Path(temp) / "events.log"
        base = [{"type": "testStart", "test": {"id": 1, "name": "fixture", "suiteID": 0}},
                {"type": "testDone", "testID": 1, "result": "success", "hidden": False, "skipped": False},
                {"type": "done", "success": True}]
        def parse(events):
            log.write_text("noise\n[]\n" + "\n".join(json.dumps(e) for e in events), encoding="utf-8")
            return parse_log(log)
        assert parse(base)["status"] == "PASS"
        assert parse(base[:-1])["status"] == "INCOMPLETE"
        assert parse([])["status"] == "INCOMPLETE"
        failed = json.loads(json.dumps(base)); failed[1]["result"] = "error"
        assert parse(failed)["status"] != "PASS"
        skipped = json.loads(json.dumps(base)); skipped[1]["skipped"] = True
        assert parse(skipped)["status"] != "PASS"
        assert parse(base[:1] + [{"type": "error", "testID": 1}] + base[1:])["status"] != "PASS"
    print("Runner parser: 6 safeguards passed (success/fail/skip/error/incomplete/empty)")


if __name__ == "__main__":
    sys.exit(main())
