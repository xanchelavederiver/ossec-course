#!/usr/bin/env python3
import sys
import time

path = sys.argv[1] + "/cpu.stat"
seconds = float(sys.argv[2])
keys = ("usage_usec", "nr_throttled", "throttled_usec")


def sample():
    with open(path, encoding="utf-8") as stream:
        fields = dict(line.split() for line in stream if line.strip())
    return time.monotonic_ns(), {key: int(fields[key]) for key in keys}


start_ns, before = sample()
time.sleep(seconds)
end_ns, after = sample()
wall_usec = (end_ns - start_ns) // 1000
usage_delta = after["usage_usec"] - before["usage_usec"]
print(f"wall_usec={wall_usec}")
print(f"usage_delta_usec={usage_delta}")
print(f"cpu_percent={100 * usage_delta / wall_usec:.2f}")
print(f"nr_throttled_delta={after['nr_throttled'] - before['nr_throttled']}")
print(f"throttled_usec_delta={after['throttled_usec'] - before['throttled_usec']}")
if usage_delta <= 0 or after["nr_throttled"] == before["nr_throttled"]:
    raise SystemExit("Expected CPU consumption and throttling during the measurement")
