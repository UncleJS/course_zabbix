# Module 11: Backup, Upgrade, and Operations

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [What to back up](#what-to-back-up)
  - [A consistent database dump](#a-consistent-database-dump)
  - [A backup you haven't restored is a hope](#a-backup-you-havent-restored-is-a-hope)
  - [RPO and RTO](#rpo-and-rto)
  - [How a Zabbix upgrade works](#how-a-zabbix-upgrade-works)
  - [Before upgrading to 8.0](#before-upgrading-to-80)
  - [After the upgrade](#after-the-upgrade)
  - [Support lifecycle](#support-lifecycle)
  - [Operational cadence](#operational-cadence)
- [Lab](#lab)
  - [Part 1: Back up the core lab](#part-1-back-up-the-core-lab)
  - [Part 2: Export the configuration you own](#part-2-export-the-configuration-you-own)
  - [Part 3: Restore drill](#part-3-restore-drill)
  - [Part 4: Upgrade rehearsal from 7.0 to 8.0](#part-4-upgrade-rehearsal-from-70-to-80)
  - [Part 5: Roll back](#part-5-roll-back)
  - [Part 6: Write the runbook](#part-6-write-the-runbook)
  - [Part 7: Clean up](#part-7-clean-up)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- List everything a Zabbix installation needs to be rebuilt, not just the database.
- Take a consistent, verified MariaDB dump into the `zbx-backup` volume without putting a password on a command line.
- Restore that dump into a scratch database and prove that it is complete.
- State an RPO and an RTO and measure the lab against them.
- Rehearse the upgrade from Zabbix 7.0 LTS to 8.0 LTS, read the schema upgrade in the server log, and roll back.
- Work through the 8.0 pre-upgrade and post-upgrade checklists.
- Run Zabbix on a weekly and monthly routine, written down as a runbook.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 10](../10-performance-troubleshooting/README.md) completed.
- The core lab is installed and running (`scripts/status.sh`). `scripts/install.sh` also installed the upgrade rehearsal units and created the `zbx-backup` volume.
- About 2 GB of free disk space for the Zabbix 7.0 images used by the rehearsal.
- Port `12212` is free (the rehearsal frontend).
- Read [labs/upgrade/README.md](../../labs/upgrade/README.md) once; this module walks through it with the reasoning around each step.

[↑ Back to TOC](#table-of-contents)

## Lesson

### What to back up

The database holds almost everything Zabbix knows: configuration, history, trends, events, users. Almost everything is not everything. To rebuild the lab, or a production server, you need all of this:

| What | Where it lives in this course | How to keep it |
|---|---|---|
| Zabbix database | volume `zbx-mariadb-data` (MariaDB) | `mariadb-dump` into the `zbx-backup` volume, then copied off the machine |
| Container definitions | `quadlet/` and `labs/*/quadlet/` in the repo, installed to `~/.config/containers/systemd/course-zabbix/` | Git. Drop-ins you created by hand (module 10) are not in Git: move the ones you keep into the repo |
| Secrets | Podman secrets `zbx-db-password`, `zbx-db-root-password` | Keep the values in your password manager. Podman can't export a secret's value; you recreate it from the source |
| Custom images | `containers/` (toolbox, noisy target, webhook sink) | Git; rebuild with `scripts/build.sh` |
| Custom scripts | `scripts/`, plus any alert or external scripts you add | Git |
| Templates, media types, maps you built | In the database | Also export them as YAML (Part 2): readable, diffable, importable into a fresh install |
| Upgrade rehearsal state | `~/.local/state/course-zabbix/upgrade/` | Not needed for recovery; it only records the rehearsal's rollback point |

A dump on the same disk as the database protects you from mistakes, not from a lost disk. Copy dumps to another machine or to object storage.

[↑ Back to TOC](#table-of-contents)

### A consistent database dump

Zabbix uses InnoDB tables, so `mariadb-dump --single-transaction` reads a consistent snapshot without locking them; monitoring keeps running during the dump. The options used in this course:

| Option | Why |
|---|---|
| `--single-transaction` | Consistent snapshot of InnoDB tables without table locks |
| `--quick` | Stream rows instead of buffering whole tables in memory (big history tables) |
| `--triggers` | Include the database triggers. Zabbix 8.0 uses them: the optimized housekeeping fills the `housekeeper` table through database triggers, and a dump without them restores a database that silently stops cleaning up |
| `--no-tablespaces` | Skip tablespace information, which Zabbix doesn't use. MySQL refuses to dump it for a user without the `PROCESS` privilege; with MariaDB it is harmless, and the same command then works on both |

The dump runs **inside** the MariaDB container with `podman exec`, so the client and server versions match. The password comes from the container's own environment (the Podman secret `zbx-db-password`, mounted as `MARIADB_PASSWORD`) through `MYSQL_PWD`; it never appears on a command line or in your shell history. The output goes to `/backup`, the `zbx-backup` volume.

Two more habits from the upgrade script are worth copying:

- Write to `<file>.part` and rename only when the dump succeeded, under `pipefail`, so a half-written file never gets a valid name.
- Verify every file: `gzip -t`, and the last line must be mariadb-dump's trailer `-- Dump completed on …`.

Time stamps in file names are UTC, `yyyy-MM-dd_HH-mm-ss` (colons are awkward in file names).

[↑ Back to TOC](#table-of-contents)

### A backup you haven't restored is a hope

A restore drill loads the dump into a **scratch** database next to the live one and compares the two. It proves the file is complete and gives you a real number for how long a restore takes. Success criteria for this course:

- the restore finishes without an error;
- `dbversion.mandatory` matches the live database (`8000000` for Zabbix 8.0);
- the counts of hosts, items and triggers match, or differ only by changes made after the dump;
- the number of database triggers (`information_schema.triggers`) matches;
- you wrote down how long it took.

Never restore over the live `zabbix` database to "test" a backup.

[↑ Back to TOC](#table-of-contents)

### RPO and RTO

- **RPO** (recovery point objective): how much data you can afford to lose. With a nightly dump the RPO is up to 24 hours: everything since the last dump is gone after a restore.
- **RTO** (recovery time objective): how long until monitoring works again. It includes noticing the failure, getting the dump, restoring it and starting the stack, not just the restore command.

For most teams, losing a few hours of history hurts less than losing configuration. A nightly full dump plus YAML exports after every configuration change is a sensible start. If you need a smaller RPO, look at replication or file-system snapshots, and rehearse them the same way.

[↑ Back to TOC](#table-of-contents)

### How a Zabbix upgrade works

There is no separate upgrade tool. When a newer server starts against an older database, it checks the schema version in the `dbversion` table, applies the mandatory patches, and only then starts monitoring. Once that has happened, the old server can no longer use the database. The only way back is to restore the backup taken before the upgrade, which loses everything written after it.

```mermaid
flowchart TD
    A["Read the 8.0 upgrade notes<br/>work through the pre-upgrade checklist"] --> B["Back up and verify<br/>record the rollback point"]
    B --> C["Stop frontend and server<br/>database keeps running"]
    C --> D["Switch images to 8.0<br/>Quadlet drop-in, daemon-reload"]
    D --> E["Start the server<br/>automatic schema upgrade"]
    E --> F{"database upgrade<br/>fully completed?"}
    F -- yes --> G["Start the frontend<br/>post-upgrade validation"]
    F -- no --> R["Roll back"]
    G --> H{"Validation passes?"}
    H -- yes --> I["Upgrade proxies one by one<br/>then agents when convenient"]
    H -- no --> R
    R --> R1["Stop server and frontend<br/>back to 7.0 images"]
    R1 --> R2["Drop and recreate the database<br/>restore the recorded backup"]
    R2 --> R3["Start 7.0 and check<br/>data after the backup is lost"]
```

Order matters in a real installation:

1. **Server and frontend together.** The frontend must be the same major version as the server.
2. **Proxies right after the server.** An 8.0 server still accepts data from 7.0 proxies, but they get limited functionality: data collection, remote commands and immediate checks work, configuration updates don't. Upgrade them one after another.
3. **Agents whenever convenient.** Agent upgrades are optional; older agents keep working (agents older than 1.6 are no longer supported in 8.0).

A proxy that uses SQLite (as in this course) keeps no data worth upgrading: if its database file is too old, the 8.0 proxy deletes it and creates a new one. Any data it had buffered but not yet sent is lost, so let proxies drain before you upgrade them.

[↑ Back to TOC](#table-of-contents)

### Before upgrading to 8.0

Work through this list for every installation. The items come from the 8.0 upgrade notes; read the full notes before a production upgrade.

**Platform**

- [ ] Database version is supported: MariaDB 10.11 or newer, MySQL 8.4 or newer, PostgreSQL 15 or newer, TimescaleDB 2.20 or newer. The lab runs MariaDB 11.8.
- [ ] If history is in Elasticsearch, it is version 8.0.0 or newer. An 8.0 server doesn't start with an older Elasticsearch, and `AllowUnsupportedDBVersions` doesn't override that.
- [ ] Database and tables use `utf8mb4` with `utf8mb4_bin`. Convert `utf8mb3` before the upgrade (see *Repairing Zabbix database character set and collation*). Check with:

  ```sql
  SELECT @@character_set_database, @@collation_database;
  SELECT table_name, table_collation FROM information_schema.tables
   WHERE table_schema = 'zabbix' AND table_collation <> 'utf8mb4_bin';
  ```

- [ ] PHP 8.2 or newer for package-based frontends (the container images include it).
- [ ] With binary logging on and no superuser privilege, `log_bin_trust_function_creators = 1` may be needed during the upgrade. The lab has binary logging off (`@@log_bin = 0`).
- [ ] Enough disk space and time: the schema upgrade of a large database can take a long time. Rehearse on a copy to measure it.

**Configuration that changes meaning**

- [ ] **Removed macros.** Replace them in triggers, actions and media type messages before the upgrade:

  | Removed | Use instead |
  |---|---|
  | `{ACK.DATE}`, `{ACK.TIME}`, `{ACK.MESSAGE}` | `{EVENT.UPDATE.DATE}`, `{EVENT.UPDATE.TIME}`, `{EVENT.UPDATE.MESSAGE}` |
  | `{EVENT.ACK.HISTORY}` | `{EVENT.UPDATE.HISTORY}` |
  | `{HOSTNAME<1-9>}`, `{IPADDRESS<1-9>}` | `{HOST.HOST<1-9>}`, `{HOST.IP<1-9>}` |
  | `{PROFILE.*}` | `{INVENTORY.*}` |
  | `{TRIGGER.COMMENT}` | `{TRIGGER.DESCRIPTION}` |
  | `{TRIGGER.KEY}` | `{ITEM.KEY}` |
  | `{STATUS}` | `{TRIGGER.STATUS}` |
  | `{USER.ALIAS}` | `{USER.USERNAME}` |

- [ ] **API access in user roles.** In 8.0 an empty *Allow list* means "deny everything". The upgrade adds `*` to roles that had an empty Allow list, so they keep full API access; review each role in *Users → User roles* afterwards. New roles start with API access disabled.
- [ ] **Removed API methods.** The `hostinterface.*` methods are gone; scripts that use them must change interfaces through `host.update`. They are also removed from roles' API lists.
- [ ] **Templates are not upgraded automatically.** The upgrade changes the schema, not your templates. Out-of-the-box templates must be re-imported by hand (see *Template upgrade*). 8.0 templates and media types that use HTTPS verify TLS certificates by default (`{$HTTP.TLS.VERIFY}`).
- [ ] **Recovery expressions** are now also evaluated for events without a problem in complex event processing; check triggers that relied on the old behaviour.
- [ ] Custom frontend themes named `blue-classic`, `dark-classic` or `dark-blue-theme`, or a media type named `Push notification`, must be renamed first.
- [ ] `HistoryStorageURL`, `HistoryStorageTypes` and `HistoryStorageDateIndex` are deprecated in favour of `HistoryProvider` (module 10).
- [ ] Saved filter tabs in the frontend are reset where filter parameters moved.
- [ ] Coming from older than 7.0: also read the 7.2 and 7.4 upgrade notes (for example, Oracle as a database was dropped in 7.2, PCRE in 7.4).

**Process**

- [ ] Backup taken, verified and recorded as the rollback point; restore rehearsed.
- [ ] Maintenance window agreed; alert recipients know that monitoring stops during the upgrade.
- [ ] Rollback criteria decided in advance: what would make you roll back, and by when.

[↑ Back to TOC](#table-of-contents)

### After the upgrade

Check these before you declare the upgrade done:

- [ ] The server log shows `database upgrade fully completed` and no repeated errors (`podman logs zbx-server`).
- [ ] The API reports the new version: `apiinfo.version` returns `8.0.x`.
- [ ] *Reports → System information*: server running, no database version warning, values per second back at the baseline from module 10.
- [ ] *Administration → Queue*: the queue drains within a few minutes.
- [ ] *Monitoring → Problems*: no wave of new problems from changed templates or macros.
- [ ] Proxies: each is upgraded and shows as current in *Administration → Proxies*.
- [ ] Actions: send a test alert end to end (module 06).
- [ ] *Users → User roles*: API access and Allow lists as intended.
- [ ] Out-of-the-box templates re-imported where you want the 8.0 versions.
- [ ] Browser cache cleared; dashboards render.
- [ ] A fresh backup taken on 8.0. The pre-upgrade backup stays the rollback point until you decide the upgrade is final.

[↑ Back to TOC](#table-of-contents)

### Support lifecycle

Zabbix publishes support dates for every release. LTS releases get three years of full support and two more of limited (security and critical) support. Dates from the Zabbix life cycle page:

| Release | Released | Full support until | Limited support until |
|---|---|---|---|
| 6.0 LTS | 2022-02-08 | 2025-02-28 (ended) | 2027-02-28 |
| 7.0 LTS | 2024-06-04 | 2027-06-30 | 2029-06-30 |
| 7.4 | 2025-07-01 | 2026-11-12 (ended) | 2027-05-31 |
| 8.0 LTS | 2026-11-05 | 2029-11-30 | 2031-11-30 |

Plan LTS to LTS upgrades well inside the full support window of the version you run, not when it ends.

[↑ Back to TOC](#table-of-contents)

### Operational cadence

Upgrades are rare; routine keeps the installation healthy between them.

| When | Task |
|---|---|
| Daily (automated) | Database dump, verified, copied off the machine; alert if it fails or is missing |
| Weekly | Review the health dashboard and queue against the baseline; review unsupported items; check that the last dump exists and verifies |
| Weekly | Look at problems that were open more than a week, and triggers that flap; fix or tune them |
| Monthly | Restore drill into a scratch database; record the time taken |
| Monthly | Review users, roles and API tokens; remove tokens that are unused or past their purpose |
| Monthly | Apply Zabbix patch releases (8.0.x) after reading their release notes |
| Quarterly | Review housekeeping and database growth; review templates against the out-of-the-box versions |
| Before each upgrade | Rehearsal on a copy, using the checklists above |

Write the routine down as a runbook (Part 6), so it doesn't depend on one person remembering it.

[↑ Back to TOC](#table-of-contents)

## Lab

Run all commands from the repository root.

### Part 1: Back up the core lab

1. Take a dump of the running core lab into the `zbx-backup` volume:

   ```bash
   ts=$(date -u '+%Y-%m-%d_%H-%M-%S')
   podman exec zbx-mariadb bash -o errexit -o pipefail -c '
     export MYSQL_PWD="${MARIADB_PASSWORD}"
     mariadb-dump -u zabbix --single-transaction --quick --triggers --no-tablespaces zabbix \
       | gzip -c > "$1.part" && mv "$1.part" "$1"' bash "/backup/zbx-core-${ts}-utc.sql.gz"
   ```

   The single quotes keep `${MARIADB_PASSWORD}` from expanding on the host; it expands inside the container. `$1` is the file name passed after `bash`. On the lab machine the dump took under one second.
2. Verify it:

   ```bash
   podman exec zbx-mariadb bash -c 'f=$(ls -1t /backup/zbx-core-*.sql.gz | head -n 1)
     ls -l "$f"; gzip -t "$f" && echo gzip-ok; gunzip -c "$f" | tail -n 1'
   ```

   Expected (size and time differ):

   ```text
   -rw-r--r--. 1 root root 5005504 Dec 19 00:54 /backup/zbx-core-2026-12-19_00-54-07-utc.sql.gz
   gzip-ok
   -- Dump completed on 2026-12-19  0:54:07
   ```

3. Check that the database triggers are in the dump. Compare the live count with the count in the file:

   ```bash
   scripts/toolbox.sh mariadb -h 127.0.0.1 -u zabbix -N -e \
     "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='zabbix';"
   podman exec zbx-mariadb bash -c 'gunzip -c "$(ls -1t /backup/zbx-core-*.sql.gz | head -n 1)" | grep -c "50003 trigger"'
   ```

   Both numbers must be equal (91 in the lab).

[↑ Back to TOC](#table-of-contents)

### Part 2: Export the configuration you own

Export your own template from module 05 as YAML, so it can be read, diffed and imported anywhere:

```bash
scripts/toolbox.sh bash -s <<'EOF'
set -euo pipefail
tid=$(zapi template.get '{"output":["templateid"],"filter":{"host":"Course Linux baseline"}}' | jq -r '.result[0].templateid')
f="/backup/course-linux-baseline-$(date -u '+%Y-%m-%d_%H-%M-%S')-utc.yaml"
zapi configuration.export "{\"format\":\"yaml\",\"options\":{\"templates\":[\"$tid\"]}}" | jq -r .result > "$f"
head -n 3 "$f"
EOF
```

Expected: the first lines of the export, starting with `zabbix_export:` and `version: '8.0'`. Do the same for the media type (`"mediaTypes":[…]`) and any host groups and hosts you want to recreate. In a real setup, commit these exports to a configuration repository after every change.

[↑ Back to TOC](#table-of-contents)

### Part 3: Restore drill

1. Restore the newest dump into a scratch database `zabbix_restore`. Creating another database needs the root account; its password comes from the secret `zbx-db-root-password`, again through `MYSQL_PWD`:

   ```bash
   time podman exec zbx-mariadb bash -o errexit -o pipefail -c '
     export MYSQL_PWD="${MARIADB_ROOT_PASSWORD}"
     f=$(ls -1t /backup/zbx-core-*.sql.gz | head -n 1)
     mariadb -u root -e "DROP DATABASE IF EXISTS zabbix_restore;
       CREATE DATABASE zabbix_restore CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;"
     gunzip -c "$f" | mariadb -u root zabbix_restore'
   ```

   On the lab machine this took about 5 seconds. Write your time down: it is the restore part of your RTO.
2. Compare the restored database with the live one:

   ```bash
   podman exec zbx-mariadb bash -c 'export MYSQL_PWD="${MARIADB_ROOT_PASSWORD}"; mariadb -u root -t -e "
   SELECT \"zabbix\" AS db, (SELECT mandatory FROM zabbix.dbversion) AS dbversion,
     (SELECT COUNT(*) FROM zabbix.hosts) AS hosts, (SELECT COUNT(*) FROM zabbix.items) AS items,
     (SELECT COUNT(*) FROM zabbix.triggers) AS triggers,
     (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema=\"zabbix\") AS db_triggers
   UNION ALL
   SELECT \"zabbix_restore\", (SELECT mandatory FROM zabbix_restore.dbversion),
     (SELECT COUNT(*) FROM zabbix_restore.hosts), (SELECT COUNT(*) FROM zabbix_restore.items),
     (SELECT COUNT(*) FROM zabbix_restore.triggers),
     (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema=\"zabbix_restore\");"'
   ```

   Expected (your counts differ; the two rows must match each other):

   ```text
   +----------------+-----------+-------+-------+----------+-------------+
   | db             | dbversion | hosts | items | triggers | db_triggers |
   +----------------+-----------+-------+-------+----------+-------------+
   | zabbix         |   8000000 |   457 | 21273 |     7718 |          91 |
   | zabbix_restore |   8000000 |   457 | 21273 |     7718 |          91 |
   +----------------+-----------+-------+-------+----------+-------------+
   ```

3. See the RPO in action: create any host in the frontend (for example `after-backup-host` in `Course/Linux targets`), run the comparison again, and note that the live database now has one host more than the restore. That host would be lost in a real restore.
4. Delete the scratch database and the test host:

   ```bash
   podman exec zbx-mariadb bash -c 'export MYSQL_PWD="${MARIADB_ROOT_PASSWORD}"; mariadb -u root -e "DROP DATABASE zabbix_restore;"'
   ```

   Delete `after-backup-host` in *Data collection → Hosts*.

A real restore of the live database follows the same steps as the rollback in Part 5: stop `zbx-web` and `zbx-server`, drop and recreate `zabbix`, load the dump, start the server, then the frontend.

[↑ Back to TOC](#table-of-contents)

### Part 4: Upgrade rehearsal from 7.0 to 8.0

The rehearsal runs a separate Zabbix 7.0.32 stack in the pod `zbx-upg` (frontend on port 12212), next to the core lab, and upgrades it to 8.0.0. The script `labs/upgrade/upgrade-lab.sh` does the steps of the flowchart above and refuses to skip the backup.

1. Start Zabbix 7.0:

   ```bash
   labs/upgrade/upgrade-lab.sh start
   curl -s -X POST -H 'Content-Type: application/json-rpc' \
     -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
     http://127.0.0.1:12212/api_jsonrpc.php
   ```

   The first start pulls the 7.0 images and creates the schema (72 seconds on the lab machine, including the pulls). Expected: `{"jsonrpc":"2.0","result":"7.0.32","id":1}`.
2. Log in at `http://127.0.0.1:12212/` (`Admin` / `zabbix`) and create a host `pre-upgrade-host` in the group *Linux servers*. You will look for it after the upgrade and after the rollback.
3. Work through the pre-upgrade checklist for this stack. At least run the character set check:

   ```bash
   podman exec zbx-upg-mariadb bash -c 'export MYSQL_PWD="${MARIADB_PASSWORD}"; mariadb -u zabbix zabbix -e "
     SELECT @@version, @@character_set_database, @@collation_database, @@log_bin;"'
   ```

   Expected: `11.8.x-MariaDB…`, `utf8mb4`, `utf8mb4_bin`, `0`.
4. Back up. The script dumps to `/backup/zbx-upg-7.0.32-<yyyy-MM-dd_HH-mm-ss>-utc.sql.gz`, verifies the file and records it as the rollback point:

   ```bash
   labs/upgrade/upgrade-lab.sh backup
   ```

   Expected (time stamps differ):

   ```text
   [2026-12-19 01:02:21] Dumping database zabbix (Zabbix 7.0.32) to zbx-backup:/backup/zbx-upg-7.0.32-2026-12-19_01-02-21-utc.sql.gz
   -rw-r--r--. 1 root root 4108656 Dec 19 01:02 /backup/zbx-upg-7.0.32-2026-12-19_01-02-21-utc.sql.gz
   [2026-12-19 01:02:21] Backup verified and recorded as the rollback point
   ```

5. Try to make a mistake on purpose: run `labs/upgrade/upgrade-lab.sh reset`, then `start`, then `upgrade` without a backup. The script stops with `no backup recorded for this rehearsal; run: labs/upgrade/upgrade-lab.sh backup`. This is the guard you want in any upgrade procedure. Repeat steps 2 and 4 afterwards.
6. Upgrade:

   ```bash
   labs/upgrade/upgrade-lab.sh upgrade
   ```

   The script stops the frontend and the server, writes Quadlet drop-ins `zbx-upg-server.container.d/image.conf` and `zbx-upg-web.container.d/image.conf` that switch the images to `alpine-8.0.0`, reloads systemd, starts the server, follows its log, and starts the frontend when the server is healthy. The unit files themselves still say 7.0.
7. Read the schema upgrade in the server log:

   ```bash
   podman logs zbx-upg-server 2>&1 | grep -E 'Starting Zabbix Server|database version|mandatory|database upgrade'
   ```

   Expected (timestamps removed):

   ```text
   Starting Zabbix Server. Zabbix 8.0.0 (revision c81e276).
   current database version (mandatory/optional): 07000000/07000030
   required mandatory version: 08000000
   mandatory patches were found
   starting automatic database upgrade
   completed 0% of database upgrade
   …
   completed 100% of database upgrade
   database upgrade fully completed
   ```

   On the lab machine the whole `upgrade` step took about 18 seconds, the schema upgrade itself about 3 (from `starting automatic database upgrade` at 01:02:24 to `database upgrade fully completed` at 01:02:27). A production database with years of history takes far longer.
8. Validate with the post-upgrade checklist. At least:

   ```bash
   labs/upgrade/upgrade-lab.sh status
   curl -s -X POST -H 'Content-Type: application/json-rpc' \
     -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
     http://127.0.0.1:12212/api_jsonrpc.php
   ```

   Expected (times differ):

   ```text
   Server image : docker.io/zabbix/zabbix-server-mysql:alpine-8.0.0
   Web image    : docker.io/zabbix/zabbix-web-nginx-mysql:alpine-8.0.0
   Recorded tag : alpine-8.0.0
   Rollback to  : /backup/zbx-upg-7.0.32-2026-12-19_01-02-21-utc.sql.gz
     zbx-upg-infra      Up 55 seconds
     zbx-upg-mariadb    Up 55 seconds (healthy)
     zbx-upg-server     Up 15 seconds (healthy)
     zbx-upg-web        Up 5 seconds (healthy)
   …
   {"jsonrpc":"2.0","result":"8.0.0","id":1}
   ```

   Log in again (clear the browser cache), confirm `pre-upgrade-host` is still there, and open *Users → User roles*. The upgraded default roles *User role*, *Admin role* and *Super admin role* still have API access enabled with an empty **Deny** list, which means "all methods". Compare with the core lab, a fresh 8.0 installation: there *User role* and *Admin role* have API access disabled. Only roles that were in Allow-list mode with an empty list get `*` added by the upgrade. Decide per role whether that access is still wanted.

[↑ Back to TOC](#table-of-contents)

### Part 5: Roll back

Assume validation failed. A 7.0 server can't use the upgraded database, so rolling back means restoring the recorded pre-upgrade dump.

1. Optional: take a backup of the upgraded state first. The script names it with the 8.0 version and keeps the pre-upgrade file as the rollback point:

   ```bash
   labs/upgrade/upgrade-lab.sh backup
   ```

2. Roll back:

   ```bash
   labs/upgrade/upgrade-lab.sh rollback
   ```

   The script checks the recorded backup before it touches anything, stops the frontend and the server, removes the drop-ins (back to 7.0), drops and recreates the `zabbix` database, loads the dump and starts 7.0 again. It took about 27 seconds in the lab:

   ```text
   [2026-12-19 01:02:41] Rolling back to alpine-7.0.32 with /backup/zbx-upg-7.0.32-2026-12-19_01-02-21-utc.sql.gz
   [2026-12-19 01:03:07] Rolled back to docker.io/zabbix/zabbix-server-mysql:alpine-7.0.32: http://127.0.0.1:12212/
   ```
3. Check: `labs/upgrade/upgrade-lab.sh status` shows the `alpine-7.0.32` images, the API returns `7.0.32`, and `pre-upgrade-host` is there. Anything created after the backup is gone.
4. Record in your notes: the time the backup, the upgrade and the rollback each took, and what you would check differently in production.

[↑ Back to TOC](#table-of-contents)

### Part 6: Write the runbook

Write a runbook for the core lab, as if you were handing it to the next on-call engineer. Use this template:

```text
Runbook: Zabbix (zbx-core)
Owner:            <team or person>
Last reviewed:    yyyy-MM-dd

Service overview
  Pod, containers, published ports, where the units and secrets come from.

Daily / weekly / monthly tasks
  Task | command or screen | expected result | what to do if it fails

Backup
  Command, where the files go, how they leave the machine, retention.
  RPO: <hours>   RTO: <minutes>, measured on yyyy-MM-dd

Restore
  Step-by-step, with the verification query and success criteria.

Upgrade (patch release 8.0.x)
  Pre-checks, backup, image change, validation, rollback trigger.

Upgrade (next LTS)
  Link to the checklists; rehearsal required first.

Contacts and escalation
  Who to call, in which order, for the database, the host, the network.
```

Fill in the RPO and RTO with what you measured in Parts 1 and 3. All dates in `yyyy-MM-dd`, times in UTC.

[↑ Back to TOC](#table-of-contents)

### Part 7: Clean up

1. Stop the rehearsal, or reset it to an empty 7.0 database to run it again later:

   ```bash
   labs/upgrade/upgrade-lab.sh stop
   labs/upgrade/upgrade-lab.sh reset      # optional: deletes the rehearsal database and its recorded state
   ```

2. List the files in the backup volume and delete the ones you don't need:

   ```bash
   podman exec zbx-mariadb ls -l /backup
   podman exec zbx-mariadb sh -c 'rm -f /backup/zbx-upg-*.sql.gz'
   ```

   Keep at least one verified dump of the core lab for module 12.

`scripts/uninstall.sh` removes the rehearsal containers and pod together with the core lab; `--purge` also removes the volumes, including `zbx-backup` and every dump in it.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- A verified dump of the core lab in `zbx-backup`, named with a UTC time stamp, with the same number of database triggers as the live database.
- A YAML export of your own template.
- A restore into `zabbix_restore` whose counts matched the live database, and a measured restore time.
- An upgrade rehearsal: 7.0.32 → 8.0.0 with the schema upgrade visible in the log, `pre-upgrade-host` kept, then a rollback to 7.0.32 from the recorded backup.
- A runbook with the daily, weekly and monthly routine, and your measured RPO and RTO.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| `MARIADB_PASSWORD: unbound variable` or an empty password | Did the variable expand on the host? | Keep the script in single quotes so it expands inside the container |
| Dump file exists but `gzip -t` fails | Disk full, or the dump was interrupted | Check free space in the volume; take a new dump. The `.part` pattern prevents a broken file from getting the final name |
| Restore fails with `Access denied` on `CREATE DATABASE` | Used the `zabbix` user | Use the root account through `MARIADB_ROOT_PASSWORD` for the scratch database |
| `db_triggers` is 0 after the restore | Dump made without `--triggers` | Take a new dump with `--triggers` |
| `upgrade` says no backup is recorded | The rehearsal was reset or never backed up | Run `labs/upgrade/upgrade-lab.sh backup` on 7.0 first |
| Upgraded server keeps restarting | `podman logs zbx-upg-server` | An unsupported database version or character set stops the server; roll back and fix the cause |
| Frontend shows a database version error after the upgrade | The frontend started before the schema upgrade finished | `systemctl --user restart zbx-upg-web.service` |
| Port 12212 in use | `ss -ltnp \| grep 12212` | Stop whatever uses it; the port is reserved for this rehearsal |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can list what must be backed up besides the database, and how each item is kept.
- You took, verified and restored a dump, and know how long each took.
- You can state the lab's RPO and RTO and explain what would shrink them.
- You can explain why rolling back an upgrade loses data, and how the rehearsal script protects the rollback point.
- You can name at least five items on the 8.0 pre-upgrade checklist.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why is a database dump alone not enough to rebuild this installation?
2. What does `--single-transaction` give you, and which table engine does it rely on?
3. Why must a Zabbix 8.0 dump include database triggers?
4. What is the difference between RPO and RTO, and which one does a nightly dump set?
5. Why can't a 7.0 server start on a database that an 8.0 server has opened?
6. In which order do you upgrade server, frontend, proxies and agents, and why?
7. What happens to a role with an empty API Allow list during the upgrade to 8.0, and what should you do afterwards?
8. Your triggers use `{TRIGGER.COMMENT}` in an alert message. What happens after the upgrade, and what is the fix?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Upgrade procedure](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade)
- [Zabbix 8.0: Upgrade from containers](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade/containers)
- [Zabbix 8.0: What's new and upgrade notes](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew#upgrade-notes)
- [Zabbix 7.2: Upgrade notes](https://www.zabbix.com/documentation/7.2/en/manual/installation/upgrade_notes_720) and [Zabbix 7.4: Upgrade notes](https://www.zabbix.com/documentation/7.4/en/manual/installation/upgrade_notes) (when coming from 7.0)
- [Zabbix 8.0: Requirements](https://www.zabbix.com/documentation/8.0/en/manual/installation/requirements) (supported database versions)
- [Zabbix 8.0: Version compatibility](https://www.zabbix.com/documentation/8.0/en/manual/appendix/compatibility)
- [Zabbix 8.0: Repairing database character set and collation](https://www.zabbix.com/documentation/8.0/en/manual/appendix/install/db_charset_coll)
- [Zabbix 8.0: Template upgrade](https://www.zabbix.com/documentation/8.0/en/manual/config/templates_out_of_the_box#template-upgrade)
- [Zabbix 8.0: Configuration export and import](https://www.zabbix.com/documentation/8.0/en/manual/config/xml_export_import)
- [Zabbix life cycle and release policy](https://www.zabbix.com/life_cycle_and_release_policy)
- [MariaDB: mariadb-dump](https://mariadb.com/docs/server/clients-and-utilities/backup-restore-and-import-clients/mariadb-dump)
- [Upgrade rehearsal lab](../../labs/upgrade/README.md)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
