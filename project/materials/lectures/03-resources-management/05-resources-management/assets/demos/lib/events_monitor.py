#!/usr/bin/env python3
import os
import select
import sys
import time

path = sys.argv[1]
fd = os.open(path, os.O_RDONLY)


def populated():
    os.lseek(fd, 0, os.SEEK_SET)
    fields = dict(line.split(maxsplit=1) for line in os.read(fd, 4096).decode().splitlines())
    return int(fields["populated"])


last = populated()
poller = select.poll()
poller.register(fd, select.POLLPRI)
print("MONITOR ready", flush=True)
seen = set()
deadline = time.monotonic() + 15
while len(seen) < 2:
    remaining = deadline - time.monotonic()
    if remaining <= 0:
        raise TimeoutError("Timed out waiting for populated 0/1 events")
    if not poller.poll(remaining * 1000):
        raise TimeoutError("No cgroup.events notification")
    current = populated()
    if current != last:
        print(f"EVENT populated={current}", flush=True)
        seen.add(current)
        last = current
if seen != {0, 1}:
    raise RuntimeError(f"Expected both populated states, got {sorted(seen)}")
