#!/usr/bin/env bash
set -euo pipefail

podman rm -f zbx-target-linux-a zbx-target-linux-b zbx-target-linux-c >/dev/null 2>&1 || true
podman pod rm -f zbx-core >/dev/null 2>&1 || true
echo "Destroyed core lab resources"