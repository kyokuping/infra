#!/usr/bin/env python3
import datetime as dt
import json
import pathlib
import socket
import subprocess
import sys
import urllib.request


def observe(state, data, now, send, threshold=80):
    def transition(key, value, message, initial=False):
        if state.get(key) != value:
            if key in state or initial:
                send(message)
            state[key] = value

    if data is None:
        state['failures'] = min(state.get('failures', 0) + 1, 3)
        if state['failures'] == 3:
            transition('offline', True, 'UPS 연결 장애: 연속 3회 조회 실패', True)
        return
    state['failures'] = 0
    transition('offline', False, 'UPS 연결 복구')
    charge = float(data['battery.charge'])
    status = data['ups.status'].split()
    runtime = float(data.get('battery.runtime', 0)) / 60
    summary = f'배터리 {charge:g}%, 예상 지속시간 {runtime:g}분, 상태 {" ".join(status)}'
    low = charge < threshold
    if low:
        transition('low', True, f'UPS 배터리 경고: {summary}', True)
    else:
        state['low'] = False
    if 'OB' in status:
        transition('on_battery', True, f'정전: {summary}', True)
    elif 'OL' in status:
        transition('on_battery', False, f'상용 전원 복구: {summary}')
    week = (now.date() - dt.timedelta(days=now.weekday())).isoformat()
    if (now.weekday() > 0 or now.hour >= 9) and state.get('week') != week:
        send(f'주간 UPS 연결 정상: {summary}')
        state['week'] = week


def main():
    config_path, state_path, upsc, ups, threshold = sys.argv[1:]
    path = pathlib.Path(state_path)
    state = json.loads(path.read_text()) if path.exists() else {}
    url = pathlib.Path(config_path).read_text().strip()

    def save():
        tmp = path.with_suffix('.tmp')
        tmp.write_text(json.dumps(state))
        tmp.replace(path)

    now = dt.datetime.now(dt.timezone(dt.timedelta(hours=9)))

    def send(message):
        failures = state.get('send_failures', 0)
        # Back off to one attempt per 10 minutes after repeated failures;
        # pending messages are still delivered once Discord becomes reachable.
        if failures >= 20 and now.minute % 10:
            raise RuntimeError(f'Discord 전송 백오프 대기 중 (연속 {failures}회 실패)')
        request = urllib.request.Request(url, data=json.dumps({
            'content': f'[{socket.gethostname()}] {message}',
            'allowed_mentions': {'parse': []},
        }).encode(), headers={'Content-Type': 'application/json', 'User-Agent': 'UPS-monitor/1.0'})
        try:
            with urllib.request.urlopen(request, timeout=10):
                pass
        except Exception:
            state['send_failures'] = failures + 1
            raise RuntimeError(f'Discord notification failed (연속 {state["send_failures"]}회)') from None
        state['send_failures'] = 0

    try:
        output = subprocess.check_output([upsc, ups], timeout=10, stderr=subprocess.DEVNULL, text=True)
        data = dict(line.split(': ', 1) for line in output.splitlines() if ': ' in line)
        if not 0 <= float(data['battery.charge']) <= 100 or not data['ups.status'].strip():
            raise ValueError('Invalid UPS data')
        float(data.get('battery.runtime', 0))
    except (subprocess.SubprocessError, OSError, KeyError, ValueError):
        data = None
    try:
        observe(state, data, now, send, float(threshold))
    except RuntimeError as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
    finally:
        save()


if __name__ == '__main__':
    main()
