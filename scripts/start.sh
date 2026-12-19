#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Start the core lab (pod + targets), optionally with extra lab components.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/start.sh [--with proxy|java|snmptraps]... [--no-wait] [-h|--help]

Starts ${POD} (MariaDB, server, frontend, agent, webhook sink) and the targets
${TARGET_CONTAINERS[*]}, then waits until the frontend is healthy.

  --with proxy      also start ${PROXY_CONTAINERS[*]} (module 09)
  --with java       also start ${JAVA_CONTAINERS[*]} (zbx-net only, no host port)
  --with snmptraps  also start ${SNMPTRAPS_CONTAINERS[*]} (127.0.0.1:${PORT_SNMPTRAPS}/udp)
  --no-wait         do not wait for health checks

--with can be repeated. The upgrade lab has its own script: labs/upgrade/upgrade-lab.sh
USAGE
}

for arg in "$@"; do
  [[ "${arg}" == -h || "${arg}" == --help ]] && { usage; exit 0; }
done
# Validate every option before touching anything.
parse_start_opts "$@"
extras=("${START_EXTRAS[@]}")

systemctl --user cat "${POD_SERVICE}" >/dev/null 2>&1 || die "lab not installed; run scripts/install.sh first"
for image in "${START_IMAGES[@]}"; do
  pull_if_missing "${image}"
done

log "Starting ${POD} (the first start creates the database schema, allow 1-3 minutes)"
systemctl --user start "${POD_SERVICE}"
for c in "${CORE_CONTAINERS[@]}"; do
  systemctl --user start "$(svc "${c}")"
done
for c in "${TARGET_CONTAINERS[@]}" "${extras[@]}"; do
  systemctl --user start "$(svc "${c}")"
done

if (( START_WAIT )); then
  for c in zbx-server zbx-web; do
    log "Waiting for ${c} to be healthy"
    wait_healthy "${c}" 420 || die "${c} is not healthy; see: podman logs ${c}"
  done
fi

cat <<INFO

Zabbix course lab is running.
  Frontend      http://127.0.0.1:${PORT_WEB}/   (Admin / zabbix until module 03)
  API           http://127.0.0.1:${PORT_WEB}/api_jsonrpc.php
  Server        127.0.0.1:${PORT_SERVER}  (zabbix_sender / external agents)
  Webhook sink  http://127.0.0.1:${PORT_SINK}/  (podman logs ${CORE_CONTAINERS[4]})
  Targets       ${TARGET_CONTAINERS[*]} (agent interface: DNS name, port 10050)
INFO
for c in "${extras[@]}"; do
  printf '  Extra         %s\n' "${c}"
done
printf '\nToolbox: scripts/toolbox.sh   Status: scripts/status.sh\n'
