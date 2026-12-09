"""Bounded DEV emulator UI/network adapter. Checkpoints stay in private TEMP."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from urllib.parse import urlsplit, urlunsplit

PACKAGE = 'com.dnatechy.kallahpos.dev'


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--adb', required=True)
    p.add_argument('--serial', choices=['emulator-5554', 'emulator-5556'], required=True)
    p.add_argument('--run-id', required=True)
    p.add_argument('--apk-sha256', required=True)
    p.add_argument('action', choices=['snapshot', 'tap', 'text', 'back', 'offline', 'restore', 'restart', 'bind-vm'])
    p.add_argument('--match', help='Regex matching exactly one fresh visible semantic node')
    p.add_argument('--text', help='QADEV_ fixture name only; never types credentials')
    a = p.parse_args()
    if not re.fullmatch(r'DEV-[A-Za-z0-9_-]+', a.run_id) or not re.fullmatch(r'[a-f0-9]{64}', a.apk_sha256):
        p.error('Pinned DEV Run-ID and APK SHA256 required')
    if not (Path(__file__).parent / 'runs' / a.run_id / 'manifest.json').is_file():
        p.error('Unknown pinned run')

    def adb(*args):
        return subprocess.check_output([a.adb, '-s', a.serial, *args], timeout=25).decode('utf-8', errors='strict').strip()

    paths = adb('shell', 'pm', 'path', PACKAGE).splitlines()
    base = [x.removeprefix('package:') for x in paths if x.endswith('/base.apk')]
    if len(base) != 1 or adb('shell', 'sha256sum', base[0]).split()[0] != a.apk_sha256:
        raise RuntimeError('Installed DEV artifact differs; re-pin candidate before continuing')
    if not adb('shell', 'pidof', PACKAGE):
        raise RuntimeError('Open existing activated DEV app; no reset/automatic activation')
    if a.action == 'restart':
        component = adb('shell', 'cmd', 'package', 'resolve-activity', '--brief', PACKAGE).splitlines()[-1]
        if not re.fullmatch(re.escape(PACKAGE) + r'/[A-Za-z0-9_.$]+', component):
            raise RuntimeError('DEV launch component unavailable; no process stopped')
        adb('shell', 'am', 'force-stop', PACKAGE)
        adb('shell', 'am', 'start', '-n', component)
        print('DEV app restarted; activation/data preserved, verify durable pending and session')
        return
    if a.action == 'bind-vm':
        pid = adb('shell', 'pidof', PACKAGE)
        if not pid.isdigit():
            raise RuntimeError('Expected exactly one DEV process')
        log = adb('logcat', '-d', '--pid=' + pid, '-v', 'brief')
        matches = re.findall(r'The Dart VM service is listening on (http://[^\s]+)', log)
        if not matches:
            raise RuntimeError('Current DEV debug service not yet ready; no cached endpoint reused')
        uri = urlsplit(matches[-1])
        port = 18554 if a.serial == 'emulator-5554' else 18556
        adb('forward', 'tcp:' + str(port), 'tcp:' + str(uri.port))
        connection = Path(os.environ['TEMP']) / f'kallah_{a.serial}_vm.json'
        connection.write_text(json.dumps({'base_uri': urlunsplit(('http', f'127.0.0.1:{port}', uri.path, '', '')),
                                          'pid': int(pid)}), encoding='utf-8')
        print('Private DEV debugger endpoint bound to PID', pid)
        return
    checkpoint = Path(os.environ['TEMP']) / f'kallah-{a.run_id}-{a.serial}-network.json'
    def network_switch(kind, value):
        # Wi-Fi-only Android tablets have no phone service; svc data cannot run.
        if kind == 'data' and 'not found' in adb('shell', 'service', 'check', 'phone').lower():
            return
        adb('shell', 'svc', kind, 'enable' if value == '1' else 'disable')

    if a.action == 'restore':
        state = json.loads(checkpoint.read_text(encoding='utf-8'))
        if state['serial'] != a.serial or state['package'] != PACKAGE or state['apk_sha256'] != a.apk_sha256:
            raise RuntimeError('Network checkpoint identity mismatch')
        for kind, value in state['original'].items():
            network_switch(kind, value)
        state['restored_at_epoch_ms'] = time.time_ns() // 1000000
        checkpoint.write_text(json.dumps(state, indent=2), encoding='utf-8')
        print('Original network switches restored; verify actual app API/ACK separately')
        return
    if a.action == 'offline':
        if checkpoint.exists() and not json.loads(checkpoint.read_text(encoding='utf-8')).get('restored_at_epoch_ms'):
            state = json.loads(checkpoint.read_text(encoding='utf-8'))
            if state['serial'] != a.serial or state['package'] != PACKAGE or state['apk_sha256'] != a.apk_sha256:
                raise RuntimeError('Existing isolation identity mismatch; original states preserved')
            original = state['original']
            print('Resuming existing isolation; original switches preserved')
        else:
            kinds = [('wifi', 'wifi_on')]
            if 'not found' not in adb('shell', 'service', 'check', 'phone').lower():
                kinds.append(('data', 'mobile_data'))
            original = {kind: adb('shell', 'settings', 'get', 'global', setting) for kind, setting in kinds}
            if any(x not in ('0', '1') for x in original.values()):
                raise RuntimeError('Unknown original network state; request manual device isolation')
            checkpoint.write_text(json.dumps({'serial': a.serial, 'package': PACKAGE,
                'apk_sha256': a.apk_sha256, 'original': original,
                'isolated_at_epoch_ms': time.time_ns() // 1000000}, indent=2), encoding='utf-8')
        for kind in original:
            network_switch(kind, '0')
        print('Device switches OFF; actual offline status is NOT certified until app API fails')
        return

    remote = '/sdcard/kallah_qa_' + str(time.time_ns()) + '.xml'
    result = adb('shell', 'uiautomator', 'dump', remote)
    if remote not in result:
        raise RuntimeError('Fresh UI dump unavailable; never reuse stale XML')
    root = ET.fromstring(adb('exec-out', 'cat', remote))
    nodes = list(root.iter('node'))
    if not any(n.get('package') == PACKAGE for n in nodes):
        raise RuntimeError('DEV app is not foreground; finish native dialogs first')
    visible = []
    field_number = 0
    for node in nodes:
        label = node.get('text') or node.get('content-desc')
        if node.get('class') == 'android.widget.EditText':
            field_number += 1
            label = label or f'Input {field_number}'
        if label:
            visible.append((node, label))
    if a.action == 'snapshot':
        print(json.dumps([{'label': text, 'bounds': n.get('bounds')} for n, text in visible], ensure_ascii=False))
    elif a.action == 'back':
        adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
        print('One DEV back action sent; verify next fresh snapshot')
    elif a.action == 'text':
        if not a.text or not re.fullmatch(r'QADEV_[A-Z0-9_ -]{1,70}', a.text):
            p.error('Only an ASCII QADEV_ fixture name is allowed')
        focused = [n for n in nodes if n.get('class') == 'android.widget.EditText' and n.get('focused') == 'true']
        if len(focused) != 1 or focused[0].get('text'):
            raise RuntimeError('Expected one empty focused DEV field; existing input preserved')
        adb('shell', 'input', 'text', a.text.replace(' ', '%s'))
        print('QA fixture name typed once; no form saved automatically')
    else:
        if not a.match:
            p.error('tap requires --match')
        matches = [n for n, text in visible if re.search(a.match, text)]
        if len(matches) != 1:
            raise RuntimeError('Expected one semantic target; no tap sent')
        n = matches[0]
        coords = [int(x) for x in re.findall(r'\d+', n.get('bounds', ''))]
        if len(coords) != 4 or n.get('enabled') != 'true' or coords[0] >= coords[2] or coords[1] >= coords[3]:
            raise RuntimeError('Target unavailable; no tap sent')
        adb('shell', 'input', 'tap', str((coords[0]+coords[2])//2), str((coords[1]+coords[3])//2))
        print('One DEV semantic tap sent; no automatic retry/resave')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print('DEV adapter stopped:', str(error) if isinstance(error, RuntimeError) else type(error).__name__, file=sys.stderr)
        sys.exit(2)
