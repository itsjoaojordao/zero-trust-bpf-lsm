#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
sudo apparmor_parser -r -W "$ROOT_DIR/configs/apparmor/zerotrust-lab"
sudo aa-status | grep -F zerotrust-lab
