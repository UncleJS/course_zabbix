#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 UncleJS
#
# Restart the lab: scripts/stop.sh, then scripts/start.sh with the same options.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/common.sh
source scripts/common.sh

for arg in "$@"; do
  [[ "${arg}" == -h || "${arg}" == --help ]] || continue
  cat <<USAGE
Usage: scripts/restart.sh [start.sh options]

Checks the options, runs scripts/stop.sh, then scripts/start.sh with the same
options, for example: scripts/restart.sh --with proxy
USAGE
  exit 0
done

# Check the options first, so a typo does not leave the lab stopped.
parse_start_opts "$@"
scripts/stop.sh
exec scripts/start.sh "$@"
