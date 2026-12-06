#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOCKET="/var/run/docker.sock"

if ! sudo test -S "$SOCKET"; then
  echo "Docker socket not found at $SOCKET" >&2
  exit 1
fi

if sudo docker -H "unix://$SOCKET" inspect tracee >/dev/null 2>&1; then
  echo "A container named 'tracee' already exists. Stop/remove it first." >&2
  exit 1
fi

sudo docker -H "unix://$SOCKET" run -d \
  --name tracee \
  --restart unless-stopped \
  --pid=host \
  --cgroupns=host \
  --privileged \
  -v /etc/os-release:/etc/os-release-host:ro \
  -v /var/run:/var/run:ro \
  -v "$ROOT_DIR/configs/tracee/tracee-config.yaml:/tracee-config.yaml:ro" \
  --log-driver json-file \
  --log-opt max-size=10m \
  --log-opt max-file=3 \
  aquasec/tracee:0.24.1 \
  --config /tracee-config.yaml \
  --events sched_process_exec,security_file_open,vfs_read,vfs_write \
  --scope container \
  --output json \
  --output option:parse-arguments
