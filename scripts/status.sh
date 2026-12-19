#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Show the state of the lab services and containers.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/status.sh [--show-db-password] [-h|--help]

Lists the lab's systemd user units and containers (with health).

  --show-db-password  print the zabbix DB user's password (secret ${DB_SECRET});
                      only needed for database labs outside scripts/toolbox.sh
USAGE
}

show_pw=0
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  --show-db-password) show_pw=1 ;;
  "") ;;
  *) usage >&2; die "unknown option: $1" ;;
esac

if (( show_pw )); then
  podman secret inspect --showsecret --format '{{.SecretData}}' "${DB_SECRET}"
  exit 0
fi

echo "== systemd user units"
systemctl --user list-units --all --no-pager --plain --no-legend 'zbx-*' \
  | awk '{printf "  %-34s %-9s %s\n", $1, $3, $4}' || true
echo
echo "== containers (label ${LABEL})"
podman ps -a --filter "label=${LABEL}" \
  --format '  {{printf "%-20s" .Names}} {{printf "%-28s" .Status}} {{.Ports}}' || true
echo
echo "== pods"
podman pod ps --filter "label=${LABEL}" --format '  {{.Name}}  {{.Status}}  containers={{.NumberOfContainers}}' || true
echo
echo "Frontend: http://127.0.0.1:${PORT_WEB}/   Webhook sink: http://127.0.0.1:${PORT_SINK}/"
