#!/usr/bin/env bash
set -euo pipefail

pod_name="zbx-core"
volume_name="zbx-mysql-data"

if ! podman volume exists "$volume_name"; then
  podman volume create "$volume_name"
fi

if podman pod exists "$pod_name"; then
  echo "Pod $pod_name already exists"
  exit 0
fi

podman pod create \
  --name "$pod_name" \
  -p 12200:8080 \
  -p 12201:8443 \
  -p 12202:10051 \
  -p 12203:3306 \
  -p 12204:10050 \
  -p 12209:8081

echo "Created pod $pod_name and volume $volume_name"