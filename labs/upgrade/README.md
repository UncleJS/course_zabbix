# Upgrade Rehearsal Lab (7.0 LTS to 8.0 LTS)

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

A separate, throw-away Zabbix 7.0 LTS installation in its own pod, `zbx-upg`, used to practise the move to 8.0 LTS: take a backup, switch the images, let the server upgrade the database schema, check the result and, if needed, roll back. It runs next to the core lab without touching it.

## Table of Contents

- [What You Get](#what-you-get)
- [Upgrade Flow](#upgrade-flow)
- [Prerequisites](#prerequisites)
- [Rehearsal Steps](#rehearsal-steps)
  - [1. Start Zabbix 7.0](#1-start-zabbix-70)
  - [2. Add Something Worth Keeping](#2-add-something-worth-keeping)
  - [3. Back Up the Database](#3-back-up-the-database)
  - [4. Upgrade to 8.0](#4-upgrade-to-80)
  - [5. Check the Result](#5-check-the-result)
  - [6. Roll Back (Optional)](#6-roll-back-optional)
- [What the Server Log Shows](#what-the-server-log-shows)
- [Commands](#commands)
- [Units and Names](#units-and-names)
- [Clean Up](#clean-up)
- [Troubleshooting](#troubleshooting)
- [Further Reading](#further-reading)

## What You Get

| Item | Value |
|------|-------|
| Pod | `zbx-upg` (default rootless network, not `zbx-net`) |
| Frontend | <http://127.0.0.1:12212/> (Admin / zabbix) |
| Start version | Zabbix 7.0.32 (`alpine-7.0.32` images) |
| Target version | Zabbix 8.0.0 (`alpine-8.0.0` images) |
| Database | MariaDB 11.8 in `zbx-upg-mariadb`, data in volume `zbx-upg-mariadb-data` |
| Backups | volume `zbx-backup`, mounted at `/backup` |
| Driver script | `labs/upgrade/upgrade-lab.sh` |

The rehearsal reuses the core lab's Podman secrets (`zbx-db-password`, `zbx-db-root-password`) and the `zbx-backup` volume. The database port is never published.

[↑ Back to TOC](#table-of-contents)

## Upgrade Flow

```mermaid
flowchart LR
    A[start<br/>7.0.32 running] --> B[backup<br/>mariadb-dump to zbx-backup]
    B --> C[upgrade<br/>stop web and server]
    C --> D[switch images<br/>to alpine-8.0.0]
    D --> E[server starts<br/>automatic DB upgrade]
    E --> F[web starts<br/>frontend reports 8.0.0]
    F -->|problem found| G[rollback<br/>7.0 units and restore dump]
    G --> A
```

Zabbix upgrades the database schema itself: when an 8.0 server finds a 7.0 database, it applies the mandatory patches before it starts monitoring. There is no separate upgrade tool. The only safety net is the backup you take first.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- The core lab is installed: `scripts/install.sh` has run. It creates the secrets and the `zbx-backup` volume and installs the rehearsal units with everything else.
- About 2 GB of free space for the extra 7.0 images.
- The core lab does not have to be running.

[↑ Back to TOC](#table-of-contents)

## Rehearsal Steps

Run every command from the repository root.

### 1. Start Zabbix 7.0

```bash
labs/upgrade/upgrade-lab.sh start
```

The first run pulls the 7.0.32 images and creates the 7.0 schema; this takes one to two minutes. Then check the version the API reports:

```bash
curl -s -X POST -H 'Content-Type: application/json-rpc' \
  -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
  http://127.0.0.1:12212/api_jsonrpc.php
```

Expected: `{"jsonrpc":"2.0","result":"7.0.32","id":1}`.

[↑ Back to TOC](#table-of-contents)

### 2. Add Something Worth Keeping

Log in at <http://127.0.0.1:12212/> and create a host (for example `pre-upgrade-host` in *Linux servers*), a user group or a dashboard. You will look for it after the upgrade and after a rollback.

[↑ Back to TOC](#table-of-contents)

### 3. Back Up the Database

```bash
labs/upgrade/upgrade-lab.sh backup
```

This runs inside the MariaDB container, under `bash -o pipefail` so a failed dump is never reported as a success. The password comes from the container environment through `MYSQL_PWD`, so it never appears on a command line:

```bash
export MYSQL_PWD="${MARIADB_PASSWORD}"
mariadb-dump -u zabbix --single-transaction --quick --triggers --no-tablespaces zabbix \
  | gzip -c > /backup/zbx-upg-7.0.32-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz.part \
  && mv /backup/zbx-upg-7.0.32-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz.part /backup/zbx-upg-7.0.32-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz
```

`--single-transaction` gives a consistent dump without locking the tables. The file name carries the Zabbix version and the UTC time of the dump. The script then checks the file (`gzip -t`, and the last line must be mariadb-dump's `-- Dump completed` trailer) and records it as the **rollback point** in `~/.local/state/course-zabbix/upgrade/pre-upgrade-backup`. A fresh 7.0 database gives a file of about 4 MB.

In production you would also copy the server and frontend configuration and stop the server before the dump, so no new data arrives. The script stops the server in the next step instead.

[↑ Back to TOC](#table-of-contents)

### 4. Upgrade to 8.0

```bash
labs/upgrade/upgrade-lab.sh upgrade
```

The script:

1. refuses to run unless a backup is recorded for this rehearsal and still passes the same check;
2. stops `zbx-upg-web` and `zbx-upg-server` (the database keeps running);
3. records the target tag in `~/.local/state/course-zabbix/upgrade/tag` and writes the Quadlet drop-ins `zbx-upg-server.container.d/image.conf` and `zbx-upg-web.container.d/image.conf` (one `Image=...:alpine-8.0.0` line each) next to the installed units, then runs `systemctl --user daemon-reload`. The unit files themselves stay on 7.0, so rerunning `scripts/install.sh` does not undo the upgrade;
4. starts the server and follows its log until it reports `database upgrade fully completed` or `server #0 started` (or the server is healthy), and stops early if it reports `database upgrade failed`;
5. waits for the server health check, then starts the frontend.

On the lab machine the whole step took about 17 seconds, of which the schema upgrade took 3 seconds. A production database with years of history takes much longer: plan the downtime.

[↑ Back to TOC](#table-of-contents)

### 5. Check the Result

```bash
labs/upgrade/upgrade-lab.sh status
curl -s -X POST -H 'Content-Type: application/json-rpc' \
  -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
  http://127.0.0.1:12212/api_jsonrpc.php
```

Expected: both images are `alpine-8.0.0`, all four containers are healthy, and the API returns `"result":"8.0.0"`. Log in again and confirm that the host you created in step 2 is still there. Reload the browser page with the cache cleared, because the frontend files changed.

Things to check after a real upgrade:

- the *System information* widget shows no database version warning;
- proxies must also run 8.0 to send data (an outdated proxy is reported as such and can only be partly used);
- agents of older versions keep working;
- read the upgrade notes for 8.0 before you upgrade production.

[↑ Back to TOC](#table-of-contents)

### 6. Roll Back (Optional)

A database that an 8.0 server has upgraded cannot be used by a 7.0 server. Going back means restoring the backup:

```bash
labs/upgrade/upgrade-lab.sh rollback
```

The script first checks the recorded pre-upgrade backup (it refuses before touching the database if the file is missing or damaged), stops web and server, removes the drop-ins (back to 7.0), drops and recreates the `zabbix` database, loads exactly that recorded dump and starts 7.0 again. Newer files in `zbx-backup` are ignored. Any data written after the backup is lost. In the lab it took about 27 seconds; the API then reports `7.0.32` and the host from step 2 is back. You can run `upgrade` again afterwards.

[↑ Back to TOC](#table-of-contents)

## What the Server Log Shows

```bash
podman logs zbx-upg-server 2>&1 | grep -E 'Starting Zabbix|database version|mandatory|upgrade'
```

Output from the lab run (8.0.0 server on a 7.0.32 database):

```text
Starting Zabbix Server. Zabbix 8.0.0 (revision c81e276).
current database version (mandatory/optional): 07000000/07000030
required mandatory version: 08000000
mandatory patches were found
starting automatic database upgrade
completed 0% of database upgrade
...
completed 100% of database upgrade
database upgrade fully completed
```

The container entrypoint also logs `Database 'zabbix' already exists` and `Table 'zabbix.dbversion' already exists`. Both are expected here: they tell you it found an existing schema and will not create a new one.

[↑ Back to TOC](#table-of-contents)

## Commands

| Command | Does |
|---------|------|
| `labs/upgrade/upgrade-lab.sh start` | Pull the 7.0 images if missing and start pod `zbx-upg`. |
| `labs/upgrade/upgrade-lab.sh backup` | Dump the database to `zbx-backup`, verify it and (on 7.0) record it as the rollback point. |
| `labs/upgrade/upgrade-lab.sh upgrade` | Switch server and web to 8.0.0 and follow the schema upgrade. |
| `labs/upgrade/upgrade-lab.sh rollback` | Remove the drop-ins (back to 7.0) and restore the recorded pre-upgrade backup. |
| `labs/upgrade/upgrade-lab.sh status` | Show images, recorded version, rollback point, containers and backups. |
| `labs/upgrade/upgrade-lab.sh stop` | Stop the pod; data is kept. |
| `labs/upgrade/upgrade-lab.sh reset` | Stop, delete `zbx-upg-mariadb-data`, the recorded version and rollback point, and the drop-ins. |
| `labs/upgrade/upgrade-lab.sh -h` | Show help. |

[↑ Back to TOC](#table-of-contents)

## Units and Names

| Unit file (`labs/upgrade/quadlet/`) | Service | Creates |
|------|---------|---------|
| `zbx-upg.pod` | `zbx-upg-pod.service` | pod `zbx-upg`, publishes 127.0.0.1:12212 to 8080 |
| `zbx-upg-mariadb-data.volume` | `zbx-upg-mariadb-data-volume.service` | volume `zbx-upg-mariadb-data` |
| `zbx-upg-mariadb.container` | `zbx-upg-mariadb.service` | MariaDB 11.8 |
| `zbx-upg-server.container` | `zbx-upg-server.service` | Zabbix server (7.0.32, then 8.0.0) |
| `zbx-upg-web.container` | `zbx-upg-web.service` | Zabbix frontend (7.0.32, then 8.0.0) |

`upgrade` never edits a unit file. It adds drop-ins next to the installed copies in `~/.config/containers/systemd/course-zabbix/` (`zbx-upg-server.container.d/`, `zbx-upg-web.container.d/`), rendered from the version recorded in `~/.local/state/course-zabbix/upgrade/`. The unit files always describe the 7.0 starting point.

[↑ Back to TOC](#table-of-contents)

## Clean Up

```bash
labs/upgrade/upgrade-lab.sh reset      # start over from an empty 7.0 database
labs/upgrade/upgrade-lab.sh stop       # just stop it
```

`scripts/uninstall.sh` removes the rehearsal containers and pod along with the core lab. It keeps the recorded version and rollback point with the volumes; `--purge` removes the volumes, the backups, that state and the drop-ins.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Cause and fix |
|---------|---------------|
| `upgrade` says no backup is recorded | Run `backup` first (on 7.0); the script will not upgrade without a verified, recorded backup. `reset` clears the record. |
| The server keeps restarting after the switch | Read `podman logs zbx-upg-server`. A message about an unsupported database version means the MariaDB version is outside the range 8.0 supports. |
| The frontend shows a database version error | The frontend started before the schema upgrade finished. Run `systemctl --user restart zbx-upg-web`. |
| `rollback` says the recorded backup is missing or damaged | The database was not touched. Check `labs/upgrade/upgrade-lab.sh status` and `podman exec zbx-upg-mariadb ls -l /backup`. Without a good pre-upgrade dump, use `reset` and start over. |
| Port 12212 is in use | Another process uses it; stop it, or change `PublishPort=` in `zbx-upg.pod` and rerun `scripts/install.sh`. |

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Upgrade procedure (8.0 manual)](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade)
- [Upgrade notes for 8.0](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade_notes_800)
- [What's new in Zabbix 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew)
- [Database requirements](https://www.zabbix.com/documentation/8.0/en/manual/installation/requirements)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
