# Core Pod Lab

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

The core pod is the lab every module builds on: Zabbix 8.0 server, frontend, agent 2 and MariaDB 11.8 LTS in one rootless Podman pod, plus three monitored targets on the lab network. Everything is defined as Quadlet units in [`quadlet/`](../../quadlet) and driven by the scripts in [`scripts/`](../../scripts).

## Table of Contents

- [What You Get](#what-you-get)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Install and Start](#install-and-start)
- [Initial Login](#initial-login)
- [Validation](#validation)
  - [Frontend and API](#frontend-and-api)
  - [Default Host and Agent](#default-host-and-agent)
  - [Adding a Target Host](#adding-a-target-host)
  - [Webhook Sink](#webhook-sink)
- [The Toolbox](#the-toolbox)
- [Units and Names](#units-and-names)
- [Day-to-Day Commands](#day-to-day-commands)
- [Removing the Lab](#removing-the-lab)
- [Troubleshooting](#troubleshooting)

## What You Get

| Component | Container | Reach it at |
|---|---|---|
| Frontend (nginx + PHP) | `zbx-web` | `http://127.0.0.1:12200/` |
| Zabbix server (trapper) | `zbx-server` | `127.0.0.1:12202` from the host, `zbx-server:10051` on `zbx-net` |
| Agent 2 for the default "Zabbix server" host | `zbx-agent` | `127.0.0.1:10050` inside the pod |
| MariaDB 11.8 LTS | `zbx-mariadb` | `127.0.0.1:3306` inside the pod only (never published) |
| Webhook sink | `zbx-webhook-sink` | `http://127.0.0.1:12209/`, `http://127.0.0.1:8090/` inside the pod |
| Targets (agent 2) | `zbx-target-a`, `zbx-target-b`, `zbx-target-c` | DNS name on `zbx-net`, port 10050 (no host port) |

`zbx-target-c` also has `stress-ng` for trigger labs that need a noisy host.

[↑ Back to TOC](#table-of-contents)

## Architecture

```mermaid
flowchart LR
  subgraph host["Host (rootless Podman)"]
    browser["Browser / curl"]
    subgraph net["Network zbx-net 10.89.120.0/24"]
      subgraph pod["Pod zbx-core (alias zbx-server)"]
        web["zbx-web :8080"]
        server["zbx-server :10051"]
        db[("zbx-mariadb :3306")]
        agent["zbx-agent :10050"]
        sink["zbx-webhook-sink :8090"]
      end
      ta["zbx-target-a :10050"]
      tb["zbx-target-b :10050"]
      tc["zbx-target-c :10050 (stress-ng)"]
    end
  end
  browser -- "12200" --> web
  browser -- "12209" --> sink
  browser -- "12202" --> server
  web --> db
  server --> db
  server -- "passive checks" --> agent
  server -- "passive checks" --> ta & tb & tc
  ta & tb & tc -- "active checks" --> server
  server -- "webhooks" --> sink
```

Containers in the pod share one network namespace and use `127.0.0.1`. The pod joins `zbx-net` with the alias `zbx-server`, so the targets (and later the proxies) reach the server as `zbx-server:10051`, and the server reaches them by container name.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- Linux with rootless Podman 5 or newer and a systemd user session (`systemctl --user status` works).
- Lingering enabled if the lab should keep running after you log out: `loginctl enable-linger "$USER"`.
- About 2 GB of free RAM and 3 GB of disk for images and data.
- Free host ports 12200, 12202 and 12209.

[↑ Back to TOC](#table-of-contents)

## Install and Start

From the repository root:

```bash
scripts/install.sh   # secrets, images, Quadlet units, daemon-reload
scripts/start.sh     # pod + targets, waits until the frontend is healthy
```

`install.sh` creates two Podman secrets with random values (`zbx-db-password`, `zbx-db-root-password`), pulls the images, builds the lab images (`localhost/zbx-webhook-sink`, `localhost/zbx-toolbox`, `localhost/zbx-target-noisy`) and copies all units to `~/.config/containers/systemd/course-zabbix/`.

On the first start the server creates the database schema. On a laptop this takes about 15 seconds; `start.sh` waits for the server and frontend health checks before it prints the URLs:

```text
Zabbix course lab is running.
  Frontend      http://127.0.0.1:12200/   (Admin / zabbix until module 03)
  API           http://127.0.0.1:12200/api_jsonrpc.php
  Server        127.0.0.1:12202  (zabbix_sender / external agents)
  Webhook sink  http://127.0.0.1:12209/  (podman logs zbx-webhook-sink)
  Targets       zbx-target-a zbx-target-b zbx-target-c (agent interface: DNS name, port 10050)
```

[↑ Back to TOC](#table-of-contents)

## Initial Login

- URL: `http://127.0.0.1:12200/`
- User: `Admin`
- Password: `zabbix`

You change this password in module 03. All times in the frontend are UTC (`PHP_TZ=UTC`); each user can pick a personal time zone in *User settings → Profile*.

[↑ Back to TOC](#table-of-contents)

## Validation

### Frontend and API

```bash
curl -sf -o /dev/null -w '%{http_code}\n' http://127.0.0.1:12200/
curl -s -X POST -H 'Content-Type: application/json-rpc' \
  -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
  http://127.0.0.1:12200/api_jsonrpc.php
```

Expected output: `200`, then `{"jsonrpc":"2.0","result":"8.0.0","id":1}`.

[↑ Back to TOC](#table-of-contents)

### Default Host and Agent

The default host **Zabbix server** uses the interface `127.0.0.1:10050`, which is `zbx-agent` inside the pod. One or two minutes after the first start, *Monitoring → Hosts* shows it with a green **ZBX** badge, and *Monitoring → Latest data* shows `Zabbix agent ping` = `Up (1)`.

From the command line (the toolbox logs in for you):

```bash
scripts/toolbox.sh zapi item.get \
  '{"hostids":"10084","output":["key_","lastvalue"],"filter":{"key_":"agent.ping"}}'
```

[↑ Back to TOC](#table-of-contents)

### Adding a Target Host

In *Data collection → Hosts → Create host*:

| Field | Value |
|---|---|
| Host name | `zbx-target-a` (must match the agent's `Hostname` for active checks) |
| Templates | `Linux by Zabbix agent` |
| Host groups | `Linux servers` |
| Interfaces | Agent, **DNS name** `zbx-target-a`, *Connect to* **DNS**, port `10050` |

Or with the API:

```bash
scripts/toolbox.sh zapi host.create '{
  "host": "zbx-target-a",
  "groups": [{"groupid": "2"}],
  "interfaces": [{"type": 1, "main": 1, "useip": 0, "ip": "", "dns": "zbx-target-a", "port": "10050"}],
  "templates": [{"templateid": "10001"}]
}'
```

Group `2` is *Linux servers* and template `10001` is *Linux by Zabbix agent* on a fresh 8.0 install; look them up with `hostgroup.get` / `template.get` if you are not sure. The targets accept passive checks from the whole lab subnet and send active checks to `zbx-server:10051`.

[↑ Back to TOC](#table-of-contents)

### Webhook Sink

```bash
curl -s -X POST -H 'Content-Type: application/json' \
  -d '{"event":"test","message":"hello"}' http://127.0.0.1:12209/zabbix
curl -s http://127.0.0.1:12209/          # last 50 requests as JSON
podman logs zbx-webhook-sink             # one JSON line per request
```

A Zabbix webhook media type reaches the sink at `http://127.0.0.1:8090/` (same pod).

[↑ Back to TOC](#table-of-contents)

## The Toolbox

`scripts/toolbox.sh` runs `localhost/zbx-toolbox` inside the pod, so `127.0.0.1:8080` is the API and `127.0.0.1:3306` is MariaDB. It contains `bash`, `curl`, `jq`, the `mariadb` client, the net-snmp tools and the `zapi` helper.

```bash
scripts/toolbox.sh                                    # interactive shell
scripts/toolbox.sh zapi apiinfo.version
scripts/toolbox.sh zapi host.get '{"output":["host"]}'
scripts/toolbox.sh mariadb -h 127.0.0.1 -u zabbix zabbix -e 'SELECT host FROM hosts LIMIT 5;'
ZBX_PASSWORD='your-new-password' scripts/toolbox.sh zapi problem.get '{}'
```

`zapi` logs in with `ZBX_USER` / `ZBX_PASSWORD` (default `Admin` / `zabbix`) or uses `ZBX_TOKEN` as a Bearer token. The database password reaches the toolbox as `MYSQL_PWD` from the Podman secret; it is never printed. The `zbx-backup` volume is mounted at `/backup`.

[↑ Back to TOC](#table-of-contents)

## Units and Names

| Unit file (`quadlet/`) | systemd service | Creates |
|---|---|---|
| `zbx-net.network` | `zbx-net-network.service` | network `zbx-net` (10.89.120.0/24) |
| `zbx-core.pod` | `zbx-core-pod.service` | pod `zbx-core`, ports 12200, 12202, 12209 (bound to 127.0.0.1 only), fixed address 10.89.120.10 on `zbx-net` |
| `zbx-mariadb-data.volume` | `zbx-mariadb-data-volume.service` | volume `zbx-mariadb-data` |
| `zbx-backup.volume` | `zbx-backup-volume.service` | volume `zbx-backup` |
| `zbx-snmptraps-data.volume` | `zbx-snmptraps-data-volume.service` | volume `zbx-snmptraps-data` |
| `zbx-mariadb.container` | `zbx-mariadb.service` | MariaDB 11.8 |
| `zbx-server.container` | `zbx-server.service` | Zabbix server 8.0.0 |
| `zbx-web.container` | `zbx-web.service` | Zabbix frontend 8.0.0 |
| `zbx-agent.container` | `zbx-agent.service` | agent 2 for "Zabbix server" |
| `zbx-webhook-sink.container` | `zbx-webhook-sink.service` | webhook sink |
| `zbx-target-{a,b,c}.container` | `zbx-target-{a,b,c}.service` | targets |

Everything carries the label `io.course-zabbix=true`. Optional lab units live in [`labs/proxy/`](../proxy), [`labs/upgrade/`](../upgrade) and [`labs/advanced-topologies/`](../advanced-topologies).

[↑ Back to TOC](#table-of-contents)

## Day-to-Day Commands

```bash
scripts/status.sh                     # units, containers, health
scripts/stop.sh                       # stop everything, keep data
scripts/restart.sh                    # stop + start
scripts/start.sh --with proxy         # add the module 09 proxies
podman logs -f zbx-server             # follow the server log
systemctl --user restart zbx-server   # restart one component
podman exec zbx-target-c stress-ng --cpu 1 --timeout 120s   # make target c busy
```

[↑ Back to TOC](#table-of-contents)

## Removing the Lab

```bash
scripts/uninstall.sh                              # keep volumes, secrets and units
scripts/uninstall.sh --purge --remove-quadlets    # remove everything
```

The default keeps the volumes together with the `zbx-db-password` / `zbx-db-root-password` secrets, because the databases in those volumes only accept those passwords; `--purge` removes both. `scripts/install.sh` refuses to create new secrets while an old database volume exists. Third-party images that another container still uses, or that a Quadlet unit outside `course-zabbix/` references, are kept, and the script says which ones.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check |
|---|---|
| `start.sh` says not installed | Run `scripts/install.sh` first. |
| Frontend shows "Database error" for a minute | The schema is still being created; watch `podman logs -f zbx-server`. |
| Default host red **ZBX** right after the first start | The server polled before the agent was up; it turns green within a minute. |
| Target unavailable, "cannot resolve" | The interface must use **DNS** `zbx-target-a` with *Connect to: DNS*, not an IP. |
| Active checks: "host not found" in `podman logs zbx-target-a` | The host name in the frontend must equal `zbx-target-a` exactly. |
| A unit failed | `systemctl --user status zbx-<name>` and `podman logs zbx-<name>`. |
| Port already in use | Another service holds 12200/12202/12209; stop it or change `PublishPort=` in `quadlet/zbx-core.pod`. |

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
