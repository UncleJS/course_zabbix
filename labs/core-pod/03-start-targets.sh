#!/usr/bin/env bash
set -euo pipefail

run_target() {
  local name="$1"
  local host_port="$2"

  podman run -d --replace \
    --name "$name" \
    -p "$host_port":10050 \
    -e ZBX_HOSTNAME="$name" \
    -e ZBX_SERVER_HOST=host.containers.internal,127.0.0.1 \
    -e ZBX_SERVER_ACTIVE=host.containers.internal:12202 \
    docker.io/zabbix/zabbix-agent2:alpine-7.0-latest
}

run_target zbx-target-linux-a 12205
run_target zbx-target-linux-b 12206
run_target zbx-target-linux-c 12207

echo "Target containers started"