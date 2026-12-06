#!/usr/bin/env bash
set -euo pipefail
sudo docker -H unix:///var/run/docker.sock rm -f zerotrust-container tracee >/dev/null 2>&1 || true
sudo tetra tracingpolicy delete forbidden-exec-enforce >/dev/null 2>&1 || true
sudo tetra tracingpolicy delete file-access-enforce >/dev/null 2>&1 || true
echo "Containers removed and Tetragon policies deleted."
echo "The AppArmor profile remains loaded; unload it manually only if no longer needed."
