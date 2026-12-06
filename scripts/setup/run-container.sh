#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-baseline}"
case "$MODE" in
  baseline|tetragon|tracee) SECURITY_OPT=(--security-opt apparmor=unconfined) ;;
  apparmor) SECURITY_OPT=(--security-opt apparmor=zerotrust-lab) ;;
  *) echo "Usage: $0 {baseline|tetragon|tracee|apparmor}" >&2; exit 2 ;;
esac
sudo docker -H unix:///var/run/docker.sock rm -f zerotrust-container >/dev/null 2>&1 || true
sudo docker -H unix:///var/run/docker.sock run -d \
  --name zerotrust-container \
  "${SECURITY_OPT[@]}" \
  zerotrust-lab:latest
sudo docker -H unix:///var/run/docker.sock exec zerotrust-container \
  cat /proc/self/attr/current
