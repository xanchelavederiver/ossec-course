#!/usr/bin/env python3
import os
import sys
import time

trigger = sys.argv[1]
chunks = []
time.sleep(0.5)
for _ in range(64):
    chunk = bytearray(1024 * 1024)
    for offset in range(0, len(chunk), 4096):
        chunk[offset] = 1
    chunks.append(chunk)
print("allocated_initial=64 MiB", flush=True)
while not os.path.exists(trigger):
    time.sleep(0.05)
for _ in range(16):
    chunk = bytearray(1024 * 1024)
    for offset in range(0, len(chunk), 4096):
        chunk[offset] = 1
    chunks.append(chunk)
print("allocated_after_move=16 MiB", flush=True)
time.sleep(5)
