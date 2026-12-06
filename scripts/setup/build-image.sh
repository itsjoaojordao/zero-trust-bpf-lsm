#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
sudo docker -H unix:///var/run/docker.sock build -t zerotrust-lab:latest "$ROOT_DIR"
