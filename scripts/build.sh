#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Build (or rebuild) the lab's own images from containers/.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

usage() {
  cat <<USAGE
Usage: scripts/build.sh [--no-cache] [-h|--help]

Builds the images the lab builds itself:
  ${SINK_IMAGE}      (containers/webhook-sink)
  ${TOOLBOX_IMAGE}           (containers/toolbox)
  ${TARGET_NOISY_IMAGE}      (containers/target, used by zbx-target-c)

  --no-cache   rebuild every layer
USAGE
}

build_args=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-cache) build_args+=(--no-cache); shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
done

require_podman

# Base images: pull through the helper so uninstall knows which ones we brought in.
pull_if_missing "${PYTHON_BASE_IMAGE}"
pull_if_missing "${ALPINE_BASE_IMAGE}"
pull_if_missing "${ZBX_AGENT2_IMAGE}"

for image in "${!BUILD_CONTEXTS[@]}"; do
  ctx="${BUILD_CONTEXTS[${image}]}"
  log "Building ${image} from ${ctx#"${REPO_ROOT}"/}"
  podman build --quiet --pull=never --label "${LABEL}" --force-rm \
    "${build_args[@]}" -t "${image}" -f "${ctx}/Containerfile" "${ctx}" >/dev/null
done

# Remove superseded (dangling) copies of our own images only.
podman image prune --force --filter "label=${LABEL}" >/dev/null
log "Build complete"
