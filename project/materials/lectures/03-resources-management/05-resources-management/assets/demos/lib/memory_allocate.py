#!/usr/bin/env python3
import sys
import time

mib = int(sys.argv[1])
hold_seconds = float(sys.argv[2]) if len(sys.argv) > 2 else 0
chunks = []
time.sleep(0.5)
for allocated in range(1, mib + 1):
    chunk = bytearray(1024 * 1024)
    for offset in range(0, len(chunk), 4096):
        chunk[offset] = 1
    chunks.append(chunk)
    if allocated % 16 == 0:
        print(f"reached {allocated} MiB", flush=True)
print(f"allocated {mib} MiB", flush=True)
time.sleep(hold_seconds)
