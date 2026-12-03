#!/usr/bin/env python3
import os
import sys
import threading
import time

trigger = sys.argv[1]
threads = [threading.Thread(target=time.sleep, args=(8,)) for _ in range(3)]
for thread in threads:
    thread.start()
print(f"threads_ready={len(threads) + 1}", flush=True)
while not os.path.exists(trigger):
    time.sleep(0.05)
try:
    extra = threading.Thread(target=time.sleep, args=(1,))
    extra.start()
    print("new_thread=created", flush=True)
except RuntimeError as error:
    print(f"new_thread=RuntimeError: {error}", flush=True)
for thread in threads:
    thread.join()
