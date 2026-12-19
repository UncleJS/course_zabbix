#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Shared names for the course_zabbix lab scripts. Sourced by every script in
# scripts/ and labs/*/. This file is the single source of truth for names,
# image tags and ports.

# shellcheck disable=SC2034  # variables are used by the scripts that source this file

set -euo pipefail

# --- Paths ---------------------------------------------------------------------
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QUADLET_SRC="${REPO_ROOT}/quadlet"
# Lab units that install.sh also copies (they are only started on demand).
LAB_QUADLET_SRCS=(
  "${REPO_ROOT}/labs/proxy/quadlet"
  "${REPO_ROOT}/labs/upgrade/quadlet"
  "${REPO_ROOT}/labs/advanced-topologies/quadlet"
)
# All units live in their own subfolder so uninstall can find them reliably.
QUADLET_DEST="${HOME}/.config/containers/systemd/course-zabbix"
STATE_DIR="${HOME}/.local/state/course-zabbix"
PULLED_LIST="${STATE_DIR}/pulled-images.txt"
# Upgrade rehearsal state (kept with the volumes; removed by reset or uninstall --purge).
UPG_STATE_DIR="${STATE_DIR}/upgrade"
UPG_TAG_FILE="${UPG_STATE_DIR}/tag"            # Zabbix tag the rehearsal runs on (absent = ZBX_UPG_FROM_TAG)
UPG_BACKUP_FILE="${UPG_STATE_DIR}/pre-upgrade-backup"  # path in zbx-backup of the backup to roll back to
UPG_DROPIN_UNITS=(zbx-upg-server zbx-upg-web)

# --- Labels and prefixes ---------------------------------------------------------
LABEL_KEY="io.course-zabbix"
LABEL="${LABEL_KEY}=true"
PREFIX="zbx-"

# --- Images --------------------------------------------------------------------
ZBX_TAG="alpine-8.0.0"
ZBX_UPG_FROM_TAG="alpine-7.0.32"
MARIADB_IMAGE="docker.io/library/mariadb:11.8"
ZBX_SERVER_IMAGE="docker.io/zabbix/zabbix-server-mysql:${ZBX_TAG}"
ZBX_WEB_IMAGE="docker.io/zabbix/zabbix-web-nginx-mysql:${ZBX_TAG}"
ZBX_AGENT2_IMAGE="docker.io/zabbix/zabbix-agent2:${ZBX_TAG}"
ZBX_PROXY_IMAGE="docker.io/zabbix/zabbix-proxy-sqlite3:${ZBX_TAG}"
ZBX_JAVA_IMAGE="docker.io/zabbix/zabbix-java-gateway:${ZBX_TAG}"
ZBX_SNMPTRAPS_IMAGE="docker.io/zabbix/zabbix-snmptraps:${ZBX_TAG}"
ZBX_UPG_SERVER_IMAGE="docker.io/zabbix/zabbix-server-mysql:${ZBX_UPG_FROM_TAG}"
ZBX_UPG_WEB_IMAGE="docker.io/zabbix/zabbix-web-nginx-mysql:${ZBX_UPG_FROM_TAG}"
PYTHON_BASE_IMAGE="docker.io/library/python:3.14-alpine"
ALPINE_BASE_IMAGE="docker.io/library/alpine:3.25"

# Images the core stack needs (pulled by install.sh).
CORE_PULL_IMAGES=(
  "${MARIADB_IMAGE}"
  "${ZBX_SERVER_IMAGE}"
  "${ZBX_WEB_IMAGE}"
  "${ZBX_AGENT2_IMAGE}"
)
# Images only the optional labs need (pulled on first use).
LAB_PULL_IMAGES=(
  "${ZBX_PROXY_IMAGE}"
  "${ZBX_JAVA_IMAGE}"
  "${ZBX_SNMPTRAPS_IMAGE}"
  "${ZBX_UPG_SERVER_IMAGE}"
  "${ZBX_UPG_WEB_IMAGE}"
)
BASE_IMAGES=(
  "${PYTHON_BASE_IMAGE}"
  "${ALPINE_BASE_IMAGE}"
)

# Images built from containers/ (name -> build context).
SINK_IMAGE="localhost/zbx-webhook-sink:latest"
TOOLBOX_IMAGE="localhost/zbx-toolbox:latest"
TARGET_NOISY_IMAGE="localhost/zbx-target-noisy:latest"
declare -A BUILD_CONTEXTS=(
  ["${SINK_IMAGE}"]="${REPO_ROOT}/containers/webhook-sink"
  ["${TOOLBOX_IMAGE}"]="${REPO_ROOT}/containers/toolbox"
  ["${TARGET_NOISY_IMAGE}"]="${REPO_ROOT}/containers/target"
)

# --- Pods, containers, services --------------------------------------------------
POD="zbx-core"
POD_SERVICE="zbx-core-pod.service"
UPG_POD="zbx-upg"
UPG_POD_SERVICE="zbx-upg-pod.service"
NETWORK="zbx-net"
NETWORK_SERVICE="zbx-net-network.service"
NETWORK_SUBNET="10.89.120.0/24"
POD_IP="10.89.120.10"

CORE_CONTAINERS=(zbx-mariadb zbx-server zbx-web zbx-agent zbx-webhook-sink)
TARGET_CONTAINERS=(zbx-target-a zbx-target-b zbx-target-c)
PROXY_CONTAINERS=(zbx-proxy-a zbx-proxy-b)
JAVA_CONTAINERS=(zbx-java-gateway)
SNMPTRAPS_CONTAINERS=(zbx-snmptraps)
UPG_CONTAINERS=(zbx-upg-mariadb zbx-upg-server zbx-upg-web)

VOLUMES=(zbx-mariadb-data zbx-backup zbx-snmptraps-data zbx-upg-mariadb-data)
# Volumes holding a MariaDB data directory initialised with the secrets below.
DB_VOLUMES=(zbx-mariadb-data zbx-upg-mariadb-data)
SECRETS=(zbx-db-password zbx-db-root-password)
DB_SECRET="zbx-db-password"
DB_ROOT_SECRET="zbx-db-root-password"

# --- Ports (host side, published on 127.0.0.1 only) ----------------------------------
PORT_WEB=12200
PORT_SERVER=12202
PORT_SINK=12209
PORT_SNMPTRAPS=12210
# 12211 is reserved for the Java gateway but not published: zbx-server reaches it on zbx-net.
PORT_UPG_WEB=12212

# --- Helpers -----------------------------------------------------------------------
log()  { printf '[%s] %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S')" "$*"; }
warn() { printf '[%s] WARN: %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S')" "$*" >&2; }
die()  { printf '[%s] ERROR: %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S')" "$*" >&2; exit 1; }

# in_list <needle> <items...>: true if needle equals one of the items.
in_list() {
  local needle="$1" item
  shift
  for item in "$@"; do
    [[ "${item}" == "${needle}" ]] && return 0
  done
  return 1
}

# service name for a container unit
svc() { printf '%s.service' "$1"; }

# Pull an image if it is missing and remember that this repo pulled it, so
# uninstall.sh only removes third-party images the repo brought in.
pull_if_missing() {
  local image="$1"
  if podman image exists "${image}"; then
    return 0
  fi
  log "Pulling ${image}"
  podman pull --quiet "${image}" >/dev/null
  mkdir -p "${STATE_DIR}"
  grep -qxF "${image}" "${PULLED_LIST}" 2>/dev/null || printf '%s\n' "${image}" >> "${PULLED_LIST}"
}

# Wait until a container reports "healthy" (or until timeout seconds pass).
wait_healthy() {
  local name="$1" timeout="${2:-300}" waited=0 status
  while (( waited < timeout )); do
    status="$(podman inspect --format '{{.State.Health.Status}}' "${name}" 2>/dev/null || true)"
    if [[ "${status}" == "healthy" ]]; then
      return 0
    fi
    sleep 5
    waited=$((waited + 5))
  done
  return 1
}

# Every image the units may reference (used by install.sh to catch tag drift).
known_images() {
  printf '%s\n' "${CORE_PULL_IMAGES[@]}" "${LAB_PULL_IMAGES[@]}" "${!BUILD_CONTEXTS[@]}"
}

# Options shared by start.sh and restart.sh. Sets START_EXTRAS (container names),
# START_IMAGES (images to pull for them) and START_WAIT. Dies on a bad option.
parse_start_opts() {
  START_EXTRAS=()
  START_IMAGES=()
  START_WAIT=1
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --with)
        [[ $# -ge 2 ]] || die "--with needs a value (proxy|java|snmptraps)"
        case "$2" in
          proxy) START_EXTRAS+=("${PROXY_CONTAINERS[@]}"); START_IMAGES+=("${ZBX_PROXY_IMAGE}") ;;
          java) START_EXTRAS+=("${JAVA_CONTAINERS[@]}"); START_IMAGES+=("${ZBX_JAVA_IMAGE}") ;;
          snmptraps) START_EXTRAS+=("${SNMPTRAPS_CONTAINERS[@]}"); START_IMAGES+=("${ZBX_SNMPTRAPS_IMAGE}") ;;
          *) die "unknown --with value: $2 (use proxy, java or snmptraps)" ;;
        esac
        shift 2 ;;
      --with=*) set -- --with "${1#--with=}" "${@:2}" ;;
      --no-wait) START_WAIT=0; shift ;;
      *) die "unknown option: $1 (see scripts/start.sh --help)" ;;
    esac
  done
}

# Upgrade rehearsal: write (or remove) the Quadlet drop-ins that switch
# zbx-upg-server/zbx-upg-web to the tag recorded in UPG_TAG_FILE. The base units
# always stay on ZBX_UPG_FROM_TAG, so install.sh can copy them again safely.
# Returns 0 if a drop-in changed (caller must daemon-reload), 1 if nothing changed.
upg_apply_dropins() {
  local tag="" unit dir conf image want changed=1
  [[ -s "${UPG_TAG_FILE}" ]] && tag="$(<"${UPG_TAG_FILE}")"
  [[ "${tag}" == "${ZBX_UPG_FROM_TAG}" ]] && tag=""
  for unit in "${UPG_DROPIN_UNITS[@]}"; do
    dir="${QUADLET_DEST}/${unit}.container.d"
    conf="${dir}/image.conf"
    if [[ -z "${tag}" ]]; then
      if [[ -e "${dir}" ]]; then
        rm -rf "${dir}"
        changed=0
      fi
      continue
    fi
    case "${unit}" in
      zbx-upg-server) image="docker.io/zabbix/zabbix-server-mysql:${tag}" ;;
      zbx-upg-web) image="docker.io/zabbix/zabbix-web-nginx-mysql:${tag}" ;;
    esac
    want="$(printf '# Written by labs/upgrade/upgrade-lab.sh from %s; do not edit.\n[Container]\nImage=%s\n' \
      "${UPG_TAG_FILE}" "${image}")"
    if [[ ! -f "${conf}" || "$(<"${conf}")" != "${want}" ]]; then
      mkdir -p "${dir}"
      printf '%s\n' "${want}" > "${conf}"
      changed=0
    fi
  done
  return "${changed}"
}

require_podman() {
  command -v podman >/dev/null 2>&1 || die "podman is not installed"
  [[ "$(podman info --format '{{.Host.Security.Rootless}}')" == "true" ]] \
    || die "podman must run rootless (do not use sudo)"
  systemctl --user show-environment >/dev/null 2>&1 \
    || die "no systemd user session (try: loginctl enable-linger \"\$USER\" and log in again)"
}
