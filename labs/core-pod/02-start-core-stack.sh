#!/usr/bin/env bash
set -euo pipefail

pod_name="zbx-core"
mysql_volume="zbx-mysql-data"
mysql_root_password="rootpass"
mysql_user="zabbix"
mysql_password="zabbixpass"
mysql_database="zabbix"

podman run -d --replace \
  --name zbx-core-mysql \
  --pod "$pod_name" \
  -e MYSQL_DATABASE="$mysql_database" \
  -e MYSQL_USER="$mysql_user" \
  -e MYSQL_PASSWORD="$mysql_password" \
  -e MYSQL_ROOT_PASSWORD="$mysql_root_password" \
  -v "$mysql_volume":/var/lib/mysql:Z \
  docker.io/library/mysql:8.0 \
  --character-set-server=utf8mb4 \
  --collation-server=utf8mb4_bin

echo "Waiting for MySQL to become ready"
until podman exec zbx-core-mysql mysqladmin ping -uroot -p"$mysql_root_password" --silent; do
  sleep 5
done

podman run -d --replace \
  --name zbx-core-server \
  --pod "$pod_name" \
  -e DB_SERVER_HOST=127.0.0.1 \
  -e MYSQL_DATABASE="$mysql_database" \
  -e MYSQL_USER="$mysql_user" \
  -e MYSQL_PASSWORD="$mysql_password" \
  -e MYSQL_ROOT_PASSWORD="$mysql_root_password" \
  -e ZBX_LISTENPORT=10051 \
  docker.io/zabbix/zabbix-server-mysql:alpine-7.0-latest

podman run -d --replace \
  --name zbx-core-web \
  --pod "$pod_name" \
  -e ZBX_SERVER_HOST=127.0.0.1 \
  -e DB_SERVER_HOST=127.0.0.1 \
  -e MYSQL_DATABASE="$mysql_database" \
  -e MYSQL_USER="$mysql_user" \
  -e MYSQL_PASSWORD="$mysql_password" \
  -e MYSQL_ROOT_PASSWORD="$mysql_root_password" \
  -e PHP_TZ=UTC \
  -e ZBX_SERVER_NAME="Zabbix Course Lab" \
  docker.io/zabbix/zabbix-web-nginx-mysql:alpine-7.0-latest

podman run -d --replace \
  --name zbx-core-agent \
  --pod "$pod_name" \
  -e ZBX_HOSTNAME=zbx-core-agent \
  -e ZBX_SERVER_HOST=127.0.0.1 \
  -e ZBX_SERVER_ACTIVE=127.0.0.1 \
  docker.io/zabbix/zabbix-agent2:alpine-7.0-latest

podman run -d --replace \
  --name zbx-webhook-receiver \
  --pod "$pod_name" \
  docker.io/hashicorp/http-echo:1.0.0 \
  -listen=:8081 \
  -text='{"status":"ok","message":"webhook received"}'

echo "Core stack started"
echo "Open http://localhost:12200 after the frontend becomes ready"