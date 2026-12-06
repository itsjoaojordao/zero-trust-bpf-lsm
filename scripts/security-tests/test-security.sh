#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-enforce}"
if [[ "$MODE" != enforce && "$MODE" != observe ]]; then
  echo "Usage: $0 {enforce|observe}" >&2; exit 2
fi
DOCKER=(sudo docker -H unix:///var/run/docker.sock exec zerotrust-container)
PASS=0; FAIL=0
check_allowed() {
  local label="$1"; shift
  if "${DOCKER[@]}" "$@" >/dev/null 2>&1; then
    echo "[PASS] $label"; ((PASS+=1))
  else
    echo "[FAIL] $label (expected success)"; ((FAIL+=1))
  fi
}
check_denied_or_observed() {
  local label="$1"; shift
  if [[ "$MODE" == enforce ]]; then
    if "${DOCKER[@]}" "$@" >/dev/null 2>&1; then
      echo "[FAIL] $label (operation was not blocked)"; ((FAIL+=1))
    else
      echo "[PASS] $label (blocked)"; ((PASS+=1))
    fi
  else
    if "${DOCKER[@]}" "$@" >/dev/null 2>&1; then
      echo "[PASS] $label (operation completed; verify Tracee event)"; ((PASS+=1))
    else
      echo "[FAIL] $label (expected operation to complete in observe mode)"; ((FAIL+=1))
    fi
  fi
}

check_allowed "authorized process execution" /opt/lab/bin/allowed.sh
check_denied_or_observed "unauthorized process execution" /opt/lab/bin/forbidden.sh
check_allowed "public file read" cat /opt/lab/public/data.txt
check_denied_or_observed "protected file read" cat /opt/lab/secure/secret.txt
check_allowed "public file write" sh -c 'echo test >> /opt/lab/public/security-test.tmp'
check_denied_or_observed "protected file write" sh -c 'echo test >> /opt/lab/secure/security-test.tmp'

sudo docker -H unix:///var/run/docker.sock exec zerotrust-container \
  rm -f /opt/lab/public/security-test.tmp /opt/lab/secure/security-test.tmp >/dev/null 2>&1 || true

echo "Results: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
