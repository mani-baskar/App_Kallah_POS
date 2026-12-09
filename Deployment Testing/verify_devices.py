"""Reusable DEV A/B/W readback monitor; never writes bills or enables promotion."""
import argparse
import concurrent.futures
import datetime as dt
import hashlib
import json
from pathlib import Path
import re
import subprocess
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def snapshots_match(states):
    """Require a complete, populated graph from three distinct DEV devices."""
    if set(states) != {'A', 'B', 'W'}:
        return False
    for d in states.values():
        if not isinstance(d, dict) or not (
            d.get('environment') == 'dev' and d.get('scope_complete') is True
            and d.get('bill_occurrences') == 1):
            return False
        if not all(isinstance(d.get(k), str) and re.fullmatch(r'[a-f0-9]{64}', d[k])
                   for k in ('scope_sha256', 'device_identity_sha256', 'graph_sha256')):
            return False
        graph, bill = d.get('graph'), d.get('bill')
        if not isinstance(graph, dict) or not isinstance(bill, dict):
            return False
        if not isinstance(graph.get('billLines'), list) or not graph['billLines']:
            return False
        if not isinstance(graph.get('billPayments'), list) or not bill.get('sale_no'):
            return False
        if not all(k in bill for k in ('status', 'total_paise', 'paid_paise', 'pending_paise')):
            return False
        actual = hashlib.sha256(json.dumps(graph, separators=(',', ':'), ensure_ascii=False).encode()).hexdigest()
        if actual != d['graph_sha256']:
            return False
    return (len({d['scope_sha256'] for d in states.values()}) == 1 and
            len({d['device_identity_sha256'] for d in states.values()}) == 3 and
            len({d['graph_sha256'] for d in states.values()}) == 1 and
            len({json.dumps(d['bill'], sort_keys=True) for d in states.values()}) == 1)


def self_test():
    import copy
    evidence = sorted((HERE / 'runs' / 'DEV-20261209-140828').glob('device-graph-*.json'))
    if not evidence:
        raise AssertionError('Verified sanitized graph fixture is required')
    states = json.loads(evidence[0].read_text(encoding='utf-8'))['records'][-1]['devices']
    assert snapshots_match(states)
    for label, change in (
        ('missing device', lambda x: x.pop('W')),
        ('wrong scope', lambda x: x['B'].update(scope_sha256='0' * 64)),
        ('same device', lambda x: x['W'].update(device_identity_sha256=x['A']['device_identity_sha256'])),
        ('wrong environment', lambda x: x['B'].update(environment='tst')),
        ('incomplete graph', lambda x: x['A']['graph'].update(billLines=[])),
        ('duplicate bill', lambda x: x['B'].update(bill_occurrences=2)),
        ('different total', lambda x: x['W']['bill'].update(total_paise='0')),
        ('probe unavailable', lambda x: x.update(W={'status': 'PROBE_FAILED'})),
    ):
        modified = copy.deepcopy(states)
        change(modified)
        assert not snapshots_match(modified), label
    print('Device monitor safeguards: 9 PASS; no device/API writes')


def main():
    import sys
    if sys.argv[1:] == ['--self-test']:
        self_test()
        return 0
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--dart', required=True)
    p.add_argument('--run-id', required=True)
    p.add_argument('--connection', action='append', required=True, help='A=private-file, B=private-file, W=private-file')
    p.add_argument('--sale-sha256', required=True)
    p.add_argument('--timeout', type=int, default=30)
    a = p.parse_args()
    if not re.fullmatch(r'DEV-[A-Za-z0-9_-]+', a.run_id) or not re.fullmatch(r'[a-f0-9]{64}', a.sale_sha256):
        p.error('Expected DEV Run-ID and exact sale UID SHA256')
    if not 1 <= a.timeout <= 120:
        p.error('Timeout must be bounded to 1..120 seconds')
    connections = dict(item.split('=', 1) for item in a.connection)
    if set(connections) != {'A', 'B', 'W'}:
        p.error('All three DEV devices are compulsory')
    run = HERE / 'runs' / a.run_id
    if not (run / 'manifest.json').is_file():
        p.error('Start/pin a regression run before device verification')
    started = dt.datetime.now().astimezone()
    deadline = time.monotonic() + a.timeout
    records = []

    def probe(label):
        try:
            r = subprocess.run([a.dart, '--packages=.dart_tool/package_config.json',
                str(HERE / 'vm_probe.dart'), connections[label], 'graph', a.sale_sha256],
                cwd=ROOT, capture_output=True, text=True, encoding='utf-8', timeout=12)
            if r.returncode:
                return label, {'status': 'PROBE_FAILED'}
            return label, json.loads(r.stdout)
        except (OSError, ValueError, subprocess.TimeoutExpired):
            return label, {'status': 'PROBE_FAILED'}

    success = False
    while True:
        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as executor:
            states = dict(executor.map(probe, sorted(connections)))
        success = snapshots_match(states)
        records.append({'observed_at': dt.datetime.now().astimezone().isoformat(), 'devices': states})
        if success or time.monotonic() >= deadline:
            break
        time.sleep(min(2, max(0, deadline - time.monotonic())))
    result = {'started_at': started.isoformat(), 'finished_at': dt.datetime.now().astimezone().isoformat(),
              'run_id': a.run_id, 'sale_uid_sha256': a.sale_sha256,
              'readback_status': 'PASS' if success else 'FAIL',
              'poll_delay_seconds': 2, 'deadline_seconds': a.timeout,
              'probe_sha256': hashlib.sha256((HERE / 'vm_probe.dart').read_bytes()).hexdigest(),
              'records': records, 'limits': ['Does not certify hosting receipt, stock/cash/credit effects or visible-page latency',
                                           'Does not enable promotion; remaining catalogue and owner acceptance still apply']}
    name = 'device-graph-' + started.strftime('%Y%m%d-%H%M%S-%f') + '.json'
    (run / name).write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print('A/B/W exact bill + line/payment graph:', result['readback_status'], 'evidence:', name)
    return 0 if success else 1


if __name__ == '__main__':
    raise SystemExit(main())
