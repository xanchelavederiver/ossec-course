#!/usr/bin/env bash
set -uo pipefail
output=$1
url=$2

for attempt in 1 2 3 4 5; do
  curl --fail --location --silent --show-error --retry 5 \
    --connect-timeout 30 --speed-limit 1024 --speed-time 30 \
    --continue-at - --output "$output" "$url"
  rc=$?
  if (( rc == 0 || rc == 22 )); then
    exit "$rc"
  fi
  sleep "$attempt"
done
exit "$rc"
