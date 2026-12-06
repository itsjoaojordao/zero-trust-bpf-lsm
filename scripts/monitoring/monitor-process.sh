#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then
  echo "Usage: $0 PID OUTPUT.csv" >&2
  exit 2
fi
PID="$1"; OUTPUT="$2"
mkdir -p "$(dirname "$OUTPUT")"
printf 'timestamp,cpu_percent,rss_kib\n' > "$OUTPUT"
while kill -0 "$PID" 2>/dev/null; do
  TS="$(date --iso-8601=seconds)"
  VALUES="$(ps -p "$PID" -o %cpu=,rss= --no-headers | awk '{$1=$1; print $1 "," $2}')"
  [[ -n "$VALUES" ]] && printf '%s,%s\n' "$TS" "$VALUES" >> "$OUTPUT"
  sleep 1
done
