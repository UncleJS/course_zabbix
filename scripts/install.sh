#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Install the lab: check prerequisites, create secrets, pull and build images,
# copy the Quadlet units to ~/.config/containers/systemd/course-zabbix/ and reload.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/install.sh [-h|--help]

  1. checks rootless podman and the systemd user session
  2. checks that every unit Image= matches an image tag in scripts/common.sh
  3. creates the Podman secrets ${SECRETS[*]} with random values (kept if they
     exist; refuses if a database volume exists but a secret is missing)
  4. pulls the core images and builds the lab images (scripts/build.sh)
  5. copies quadlet/ and labs/*/quadlet/ units to ${QUADLET_DEST}
     (the upgrade rehearsal's drop-ins and recorded version are kept)
  6. runs systemctl --user daemon-reload

Nothing is started; run scripts/start.sh next. Safe to run again.
USAGE
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  "") ;;
  *) usage >&2; die "unknown option: $1" ;;
esac

require_podman
log "Podman $(podman version --format '{{.Client.Version}}') rootless, systemd user session OK"

# Every Image= in the units must be one of the images defined in common.sh,
# so a tag bumped in one place but not the other fails here, not at runtime.
mapfile -t known < <(known_images)
unit_files=("${QUADLET_SRC}"/zbx-*)
for dir in "${LAB_QUADLET_SRCS[@]}"; do
  [[ -d "${dir}" ]] && unit_files+=("${dir}"/zbx-*)
done
drift=()
for f in "${unit_files[@]}"; do
  while IFS= read -r image; do
    image="${image%\"}"; image="${image#\"}"
    in_list "${image}" "${known[@]}" || drift+=("${f#"${REPO_ROOT}"/}: ${image}")
  done < <(sed -n 's/^Image=//p' "${f}")
done
if (( ${#drift[@]} )); then
  printf '  %s\n' "${drift[@]}" >&2
  die "unit Image= lines above do not match any image tag in scripts/common.sh; fix the drift"
fi
log "Unit image tags match scripts/common.sh"

# A MariaDB volume keeps the password it was initialised with. Never pair an
# existing data volume with freshly generated secrets.
missing=()
for secret in "${SECRETS[@]}"; do
  podman secret exists "${secret}" || missing+=("${secret}")
done
if (( ${#missing[@]} )); then
  for v in "${DB_VOLUMES[@]}"; do
    if podman volume exists "${v}"; then
      die "volume ${v} holds a database created with the old secrets, but ${missing[*]} is missing.
  New random secrets would lock the lab out of that database. Either recreate the old
  secret(s) with the original value(s), or wipe the lab data and start clean:
    scripts/uninstall.sh --purge && scripts/install.sh"
    fi
  done
fi
for secret in "${SECRETS[@]}"; do
  if podman secret exists "${secret}"; then
    log "Secret ${secret} exists (kept)"
  else
    # Process substitution: tr ends with SIGPIPE, which must not trip pipefail.
    podman secret create --label "${LABEL}" "${secret}" - >/dev/null \
      < <(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)
    log "Secret ${secret} created (random value)"
  fi
done

for image in "${CORE_PULL_IMAGES[@]}"; do
  pull_if_missing "${image}"
done
scripts/build.sh

mkdir -p "${QUADLET_DEST}"
# Replace the installed copies so removed/renamed units do not linger. The
# upgrade rehearsal's drop-in folders (zbx-upg-*.container.d) are left alone.
find "${QUADLET_DEST}" -maxdepth 1 -type f \( -name 'zbx-*.container' -o -name 'zbx-*.pod' \
  -o -name 'zbx-*.volume' -o -name 'zbx-*.network' \) -delete
cp "${QUADLET_SRC}"/zbx-* "${QUADLET_DEST}/"
for dir in "${LAB_QUADLET_SRCS[@]}"; do
  [[ -d "${dir}" ]] && cp "${dir}"/zbx-* "${QUADLET_DEST}/"
done
upg_apply_dropins || true   # re-create the rehearsal's drop-ins from its recorded state
systemctl --user daemon-reload
if [[ -s "${UPG_TAG_FILE}" ]]; then
  log "Upgrade rehearsal stays on $(<"${UPG_TAG_FILE}") (drop-ins in ${QUADLET_DEST}/zbx-upg-*.container.d)"
fi

if ! systemctl --user cat "${POD_SERVICE}" >/dev/null 2>&1; then
  die "Quadlet did not generate ${POD_SERVICE}; check: journalctl --user -b | grep -i quadlet"
fi
log "Installed $(find "${QUADLET_DEST}" -maxdepth 1 -name 'zbx-*' | wc -l) units to ${QUADLET_DEST}"
log "Next: scripts/start.sh"
