#!/usr/bin/env bash
set -euo pipefail
if [[ $# -lt 2 ]]; then
  echo "Usage: $0 OUTPUT.csv CONTAINER [CONTAINER ...]" >&2
  exit 2
fi
OUTPUT="$1"; shift
mkdir -p "$(dirname "$OUTPUT")"
printf 'timestamp,container,cpu_percent,memory_usage,memory_percent\n' > "$OUTPUT"
while true; do
  TS="$(date --iso-8601=seconds)"
  for CONTAINER in "$@"; do
    LINE="$(sudo docker -H unix:///var/run/docker.sock stats --no-stream \
      --format '{{.Name}},{{.CPUPerc}},{{.MemUsage}},{{.MemPerc}}' "$CONTAINER" 2>/dev/null || true)"
    if [[ -n "$LINE" ]]; then
      printf '%s,%s\n' "$TS" "$LINE" >> "$OUTPUT"
    fi
  done
  sleep 1
done
