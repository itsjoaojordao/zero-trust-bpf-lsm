#!/usr/bin/env bash
set -euo pipefail
sudo tetra tracingpolicy delete forbidden-exec-enforce || true
sudo tetra tracingpolicy delete file-access-enforce || true
sudo tetra tracingpolicy list
