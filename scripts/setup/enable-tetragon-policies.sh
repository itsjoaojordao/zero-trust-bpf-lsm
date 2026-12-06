#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

sudo tetra status
sudo tetra tracingpolicy add "$ROOT_DIR/configs/tetragon/forbidden-exec-enforce.yaml" --mode enforce
sudo tetra tracingpolicy add "$ROOT_DIR/configs/tetragon/file-access-enforce.yaml" --mode enforce
sudo tetra tracingpolicy list
