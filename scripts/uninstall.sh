#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Remove everything the lab created. Volumes and Quadlet units are kept unless
# --purge / --remove-quadlets are given. Ends with a leftover check.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/uninstall.sh [--purge] [--remove-quadlets] [-h|--help]

Default: stops all lab services, removes containers, pods, the ${NETWORK} network,
the images built by the lab and the third-party images the lab recorded as
pulled (not if another container or another Quadlet unit uses them).

  --purge            also remove the volumes (${VOLUMES[*]}), the secrets
                     (${SECRETS[*]} and any other zbx-* secret), the upgrade rehearsal state and drop-ins,
                     and ${STATE_DIR}
  --remove-quadlets  also remove ${QUADLET_DEST} and run daemon-reload

Kept without flags: volumes (all lab data), the secrets the databases in those
volumes were created with, the upgrade rehearsal state, the record of pulled
images that were not removed, and the installed Quadlet units.
Exit code is non-zero if something that should be gone is still there.
USAGE
}

purge=0
remove_quadlets=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --purge) purge=1 ;;
    --remove-quadlets) remove_quadlets=1 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

# --- 1. services ---------------------------------------------------------------------
scripts/stop.sh
all_containers=("${CORE_CONTAINERS[@]}" "${TARGET_CONTAINERS[@]}" "${PROXY_CONTAINERS[@]}"
                "${JAVA_CONTAINERS[@]}" "${SNMPTRAPS_CONTAINERS[@]}" "${UPG_CONTAINERS[@]}")
for u in "${NETWORK_SERVICE}" $(printf '%s-volume.service ' "${VOLUMES[@]}"); do
  systemctl --user stop "${u}" 2>/dev/null || true
done
systemctl --user reset-failed 'zbx-*' 2>/dev/null || true

# --- 2. containers and pods -------------------------------------------------------------
for c in "${all_containers[@]}"; do
  podman rm --force --ignore "${c}" >/dev/null
done
# Anything else carrying our label (toolbox runs, build containers).
mapfile -t labelled < <(podman ps -aq --filter "label=${LABEL}")
(( ${#labelled[@]} )) && podman rm --force "${labelled[@]}" >/dev/null
for p in "${POD}" "${UPG_POD}"; do
  podman pod rm --force --ignore "${p}" >/dev/null
done
log "Removed containers and pods"

# --- 3. network and secrets -----------------------------------------------------------
podman network rm --force "${NETWORK}" >/dev/null 2>&1 || true
log "Removed network ${NETWORK}"
# The secrets belong to the data: the databases in the kept volumes only accept them.
if (( purge )); then
  # The DB secrets plus any zbx-* secret made during the course (e.g. zbx-target-c-psk, module 07).
  mapfile -t purge_secrets < <( { printf '%s\n' "${SECRETS[@]}"; podman secret ls --format '{{.Name}}' | grep -E '^zbx-' || true; } | sort -u)
  for s in "${purge_secrets[@]}"; do
    podman secret rm --ignore "${s}" >/dev/null 2>&1 || true
  done
  log "Removed secrets ${purge_secrets[*]}"
else
  log "Kept secrets (the kept database volumes need them; --purge deletes both): ${SECRETS[*]}"
fi

# --- 4. images ----------------------------------------------------------------------------
for image in "${!BUILD_CONTEXTS[@]}"; do
  podman rmi --force --ignore "${image}" >/dev/null
done
mapfile -t own_images < <(podman images -q --filter "label=${LABEL}" | sort -u)
(( ${#own_images[@]} )) && podman rmi --force "${own_images[@]}" >/dev/null 2>&1 || true
podman image prune --force --filter "label=${LABEL}" >/dev/null 2>&1 || true

# Third-party images: only those this lab recorded as pulled. No record means
# nothing is removed (we cannot tell our pulls from images that were already here).
third_party=()
if [[ -s "${PULLED_LIST}" ]]; then
  mapfile -t third_party < "${PULLED_LIST}"
else
  log "No record of pulled images (${PULLED_LIST}); leaving all third-party images alone"
fi

# Image IDs referenced by Quadlet units outside this lab (other stacks on the host).
foreign_ids=()
unit_root="${HOME}/.config/containers/systemd"
if [[ -d "${unit_root}" ]]; then
  while IFS= read -r ref; do
    ref="${ref%\"}"; ref="${ref#\"}"
    [[ -n "${ref}" && "${ref}" != *.image && "${ref}" != *.build ]] || continue
    img_id="$(podman image inspect --format '{{.Id}}' "${ref}" 2>/dev/null || true)"
    [[ -n "${img_id}" ]] && foreign_ids+=("${img_id}")
  done < <(find "${unit_root}" -path "${QUADLET_DEST}" -prune -o -type f \
             \( -name '*.container' -o -name '*.image' -o -name '*.conf' \) -print0 \
           | xargs -0r sed -n 's/^Image=//p' | sort -u)
fi

kept_images=()
removed_images=()
remaining=()
for image in "${third_party[@]}"; do
  [[ -n "${image}" ]] || continue
  podman image exists "${image}" || continue
  img_id="$(podman image inspect --format '{{.Id}}' "${image}")"
  users="$(podman ps -a --filter "ancestor=${image}" --format '{{.Names}}' | paste -sd, -)"
  if [[ -n "${users}" ]]; then
    kept_images+=("${image} (still used by: ${users})")
    remaining+=("${image}")
  elif in_list "${img_id}" "${foreign_ids[@]}"; then
    kept_images+=("${image} (referenced by a Quadlet unit outside course-zabbix)")
    remaining+=("${image}")
  elif podman rmi "${image}" >/dev/null 2>&1; then
    removed_images+=("${image}")
  else
    kept_images+=("${image} (other images depend on it)")
    remaining+=("${image}")
  fi
done
log "Removed the images built by the lab"
for r in "${removed_images[@]}"; do
  log "Removed pulled image ${r}"
done
for k in "${kept_images[@]}"; do
  warn "Kept pulled image ${k}"
done
# Images the lab uses but found already on the host were never pulled by it: leave them.
for image in "${CORE_PULL_IMAGES[@]}" "${LAB_PULL_IMAGES[@]}" "${BASE_IMAGES[@]}"; do
  if podman image exists "${image}" && ! in_list "${image}" "${third_party[@]}"; then
    log "Left ${image}: not recorded as pulled by the lab"
  fi
done
# Keep the record only for pulled images that are still there, so a later
# uninstall can still remove them.
if (( ${#remaining[@]} )); then
  mkdir -p "${STATE_DIR}"
  printf '%s\n' "${remaining[@]}" > "${PULLED_LIST}"
else
  rm -f "${PULLED_LIST}"
fi

# --- 5. volumes (--purge) ---------------------------------------------------------------
if (( purge )); then
  for v in "${VOLUMES[@]}"; do
    podman volume rm --force "${v}" >/dev/null 2>&1 || true
  done
  log "Removed volumes ${VOLUMES[*]}"
  # The rehearsal's recorded version and its drop-ins describe the deleted data.
  rm -rf "${UPG_STATE_DIR}"
  rm -rf "${QUADLET_DEST}"/zbx-upg-*.container.d
  log "Removed the upgrade rehearsal state and drop-ins"
else
  log "Kept volumes (use --purge to delete): ${VOLUMES[*]}"
fi

# --- 6. Quadlet units (--remove-quadlets) -----------------------------------------------
if (( remove_quadlets )); then
  rm -rf "${QUADLET_DEST}"
  systemctl --user daemon-reload
  systemctl --user reset-failed 'zbx-*' 2>/dev/null || true
  log "Removed ${QUADLET_DEST} and reloaded systemd"
else
  log "Kept Quadlet units in ${QUADLET_DEST} (use --remove-quadlets to delete)"
fi

# --- 7. files under $HOME ---------------------------------------------------------------
if (( purge )); then
  if (( ${#remaining[@]} )); then
    warn "Forgetting the pulled-image record; these stay on the host: ${remaining[*]}"
  fi
  rm -rf "${STATE_DIR}"
  log "Removed ${STATE_DIR}"
else
  rmdir "${STATE_DIR}" 2>/dev/null || true
  if [[ -d "${STATE_DIR}" ]]; then
    log "Kept ${STATE_DIR} (pulled-image record / upgrade rehearsal state; --purge deletes it)"
  fi
fi

# --- 8. leftover check ----------------------------------------------------------------------
leftovers=()
add() { [[ -n "$2" ]] && leftovers+=("$1: $2"); return 0; }
names_re='^zbx-'
add containers "$( { podman ps -a --format '{{.Names}}' | grep -E "${names_re}"; podman ps -aq --filter "label=${LABEL}"; } | sort -u | paste -sd' ' -)"
add pods       "$(podman pod ls --format '{{.Name}}' | grep -E "${names_re}" | paste -sd' ' -)"
add images     "$( { podman images --format '{{.Repository}}:{{.Tag}}' | grep -E '^localhost/zbx-'; podman images -q --filter "label=${LABEL}"; } | sort -u | paste -sd' ' -)"
add networks   "$(podman network ls --format '{{.Name}}' | grep -E "${names_re}" | paste -sd' ' -)"
if (( purge )); then
  add secrets "$(podman secret ls --format '{{.Name}}' | grep -E "${names_re}" | paste -sd' ' -)"
  add state   "$([[ -e "${STATE_DIR}" ]] && echo "${STATE_DIR}")"
  add volumes "$(podman volume ls --format '{{.Name}}' | grep -E "${names_re}" | paste -sd' ' -)"
fi
if (( remove_quadlets )); then
  add quadlets "$([[ -e "${QUADLET_DEST}" ]] && echo "${QUADLET_DEST}")"
  add units "$(systemctl --user list-units --all --no-legend --plain 'zbx-*' | awk '{print $1}' | paste -sd' ' -)"
fi

if (( ${#leftovers[@]} )); then
  warn "Leftovers found:"
  printf '  %s\n' "${leftovers[@]}" >&2
  exit 1
fi
log "Leftover check passed: nothing from the lab remains (except what was kept above)"
