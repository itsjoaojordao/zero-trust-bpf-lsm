#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCENARIO="${1:?Usage: $0 {baseline|tetragon|tracee|apparmor}}"
case "$SCENARIO" in baseline|tetragon|tracee|apparmor) ;; *) echo "Invalid scenario: $SCENARIO" >&2; exit 2 ;; esac
sudo docker -H unix:///var/run/docker.sock exec zerotrust-container \
  python3 /opt/lab/bin/benchmark.py --scenario "$SCENARIO"
sudo docker -H unix:///var/run/docker.sock cp \
  "zerotrust-container:/opt/lab/public/${SCENARIO}-results.csv" \
  "$ROOT_DIR/results/${SCENARIO}/${SCENARIO}-results.csv"
