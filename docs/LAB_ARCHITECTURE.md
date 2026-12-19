# Lab Architecture

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Topology](#topology)
- [Agent Checks](#agent-checks)
- [Proxy Topology](#proxy-topology)
- [Storage Model](#storage-model)
- [Secrets Model](#secrets-model)
- [Image Baseline](#image-baseline)
- [Quadlet and systemd Service Model](#quadlet-and-systemd-service-model)
- [Operational Workflow](#operational-workflow)
- [Recovery Rules](#recovery-rules)
- [Security Notes](#security-notes)
- [Further Reading](#further-reading)

## Topology

One rootless pod, `zbx-core`, holds the database, server, frontend, a local agent, and the webhook sink. Containers inside a pod share a network namespace, so they talk over `127.0.0.1`. The pod has the fixed address `10.89.120.10` on `zbx-net` (`10.89.120.0/24`) and answers to the name `zbx-server`. Targets, proxies and the optional gateway and trap receiver live on `zbx-net` and are reached by DNS name. The server is always configured for the Java gateway and SNMP traps, so `--with java` and `--with snmptraps` only start the extra container.

```mermaid
flowchart LR
  subgraph Host["Host 127.0.0.1 (rootless Podman)"]
    P12200["12200"]
    P12202["12202"]
    P12209["12209"]
    P12210["12210/udp"]
    P12212["12212"]
  end
  subgraph Pod["pod zbx-core"]
    web["zbx-web :8080"]
    srv["zbx-server :10051"]
    db[("zbx-mariadb :3306")]
    ag["zbx-agent :10050"]
    sink["zbx-webhook-sink :8090"]
  end
  subgraph Upg["pod zbx-upg (module 11)"]
    uweb["zbx-upg-web :8080"]
    usrv["zbx-upg-server"]
    udb[("zbx-upg-mariadb")]
  end
  subgraph Net["network zbx-net 10.89.120.0/24, pod IP 10.89.120.10"]
    ta["zbx-target-a"]
    tb["zbx-target-b"]
    tc["zbx-target-c"]
    pa["zbx-proxy-a"]
    pb["zbx-proxy-b"]
    jg["zbx-java-gateway :10052"]
    st["zbx-snmptraps :1162"]
  end
  P12200 --> web
  P12202 --> srv
  P12209 --> sink
  P12210 --> st
  P12212 --> uweb
  uweb --> udb
  usrv --> udb
  srv -->|JMX via 10052| jg
  st -.-> vtr[("volume zbx-snmptraps-data")]
  srv -.-> vtr
  web --> db
  srv --> db
  srv --> ag
  srv -->|passive 10050| ta
  srv -->|passive 10050| tb
  srv -->|passive 10050| tc
  pa -->|zbx-server:10051| srv
  pb -->|zbx-server:10051| srv
  db --- vdb[("volume zbx-mariadb-data")]
  bk[("volume zbx-backup")] -.-> db
  bk -.-> udb
```

[↑ Back to TOC](#table-of-contents)

## Agent Checks

```mermaid
sequenceDiagram
  participant S as zbx-server
  participant A as Agent
  Note over S,A: Passive check
  S->>A: Request item key (to port 10050)
  A-->>S: Value
  Note over S,A: Active check
  A->>S: Ask for the list of active checks (port 10051)
  S-->>A: Item keys and intervals
  A->>S: Send collected values
```

Targets `zbx-target-a/b/c` run Zabbix agent 2 and are polled passively on 10050 (they accept the whole `10.89.120.0/24` subnet). `zbx-target-c` is the noisy one (agent 2 plus `stress-ng`, image `zbx-target-noisy`). The targets do not set `ZBX_ACTIVESERVERS`: the image already adds `ZBX_SERVER_HOST` (`zbx-server`) to `ServerActive`, and repeating it is a fatal error. Active checks therefore go to `zbx-server:10051`. The local `zbx-agent` uses `ZBX_HOSTNAME=Zabbix server`, so the default host works without edits.

[↑ Back to TOC](#table-of-contents)

## Proxy Topology

In module 09 two active proxies are added (`zbx-proxy-a`, `zbx-proxy-b`, `ZBX_PROXYMODE=0`). They connect out to `zbx-server:10051`, so no inbound port on the proxy is needed. Each proxy keeps its own SQLite database and buffers data while the server is unreachable. Create the proxy group with `proxygroup.create`, then join the proxies to it with `proxy.update` (`proxy_groupid`, `local_address`, `local_port`).

```mermaid
flowchart LR
  ta["zbx-target-a"] --> pa["zbx-proxy-a"]
  tb["zbx-target-b"] --> pb["zbx-proxy-b"]
  tc["zbx-target-c"] --> pa
  pa -->|config pull, data push| srv["zbx-server"]
  pb -->|config pull, data push| srv
  subgraph PG["proxy group"]
    pa
    pb
  end
```

Proxy units live in `labs/proxy/quadlet/` and start with `scripts/start.sh --with proxy`.

[↑ Back to TOC](#table-of-contents)

## Storage Model

- Named volumes only. No bind mounts anywhere, and no host paths in any unit.
- `zbx-mariadb-data` holds the database. `zbx-backup` holds the module 11 dumps (mounted at `/backup` in MariaDB, the upgrade MariaDB and the toolbox). `zbx-snmptraps-data` is the trap log shared by `zbx-server` and `zbx-snmptraps`. The upgrade rehearsal uses its own `zbx-upg-mariadb-data` and shares `zbx-backup`.
- Source and helper files are copied into images at build time (`COPY` in the `Containerfile`) instead of being mounted. Earlier editions mounted external scripts from the host; this is no longer done.
- Volumes survive `scripts/uninstall.sh` unless you pass `--purge`.

[↑ Back to TOC](#table-of-contents)

## Secrets Model

- `zbx-db-password` and `zbx-db-root-password` are random values created by `scripts/install.sh` as Podman secrets.
- The root password is given only to MariaDB (`zbx-mariadb`, and `zbx-upg-mariadb` in the rehearsal). The server, frontend and agents never see it; the `zabbix` user created by MariaDB owns the schema.
- The upgrade rehearsal reuses the same two secrets and the `zbx-backup` volume.
- No password is written into the repo or the unit files. `scripts/status.sh --show-db-password` prints the `zabbix` password when you need it outside the toolbox (inside, `MYSQL_PWD` is already set). `scripts/uninstall.sh` keeps the secrets by default, because they belong to the kept database volumes; `--purge` removes them together with the volumes.

[↑ Back to TOC](#table-of-contents)

## Image Baseline

| Role | Image |
|---|---|
| Database | `docker.io/library/mariadb:11.8` (`--character-set-server=utf8mb4 --collation-server=utf8mb4_bin --default-time-zone=+00:00`) |
| Server | `docker.io/zabbix/zabbix-server-mysql:alpine-8.0.0` |
| Frontend | `docker.io/zabbix/zabbix-web-nginx-mysql:alpine-8.0.0` |
| Agent / targets | `docker.io/zabbix/zabbix-agent2:alpine-8.0.0` |
| Proxy | `docker.io/zabbix/zabbix-proxy-sqlite3:alpine-8.0.0` |
| Java gateway | `docker.io/zabbix/zabbix-java-gateway:alpine-8.0.0` (`ZBX_SERVER=10.89.120.0/24`, so the server may connect) |
| SNMP traps | `docker.io/zabbix/zabbix-snmptraps:alpine-8.0.0` |
| Upgrade rehearsal (source) | `docker.io/zabbix/zabbix-server-mysql:alpine-7.0.32`, `docker.io/zabbix/zabbix-web-nginx-mysql:alpine-7.0.32` |
| Toolbox | `localhost/zbx-toolbox:latest` (built locally, includes `zapi`) |
| Webhook sink | `localhost/zbx-webhook-sink:latest` (built locally) |
| Noisy target | `localhost/zbx-target-noisy:latest` (built locally, agent 2 + `stress-ng`) |

The image names still say `mysql`: they speak the MySQL protocol, which MariaDB also speaks, and their variables are `MYSQL_*`. The tag is set in `scripts/common.sh` and the Quadlet units, nowhere else. Zabbix 8.0 requires MariaDB 10.11–13.0 and PHP 8.2 or newer (bundled in the image). The upgrade rehearsal starts on 7.0.32, the newest 7.0 tag, and `upgrade-lab.sh upgrade` switches it to `alpine-8.0.0`.

[↑ Back to TOC](#table-of-contents)

## Quadlet and systemd Service Model

Quadlet turns the units into systemd user services when `daemon-reload` runs. `scripts/install.sh` copies `quadlet/` and `labs/*/quadlet/` to `~/.config/containers/systemd/course-zabbix/`. The units have no `[Install]` section, so nothing starts at boot. Use `systemctl --user` to control them.

| Unit file | Generated service | Role |
|---|---|---|
| `zbx-net.network` | `zbx-net-network.service` | Shared network |
| `zbx-mariadb-data.volume`, `zbx-backup.volume`, `zbx-snmptraps-data.volume` | `*-volume.service` | Named volumes |
| `zbx-core.pod` | `zbx-core-pod.service` | The pod |
| `zbx-mariadb.container` | `zbx-mariadb.service` | Database |
| `zbx-server.container` | `zbx-server.service` | Server |
| `zbx-web.container` | `zbx-web.service` | Frontend |
| `zbx-agent.container` | `zbx-agent.service` | Local agent |
| `zbx-webhook-sink.container` | `zbx-webhook-sink.service` | Webhook receiver |
| `zbx-target-{a,b,c}.container` | `zbx-target-{a,b,c}.service` | Monitored hosts |
| `labs/proxy/quadlet/zbx-proxy-{a,b}.container` | `zbx-proxy-{a,b}.service` | Active proxies (`--with proxy`) |
| `labs/advanced-topologies/quadlet/zbx-java-gateway.container` | `zbx-java-gateway.service` | Java gateway (`--with java`) |
| `labs/advanced-topologies/quadlet/zbx-snmptraps.container` | `zbx-snmptraps.service` | SNMP trap receiver (`--with snmptraps`) |
| `labs/upgrade/quadlet/zbx-upg.pod`, `zbx-upg-mariadb-data.volume` | `zbx-upg-pod.service`, `*-volume.service` | Upgrade rehearsal pod and data |
| `labs/upgrade/quadlet/zbx-upg-{mariadb,server,web}.container` | `zbx-upg-{mariadb,server,web}.service` | Upgrade rehearsal stack (7.0.32, then 8.0.0) |

Start order: network and volumes, then the pod, then `zbx-mariadb`, then `zbx-server`, then `zbx-web`, `zbx-agent` and `zbx-webhook-sink`. Dependencies are declared in the units, so `scripts/start.sh` only needs to start the pod and the targets. The rehearsal pod is driven by `labs/upgrade/upgrade-lab.sh` (`start`, `backup`, `upgrade`, `status`, `rollback`, `stop`, `reset`) and is also stopped by `scripts/stop.sh`.

[↑ Back to TOC](#table-of-contents)

## Operational Workflow

1. `scripts/install.sh` once per machine.
2. `scripts/start.sh` to bring the lab up (about 30 seconds the first time), with `--with proxy|java|snmptraps` for optional labs.
3. `scripts/status.sh` to check units and container health.
4. `scripts/toolbox.sh` for API and database work inside the pod, for example `scripts/toolbox.sh zapi apiinfo.version` or `scripts/toolbox.sh mariadb -h 127.0.0.1 -u zabbix zabbix`.
5. `scripts/stop.sh` or `scripts/restart.sh` when done or after changes.
6. `scripts/uninstall.sh [--purge] [--remove-quadlets]` to clean up.

Read logs with `podman logs zbx-server` or `journalctl --user -u zbx-server`.

[↑ Back to TOC](#table-of-contents)

## Recovery Rules

- A service in `failed` state: `systemctl --user reset-failed`, then `scripts/restart.sh`.
- Server will not connect to the database: check `podman logs zbx-mariadb`; wait for the health check, then restart `zbx-server`.
- Broken lab state: `scripts/uninstall.sh` then `scripts/install.sh` (data survives; add `--purge` only if you want a blank database).
- Before any risky exercise, take a dump into `zbx-backup` as taught in module 11.

[↑ Back to TOC](#table-of-contents)

## Security Notes

- The database is never published. Only the web frontend, the trapper and the webhook sink reach the host.
- Only MariaDB gets the root DB password.
- Change `Admin` / `zabbix` in module 03.
- PSK encryption is introduced in module 07.
- In 8.0, new user roles have no API access until you grant it; upgraded roles keep `*`.
- Published ports bind to the host only as configured in the units; keep the lab on a trusted workstation.
- Passive agents and the Java gateway accept connections from the whole lab subnet `10.89.120.0/24`, not from the internet.

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix container installation (8.0)](https://www.zabbix.com/documentation/8.0/en/manual/installation/containers)
- [Port allocation](PORT_MAP.md)
- [Podman systemd units (Quadlet)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
