# Port Map

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Port Allocation](#port-allocation)
- [Guidance](#guidance)

## Port Allocation

All host-published ports in this course stay within `12200-12220` and are bound to `127.0.0.1` only (`PublishPort=127.0.0.1:<host>:<container>`), so the lab is not reachable from other machines.

| Host port | Protocol | Container service | Internal port | Purpose | Status |
| --- | --- | --- | --- | --- | --- |
| 12200 | TCP | `zbx-web` | 8080 | Main learner entry, <http://127.0.0.1:12200> | Published |
| 12201 | TCP | `zbx-web` | 8443 | Optional HTTPS lab | Reserved (not published by default) |
| 12202 | TCP | `zbx-server` | 10051 | Trapper: `zabbix_sender` and external active agents | Published |
| 12203 | n/a | n/a | n/a | Was MySQL in the 7.0 edition | Retired: the DB is never published, use `scripts/toolbox.sh` inside the pod |
| 12204 | TCP | n/a | n/a | Was the core agent | Reserved |
| 12205-12207 | TCP | n/a | n/a | Were target agents A, B, C | Reserved: targets are reached on `zbx-net`, no host ports |
| 12208 | TCP | proxy | 10051 | Passive-proxy variant only | Reserved (the lab proxies are active and publish nothing) |
| 12209 | TCP | `zbx-webhook-sink` | 8090 | View received webhook payloads | Published |
| 12210 | UDP | `zbx-snmptraps` | 1162 | SNMP trap lab | Optional lab (`scripts/start.sh --with snmptraps`) |
| 12211 | TCP | `zbx-java-gateway` | 10052 | Java gateway lab | Reserved, not published: `zbx-server` reaches the gateway on `zbx-net` (`scripts/start.sh --with java`) |
| 12212 | TCP | `zbx-upg-web` | 8080 | Upgrade rehearsal frontend (pod `zbx-upg`, module 11), <http://127.0.0.1:12212> | Optional lab (`labs/upgrade/upgrade-lab.sh start`) |
| 12213-12220 | TCP | n/a | n/a | Capstone, failure drills, integrations | Capstone |

[↑ Back to TOC](#table-of-contents)

## Guidance

- Internal container ports keep vendor defaults unless a lab teaches changing them.
- The Zabbix web image already uses 8080, 8081 and 8443 inside the pod, so the webhook sink listens on 8090.
- The upgrade rehearsal pod `zbx-upg` is separate from `zbx-core`, so it can run at the same time; its frontend is the only port it publishes.
- The database port 3306 is never published. Containers in the pod reach it on `127.0.0.1:3306`; learners use the toolbox container.
- Publish only what learners need from the host. New services take a reserved port rather than reusing an allocation.
- Check the port registry in the workspace repo manager before claiming ports outside this range.

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
