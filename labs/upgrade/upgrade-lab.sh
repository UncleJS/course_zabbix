#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Module 11 upgrade rehearsal: run a Zabbix 7.0 stack in pod zbx-upg, back it
# up, then switch it to 8.0 and let the server upgrade the database schema.
# The base units always say 7.0; the switch to 8.0 is a Quadlet drop-in
# (<unit>.container.d/image.conf) rendered from the tag recorded in the state dir.
# shellcheck disable=SC2016  # db_bash snippets are single-quoted on purpose: they expand in the container
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: labs/upgrade/upgrade-lab.sh <command> [-h|--help]

Commands (run them in this order):
  start     start pod ${UPG_POD} on Zabbix ${ZBX_UPG_FROM_TAG#alpine-} (frontend http://127.0.0.1:${PORT_UPG_WEB}/)
  backup    dump the zabbix database to the zbx-backup volume as
            /backup/zbx-upg-<version>-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz, check it, and
            (before the upgrade) record it as the rollback point
  upgrade   needs a recorded backup; stop server + frontend, switch both to ${ZBX_TAG}
            with Quadlet drop-ins, start them, follow the schema upgrade
  status    show the running versions, the recorded rollback point and the backups
  rollback  remove the drop-ins (back to ${ZBX_UPG_FROM_TAG#alpine-}) and restore exactly the
            recorded pre-upgrade backup
  stop      stop the rehearsal pod (data kept)
  reset     stop, delete the rehearsal database, the recorded state and the drop-ins

State (version, rollback point): ${UPG_STATE_DIR}
Requires scripts/install.sh to have been run (units, secrets, zbx-backup volume).
USAGE
}

UNIT_SERVER="${QUADLET_DEST}/zbx-upg-server.container"
UNIT_WEB="${QUADLET_DEST}/zbx-upg-web.container"
REPO_UNITS="${REPO_ROOT}/labs/upgrade/quadlet"

need_install() {
  [[ -f "${UNIT_SERVER}" ]] || die "upgrade lab units not installed; run scripts/install.sh"
}

# Tag the rehearsal runs on: the recorded one, or the 7.0 starting point.
current_tag() {
  if [[ -s "${UPG_TAG_FILE}" ]]; then cat "${UPG_TAG_FILE}"; else printf '%s\n' "${ZBX_UPG_FROM_TAG}"; fi
}

# Effective Image= of an installed unit: its drop-in wins over the base unit.
current_image() { # $1 unit file
  local dropin="${1}.d/image.conf"
  if [[ -f "${dropin}" ]]; then
    sed -n 's/^Image=//p' "${dropin}" | tail -n 1
  else
    sed -n 's/^Image=//p' "$1" | tail -n 1
  fi
}

# Bring the drop-ins in line with the recorded state and reload if they changed.
sync_dropins() {
  if upg_apply_dropins; then
    systemctl --user daemon-reload
  fi
}

db_running() {
  [[ "$(podman container inspect --format '{{.State.Running}}' zbx-upg-mariadb 2>/dev/null)" == "true" ]] \
    || die "zbx-upg-mariadb is not running; run: $0 start"
}

# Run a bash snippet in the DB container with pipefail. The zabbix password comes
# from the container environment (Podman secret) via MYSQL_PWD, never argv.
db_bash() { # $1 script, $2.. positional args for it
  local script="$1"
  shift
  podman exec zbx-upg-mariadb bash -o errexit -o nounset -o pipefail -c \
    "export MYSQL_PWD=\"\${MARIADB_PASSWORD}\"; ${script}" bash "$@"
}

# A usable dump: a valid gzip stream whose last line is mariadb-dump's trailer.
verify_backup() { # $1 path inside the container
  db_bash '[[ -s "$1" ]] && gzip -t "$1" && gunzip -c "$1" | tail -n 1 | grep -q "^-- Dump completed"' "$1"
}

wait_log() { # $1 container, $2 success regex, $3 failure regex, $4 timeout seconds
  local waited=0 logs
  while (( waited < $4 )); do
    logs="$(podman logs "$1" 2>&1 || true)"
    if grep -Eq "$3" <<<"${logs}"; then
      return 2
    fi
    if grep -Eq "$2" <<<"${logs}"; then
      return 0
    fi
    if [[ "$(podman inspect --format '{{.State.Health.Status}}' "$1" 2>/dev/null || true)" == "healthy" ]]; then
      return 0
    fi
    sleep 5
    waited=$((waited + 5))
  done
  return 1
}

cmd_start() {
  need_install
  sync_dropins
  pull_if_missing "${MARIADB_IMAGE}"
  pull_if_missing "$(current_image "${UNIT_SERVER}")"
  pull_if_missing "$(current_image "${UNIT_WEB}")"
  log "Starting ${UPG_POD} with $(current_image "${UNIT_SERVER}")"
  systemctl --user start "${UPG_POD_SERVICE}"
  for c in "${UPG_CONTAINERS[@]}"; do
    systemctl --user start "$(svc "${c}")"
  done
  wait_healthy zbx-upg-server 600 || die "zbx-upg-server not healthy; see: podman logs zbx-upg-server"
  wait_healthy zbx-upg-web 300 || die "zbx-upg-web not healthy; see: podman logs zbx-upg-web"
  log "Rehearsal frontend: http://127.0.0.1:${PORT_UPG_WEB}/ (Admin / zabbix)"
}

cmd_backup() {
  db_running
  local tag file
  tag="$(current_tag)"
  file="/backup/zbx-upg-${tag#alpine-}-$(date -u '+%Y-%m-%d_%H-%M-%S')-utc.sql.gz"
  log "Dumping database zabbix (Zabbix ${tag#alpine-}) to zbx-backup:${file}"
  # Write to .part first: a failed or partial dump never gets the final name.
  if ! db_bash 'mariadb-dump -u zabbix --single-transaction --quick --triggers --no-tablespaces zabbix \
                  | gzip -c > "$1.part" && mv "$1.part" "$1"' "${file}"; then
    db_bash 'rm -f "$1.part"' "${file}" || true
    die "backup failed; nothing was recorded (see the error above)"
  fi
  verify_backup "${file}" || die "backup ${file} is damaged (gzip test or '-- Dump completed' trailer failed)"
  podman exec zbx-upg-mariadb ls -l "${file}"
  if [[ "${tag}" == "${ZBX_UPG_FROM_TAG}" ]]; then
    mkdir -p "${UPG_STATE_DIR}"
    printf '%s\n' "${file}" > "${UPG_BACKUP_FILE}"
    log "Backup verified and recorded as the rollback point"
  else
    log "Backup verified (taken on ${tag}; the rollback point stays $(cat "${UPG_BACKUP_FILE}" 2>/dev/null || echo none))"
  fi
}

cmd_upgrade() {
  need_install
  local from to_server to_web backup rc
  from="$(current_image "${UNIT_SERVER}")"
  to_server="${ZBX_SERVER_IMAGE}"
  to_web="${ZBX_WEB_IMAGE}"
  if [[ "$(current_tag)" == "${ZBX_TAG}" ]]; then
    log "Already on ${to_server}; nothing to do (use 'rollback' or 'reset' to start over)"
    return 0
  fi
  db_running
  [[ -s "${UPG_BACKUP_FILE}" ]] || die "no backup recorded for this rehearsal; run: $0 backup"
  backup="$(cat "${UPG_BACKUP_FILE}")"
  verify_backup "${backup}" || die "recorded backup ${backup} is missing or damaged; run: $0 backup"
  log "Rollback point: ${backup}"
  pull_if_missing "${to_server}"
  pull_if_missing "${to_web}"

  log "Stopping frontend and server (database keeps running)"
  systemctl --user stop "$(svc zbx-upg-web)" "$(svc zbx-upg-server)"

  log "Switching ${from} -> ${to_server} (drop-ins in ${QUADLET_DEST})"
  mkdir -p "${UPG_STATE_DIR}"
  printf '%s\n' "${ZBX_TAG}" > "${UPG_TAG_FILE}"
  sync_dropins

  systemctl --user start "$(svc zbx-upg-server)"
  log "Waiting for the database upgrade (podman logs -f zbx-upg-server to watch)"
  rc=0
  wait_log zbx-upg-server 'database upgrade fully completed|server #0 started' \
    'database upgrade failed' 900 || rc=$?
  case "${rc}" in
    0) ;;
    2) die "the database upgrade failed; check: podman logs zbx-upg-server (then: $0 rollback)" ;;
    *) die "no upgrade or start message after 900 s; check: podman logs zbx-upg-server" ;;
  esac
  podman logs zbx-upg-server 2>&1 | grep -E 'Starting Zabbix Server|current database version|required mandatory version|starting automatic database upgrade|database upgrade fully completed' || true
  wait_healthy zbx-upg-server 300 || die "zbx-upg-server not healthy after upgrade"
  systemctl --user start "$(svc zbx-upg-web)"
  wait_healthy zbx-upg-web 300 || die "zbx-upg-web not healthy after upgrade"
  log "Upgrade finished: http://127.0.0.1:${PORT_UPG_WEB}/"
}

cmd_rollback() {
  need_install
  db_running
  local file
  [[ -s "${UPG_BACKUP_FILE}" ]] || die "no pre-upgrade backup recorded; nothing to roll back to"
  file="$(cat "${UPG_BACKUP_FILE}")"
  # Check the dump before anything is dropped.
  verify_backup "${file}" || die "recorded backup ${file} is missing or damaged; the database was not touched"
  log "Rolling back to ${ZBX_UPG_FROM_TAG} with ${file}"
  systemctl --user stop "$(svc zbx-upg-web)" "$(svc zbx-upg-server)"
  # Units copied by an older version of this script may have an edited Image= line.
  cp "${REPO_UNITS}/zbx-upg-server.container" "${REPO_UNITS}/zbx-upg-web.container" "${QUADLET_DEST}/"
  rm -f "${UPG_TAG_FILE}"
  upg_apply_dropins || true
  systemctl --user daemon-reload
  # Drop and recreate the database (the zabbix user owns it), then load the dump.
  db_bash 'mariadb -u zabbix -e "DROP DATABASE IF EXISTS zabbix; CREATE DATABASE zabbix CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;" \
           && gunzip -c "$1" | mariadb -u zabbix zabbix' "${file}" \
    || die "restore of ${file} failed; the database is incomplete. Fix the cause and run: $0 rollback"
  systemctl --user start "$(svc zbx-upg-server)"
  wait_healthy zbx-upg-server 300 || die "zbx-upg-server not healthy after rollback"
  systemctl --user start "$(svc zbx-upg-web)"
  wait_healthy zbx-upg-web 300 || die "zbx-upg-web not healthy after rollback"
  log "Rolled back to $(current_image "${UNIT_SERVER}"): http://127.0.0.1:${PORT_UPG_WEB}/"
}

cmd_status() {
  printf 'Server image : %s\n' "$(current_image "${UNIT_SERVER}" 2>/dev/null || echo 'not installed')"
  printf 'Web image    : %s\n' "$(current_image "${UNIT_WEB}" 2>/dev/null || echo 'not installed')"
  printf 'Recorded tag : %s\n' "$(current_tag)"
  printf 'Rollback to  : %s\n' "$(cat "${UPG_BACKUP_FILE}" 2>/dev/null || echo 'none (run backup)')"
  podman ps -a --filter "pod=${UPG_POD}" --format '  {{printf "%-18s" .Names}} {{.Status}}' 2>/dev/null || true
  if podman container exists zbx-upg-mariadb; then
    echo "Backups in zbx-backup:"
    podman exec zbx-upg-mariadb sh -c 'ls -l /backup/ 2>/dev/null | tail -n +2' || true
  fi
}

cmd_stop() {
  for c in zbx-upg-web zbx-upg-server zbx-upg-mariadb; do
    systemctl --user stop "$(svc "${c}")" 2>/dev/null || true
  done
  systemctl --user stop "${UPG_POD_SERVICE}" 2>/dev/null || true
  log "Rehearsal pod stopped"
}

cmd_reset() {
  need_install
  cmd_stop
  podman volume rm --force zbx-upg-mariadb-data >/dev/null 2>&1 || true
  rm -rf "${UPG_STATE_DIR}"
  cp "${REPO_UNITS}"/zbx-upg* "${QUADLET_DEST}/"
  upg_apply_dropins || true
  systemctl --user daemon-reload
  log "Reset to $(current_image "${UNIT_SERVER}"); run: $0 start"
}

case "${1:-}" in
  start) cmd_start ;;
  backup) cmd_backup ;;
  upgrade) cmd_upgrade ;;
  rollback) cmd_rollback ;;
  status) cmd_status ;;
  stop) cmd_stop ;;
  reset) cmd_reset ;;
  -h|--help) usage ;;
  *) usage >&2; exit 2 ;;
esac
