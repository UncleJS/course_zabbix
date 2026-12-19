# Zabbix From Beginner to Expert

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

A complete, self-paced Zabbix course with instructor support material, now on the **Zabbix 8.0 LTS** edition. It starts from monitoring fundamentals and ends with distributed monitoring, automation, a real 7.0 → 8.0 upgrade rehearsal, and a capstone deployment. Every lab runs in rootless Podman, managed by Quadlet units.

## Table of Contents

- [Audience](#audience)
- [What You Will Learn](#what-you-will-learn)
- [Course Standards](#course-standards)
- [Course Path](#course-path)
- [Start Here](#start-here)
- [Quick Start](#quick-start)
- [Lifecycle Scripts](#lifecycle-scripts)
  - [What uninstall keeps](#what-uninstall-keeps)
- [Repository Layout](#repository-layout)
- [Prerequisites](#prerequisites)
  - [Keeping lingering sessions alive](#keeping-lingering-sessions-alive)
- [Completion Standard](#completion-standard)
- [License](#license)

## Audience

This course is written for general IT beginners who want to grow into competent Zabbix administrators and eventually operate Zabbix at an expert level. Linux familiarity helps, but the early modules assume only basic command-line comfort.

Coming from the 7.0 edition? Read [docs/WHATS_NEW_8.0.md](docs/WHATS_NEW_8.0.md) first.

[↑ Back to TOC](#table-of-contents)

## What You Will Learn

- Monitoring fundamentals and operational thinking
- Zabbix architecture and data flow
- A repeatable lab built from Podman Quadlet units and lifecycle scripts
- Hosts, items, triggers, templates, dashboards, and alerts
- User roles, MFA, API tokens, PSK, and maintenance workflows
- Discovery, nested low-level discovery, and API automation with Bearer tokens
- Active proxies, proxy groups, performance tuning, and troubleshooting
- Backup and restore drills, and a hands-on 7.0 → 8.0 upgrade rehearsal
- Optional extensions: Java gateway, SNMP traps, OpenTelemetry APM, MCP server for AI agents

[↑ Back to TOC](#table-of-contents)

## Course Standards

| Item | Standard |
|---|---|
| Zabbix | 8.0 LTS (images tagged `alpine-8.0.0`) |
| Database | MariaDB 11.8 LTS (`docker.io/library/mariadb:11.8`, utf8mb4 / utf8mb4_bin) |
| Infrastructure | Rootless Podman with Quadlet units (`quadlet/`) and lifecycle scripts (`scripts/`) |
| Storage | Named volumes only, no bind mounts |
| Published host ports | 12200–12220 only, see [docs/PORT_MAP.md](docs/PORT_MAP.md) |
| Images | Zabbix `alpine-8.0.0` (upgrade rehearsal source: `alpine-7.0.32`), MariaDB 11.8, locally built toolbox, webhook sink and noisy target |
| Language | English |
| Support dates | 8.0 LTS: full support until 2029-11-30, limited until 2031-11-30. 7.0 LTS: full support ends 2027-06-30 |

The database port (3306) is never published. API and database labs run from a toolbox container inside the pod.

[↑ Back to TOC](#table-of-contents)

## Course Path

1. Foundations
2. Monitoring fundamentals
3. Zabbix architecture
4. Lab environment with Podman Quadlet
5. Hosts, items, and triggers
6. Templates and dashboards
7. Alerting and actions
8. Users and security
9. Discovery, LLD, and API automation
10. Proxies and distributed monitoring
11. Performance and troubleshooting
12. Backup, upgrade, and operations
13. Capstone

Details per module are in [COURSE_OUTLINE.md](COURSE_OUTLINE.md).

[↑ Back to TOC](#table-of-contents)

## Start Here

1. Read [docs/authoring/coursePlan.md](docs/authoring/coursePlan.md) if you want the design background.
2. Read [COURSE_OUTLINE.md](COURSE_OUTLINE.md).
3. Study the topology in [docs/LAB_ARCHITECTURE.md](docs/LAB_ARCHITECTURE.md) and the lab guide in [labs/core-pod/README.md](labs/core-pod/README.md).
4. Work through the modules in order.
5. Use the instructor and assessment material if you are teaching the course.

[↑ Back to TOC](#table-of-contents)

## Quick Start

```bash
scripts/install.sh      # checks prerequisites, creates secrets, pulls and builds images, installs Quadlet units
scripts/start.sh        # starts the zbx-core pod and the three targets, waits for health, prints the URL
```

The first start takes about 30 seconds: the server creates the database schema on first run.

Then open <http://127.0.0.1:12200> and sign in with `Admin` / `zabbix`. Change that password in module 03.

Stop everything with `scripts/stop.sh`. Check state at any time with `scripts/status.sh`. Nothing starts at boot: the installed units have no `[Install]` section, so you always start the lab yourself.

[↑ Back to TOC](#table-of-contents)

## Lifecycle Scripts

All scripts live in [scripts/](scripts), work from any directory, support `-h`/`--help`, are idempotent, and call only `podman` and `systemctl --user`.

| Script | What it does |
|---|---|
| `scripts/common.sh` | Sourced by the others. Single source of names, image tags, ports, labels (`io.course-zabbix=true`). Not run directly. |
| `scripts/install.sh` | Checks rootless Podman and the systemd user session, checks that every unit `Image=` matches a tag in `scripts/common.sh`, creates the `zbx-db-password` and `zbx-db-root-password` secrets (random values, kept if they exist; it refuses to create new ones while a database volume from an earlier install exists), pulls the core images, builds the local images, copies the units from `quadlet/` and `labs/*/quadlet/` to `~/.config/containers/systemd/course-zabbix/`, runs `daemon-reload`. Keeps the upgrade rehearsal's drop-ins and recorded version. Starts nothing. |
| `scripts/build.sh [--no-cache]` | Builds or rebuilds `localhost/zbx-webhook-sink`, `localhost/zbx-toolbox` and `localhost/zbx-target-noisy`. |
| `scripts/start.sh [--with proxy\|java\|snmptraps]... [--no-wait]` | Starts the `zbx-core` pod and `zbx-target-a/b/c`, waits for health, prints the URL. `--with proxy` also starts `zbx-proxy-a` and `zbx-proxy-b`; `--with java` starts `zbx-java-gateway`; `--with snmptraps` starts `zbx-snmptraps`. The flag can be repeated. All host ports are bound to `127.0.0.1` only. |
| `scripts/stop.sh` | Stops the targets, the optional containers, the upgrade rehearsal pod and the core pod. Volumes, secrets and images are kept. |
| `scripts/restart.sh [start.sh options]` | Checks the options, runs `stop.sh`, then `start.sh` with the same options. A bad option stops nothing. |
| `scripts/status.sh [--show-db-password]` | Lists the lab's systemd user units and containers with health. `--show-db-password` prints the `zabbix` database password for database labs outside the toolbox. |
| `scripts/toolbox.sh [command...]` | Runs a throw-away `localhost/zbx-toolbox:latest` container inside the `zbx-core` pod (bash, curl, jq, `mariadb` client, net-snmp tools, and the `zapi` API helper). Frontend/API on `127.0.0.1:8080`, MariaDB on `127.0.0.1:3306`, `zbx-backup` mounted at `/backup`. Example: `scripts/toolbox.sh zapi apiinfo.version`. |
| `scripts/uninstall.sh [--purge] [--remove-quadlets]` | Removes what was created to run the course. `--purge` also removes volumes; `--remove-quadlets` also removes the installed units. Ends with a leftover check and exits non-zero if anything remains. |
| `labs/upgrade/upgrade-lab.sh <command>` | Module 11 upgrade rehearsal: `start`, `backup`, `upgrade`, `status`, `rollback`, `stop`, `reset`. Needs `install.sh` first. `backup` verifies the dump and records it as the rollback point; `upgrade` needs that record and switches versions with Quadlet drop-ins; `rollback` restores exactly the recorded dump. |

### What uninstall keeps

By default `scripts/uninstall.sh` removes stopped and failed units, containers, pods, the `zbx-net` network, the images built by the lab, and the third-party images the lab recorded as pulled. It skips, and says so, images another container still uses or a Quadlet unit outside `course-zabbix/` references; with no record of pulled images it removes none. It **keeps** the named volumes (`zbx-mariadb-data`, `zbx-backup`, `zbx-snmptraps-data`, `zbx-upg-mariadb-data`), the `zbx-db-password` and `zbx-db-root-password` secrets (the databases in those volumes only accept them), the upgrade rehearsal's recorded version and rollback point, the record of pulled images it did not remove (in `~/.local/state/course-zabbix/`), and the Quadlet units in `~/.config/containers/systemd/course-zabbix/`, and says so. `--purge` removes the volumes, the secrets and that state together. Combine the flags to wipe everything:

```bash
scripts/uninstall.sh --purge --remove-quadlets
```

[↑ Back to TOC](#table-of-contents)

## Repository Layout

- [README.md](README.md): course landing page
- [COURSE_OUTLINE.md](COURSE_OUTLINE.md): module-by-module scope
- [LICENSE](LICENSE): GNU AGPL v3 text
- [quadlet/](quadlet): Quadlet units for the core pod, network, and volumes
- [scripts/](scripts): lifecycle scripts
- [containers/](containers): Containerfiles for locally built images (toolbox, webhook sink, noisy target)
- [docs/LAB_ARCHITECTURE.md](docs/LAB_ARCHITECTURE.md): topology and lab design
- [docs/PORT_MAP.md](docs/PORT_MAP.md): host port allocation
- [docs/WHATS_NEW_8.0.md](docs/WHATS_NEW_8.0.md): changes from the 7.0 edition and from Zabbix 7.0 to 8.0
- [docs/authoring/coursePlan.md](docs/authoring/coursePlan.md): authoring plan
- [labs/core-pod](labs/core-pod): baseline lab guide
- [labs/proxy](labs/proxy): proxy lab units (module 09)
- [labs/upgrade](labs/upgrade): 7.0 → 8.0 upgrade rehearsal units and `upgrade-lab.sh` (module 11)
- [labs/advanced-topologies](labs/advanced-topologies): optional extensions
- [modules](modules): lesson content; module 08 is [modules/08-discovery-lld-api](modules/08-discovery-lld-api)
- [instructor](instructor): teaching notes, answer keys, rubrics
- [assessments](assessments): quizzes and checkpoints

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- Linux workstation with **rootless Podman 4.4 or newer** (needed for Quadlet)
- A systemd **user session** (`systemctl --user` works)
- 8 GB RAM minimum, 16 GB preferred
- 20 GB free disk space
- Internet access to pull container images the first time

No root access and no Docker are used anywhere in this course.

### Keeping lingering sessions alive

Quadlet services are user services. The lab units are never enabled at boot, but to let a running lab keep running after you log out, enable lingering once for your account:

```bash
loginctl enable-linger "$USER"
```

This is optional for a single sitting at a desktop session. You still start the lab yourself with `scripts/start.sh`.

[↑ Back to TOC](#table-of-contents)

## Completion Standard

You have completed the course when you can build the lab from scratch, instrument multiple hosts, create reusable templates, design actionable triggers, automate through the API, deploy proxies, back up and restore the database, rehearse a version upgrade, recover from common failures, and present a working capstone deployment.

[↑ Back to TOC](#table-of-contents)

## License

Copyright (C) 2026 UncleJS. This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

The full text is in [LICENSE](LICENSE).

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
