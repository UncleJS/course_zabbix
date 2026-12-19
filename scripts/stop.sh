#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Stop every lab service (core pod, targets, optional labs, upgrade lab). Data is kept.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/stop.sh [-h|--help]

Stops the targets, the optional lab containers, the upgrade lab pod and the
core pod ${POD}. Volumes, secrets and images are kept.
USAGE
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  "") ;;
  *) usage >&2; die "unknown option: $1" ;;
esac

units=()
for c in "${PROXY_CONTAINERS[@]}" "${JAVA_CONTAINERS[@]}" "${SNMPTRAPS_CONTAINERS[@]}" \
         "${TARGET_CONTAINERS[@]}" "${UPG_CONTAINERS[@]}" "${CORE_CONTAINERS[@]}"; do
  units+=("$(svc "${c}")")
done
units+=("${UPG_POD_SERVICE}" "${POD_SERVICE}")

log "Stopping lab services"
for u in "${units[@]}"; do
  if systemctl --user is-active --quiet "${u}"; then
    systemctl --user stop "${u}"
  fi
done
log "Stopped (data volumes kept)"
