import datetime as dt
import runpy
from pathlib import Path

observe = runpy.run_path(str(Path(__file__).with_name('ups-notify.py')))['observe']
state, messages = {}, []
now = dt.datetime(2026, 12, 7, 9)


def sample(charge=100, status='OL', date=now):
    observe(state, {'battery.charge': str(charge), 'ups.status': status}, date, messages.append)


sample()
assert len(messages) == 1 and '주간' in messages[-1]
sample(80)
assert len(messages) == 1
sample(79, 'OB')
assert len(messages) == 3
sample(78, 'OB')
assert len(messages) == 3
sample(80)
assert len(messages) == 4
sample(79)
assert len(messages) == 5
for _ in range(4):
    observe(state, None, now, messages.append)
assert len(messages) == 6
sample()
assert len(messages) == 7
sample(date=now + dt.timedelta(days=7))
assert len(messages) == 8
print('UPS notification checks passed')
