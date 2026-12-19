#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Run the toolbox (curl, jq, mariadb client, snmp tools, zapi) inside the core pod.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/toolbox.sh [command [args...]]

Runs ${TOOLBOX_IMAGE} in pod ${POD}: 127.0.0.1:8080 is the frontend/API and
127.0.0.1:3306 is MariaDB. The zabbix DB password is in MYSQL_PWD, the
backup volume is mounted at /backup. Without a command you get a bash shell.

Examples:
  scripts/toolbox.sh zapi apiinfo.version
  scripts/toolbox.sh zapi host.get '{"output":["hostid","host"]}'
  scripts/toolbox.sh mariadb -h 127.0.0.1 -u zabbix zabbix -e 'SELECT COUNT(*) FROM hosts;'
  ZBX_PASSWORD=newpass scripts/toolbox.sh zapi problem.get '{}'

Environment passed through when set: ZBX_USER, ZBX_PASSWORD, ZBX_TOKEN.
USAGE
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac

podman pod exists "${POD}" || die "pod ${POD} is not running; run scripts/start.sh"

tty_args=(-i)
[[ -t 0 && -t 1 ]] && tty_args=(-it)
env_args=()
for v in ZBX_USER ZBX_PASSWORD ZBX_TOKEN; do
  [[ -n "${!v:-}" ]] && env_args+=(-e "${v}")  # name only: podman copies the value from our env
done
[[ $# -eq 0 ]] && set -- bash

exec podman run --rm "${tty_args[@]}" --pod "${POD}" --label "${LABEL}" \
  --secret "${DB_SECRET},type=env,target=MYSQL_PWD" \
  -v zbx-backup:/backup "${env_args[@]}" "${TOOLBOX_IMAGE}" "$@"
