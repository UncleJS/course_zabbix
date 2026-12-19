# Module 10: Performance and Troubleshooting

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [A fixed troubleshooting order](#a-fixed-troubleshooting-order)
  - [Zabbix monitors itself: internal items](#zabbix-monitors-itself-internal-items)
  - [The Zabbix server health template and dashboard](#the-zabbix-server-health-template-and-dashboard)
  - [The queue](#the-queue)
  - [Runtime control](#runtime-control)
  - [Tuning the server with a Quadlet drop-in](#tuning-the-server-with-a-quadlet-drop-in)
  - [Housekeeping, history and trends](#housekeeping-history-and-trends)
  - [Preprocessing cost and throttling](#preprocessing-cost-and-throttling)
  - [Unsupported items](#unsupported-items)
  - [Where history can live in 8.0](#where-history-can-live-in-80)
- [Lab](#lab)
  - [Part 1: Baseline the server's health](#part-1-baseline-the-servers-health)
  - [Part 2: The aggressive interval drill](#part-2-the-aggressive-interval-drill)
  - [Part 3: Fix the cause, then look at capacity](#part-3-fix-the-cause-then-look-at-capacity)
  - [Part 4: Runtime control](#part-4-runtime-control)
  - [Part 5: The noisy neighbour](#part-5-the-noisy-neighbour)
  - [Part 6: Unsupported items and throttling](#part-6-unsupported-items-and-throttling)
  - [Part 7: Write the troubleshooting note](#part-7-write-the-troubleshooting-note)
  - [Part 8: Clean up](#part-8-clean-up)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Follow a fixed troubleshooting order: container and service, network, server processes, item state, trigger logic.
- Read Zabbix's view of its own health through internal items, the *Zabbix server health* template and its dashboard.
- Use *Administration → Queue* to find out which items are late and why.
- Run runtime control commands (`zabbix_server -R`) in the server container.
- Tune server processes and caches with a Quadlet drop-in instead of editing the unit in the repo.
- Explain housekeeping, history and trends, and what they cost the database.
- Cut preprocessing and storage load with throttling, and find and fix unsupported items.
- Write a short troubleshooting note that someone else can act on.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 04](../04-hosts-items-triggers/README.md) and [Module 05](../05-templates-dashboards/README.md) completed. You know how items, triggers and templates are created.
- The core lab is running (`scripts/status.sh` shows the pod and all containers up) and you can log in at `http://127.0.0.1:12200/` as `Admin`.
- `zbx-target-c` is running; its image includes `stress-ng`.
- The toolbox works: `scripts/toolbox.sh zapi apiinfo.version` prints `"8.0.0"` (or a later 8.0 patch).

[↑ Back to TOC](#table-of-contents)

## Lesson

### A fixed troubleshooting order

When something "doesn't work" in Zabbix, the cause sits in one of a few layers. Checking them in a fixed order, from the bottom up, stops you from rewriting a trigger expression when the agent container is simply stopped.

```mermaid
flowchart TD
    A["Symptom: no data, late data or a wrong alert"] --> B{"1. Container and service up?<br/>systemctl --user status, podman ps"}
    B -- no --> B1["Start or fix the unit; read podman logs"]
    B -- yes --> C{"2. Network path works?<br/>name resolves, port reachable"}
    C -- no --> C1["Fix DNS name, port, network or firewall"]
    C -- yes --> D{"3. Server processes keeping up?<br/>busy %, queue, caches"}
    D -- no --> D1["Reduce load or tune processes and caches"]
    D -- yes --> E{"4. Item state normal and values fresh?<br/>Latest data, Not supported filter"}
    E -- no --> E1["Fix key, permissions, interval or preprocessing"]
    E -- yes --> F{"5. Trigger logic right?<br/>expression, window, dependency, recovery"}
    F -- no --> F1["Fix the expression or the dependency"]
    F -- yes --> G["Check the action and media: module 06"]
```

Each layer has its own tool:

| Layer | Look at | Typical commands and places |
|---|---|---|
| 1. Container and service | Is the unit active, is the container healthy, what did it log? | `systemctl --user status zbx-server.service`, `podman ps --filter pod=zbx-core`, `podman logs --tail 50 zbx-server` |
| 2. Network | Does the name resolve and the port answer from where the poller runs? | ZBX/SNMP icons in *Data collection → Hosts*, `scripts/toolbox.sh zapi`, item *Test* button |
| 3. Server processes | Are pollers, preprocessors and history syncers saturated? Are caches full? | *Zabbix server health* dashboard, *Administration → Queue*, `zabbix_server -R diaginfo` |
| 4. Item state | Is the item *Not supported*? Are values arriving on time? | *Data collection → Hosts → Items* (filter *State*), *Monitoring → Latest data* |
| 5. Trigger logic | Does the expression match the data? Is a dependency or recovery expression holding it? | Trigger form, *Monitoring → Problems*, event details |

Write down what you checked at each layer as you go. That list becomes the troubleshooting note in Part 7.

[↑ Back to TOC](#table-of-contents)

### Zabbix monitors itself: internal items

**Internal items** (type *Zabbix internal*, keys starting with `zabbix[`) are computed by the server, or by a proxy, about itself. They need no agent. The ones you will use most:

| Key | Tells you | Rule of thumb |
|---|---|---|
| `zabbix[process,<type>,avg,busy]` | Percentage of time the processes of one type spent busy, averaged over the last minute. Types include `poller`, `agent poller`, `http agent poller`, `snmp poller`, `unreachable poller`, `trapper`, `preprocessing worker`, `history syncer`. | Above 75% for 10 minutes means that process type is the bottleneck. |
| `zabbix[queue]` | Number of enabled items whose value is late by 6 seconds or more. | Should be 0 or close to it. |
| `zabbix[queue,10m]` | Items late by 10 minutes or more. | Anything above 0 is real missing data. |
| `zabbix[wcache,history,pused]` | Percentage of the history write cache in use. Other modes: `values`, `index`, `trend`. | Rising steadily means history syncers or the database cannot keep up. |
| `zabbix[rcache,buffer,pused]` | Percentage of the configuration cache in use. | Raise `CacheSize` above 75%. |
| `zabbix[vcache,cache,mode]` | Value cache mode: `0` normal, `1` low-memory. | Low-memory mode slows trigger evaluation; raise `ValueCacheSize`. |
| `zabbix[preprocessing_queue]` | Values waiting to be preprocessed. | Grows when preprocessing workers fall behind. |
| `zabbix[items_unsupported]` | Count of unsupported items. | A sudden jump points at a template or permission change. |
| `zabbix[requiredperformance]` | New values per second the server is expected to receive (NVPS). | Your capacity planning number. |

Busy percentages and the cache values are recalculated every minute, so after you change something wait at least two minutes before you judge the result.

[↑ Back to TOC](#table-of-contents)

### The Zabbix server health template and dashboard

You don't have to build these items yourself. The host `Zabbix server` (the server monitoring its own container through `zbx-agent`) has two templates linked out of the box: *Linux by Zabbix agent* and **Zabbix server health**. The health template contains the internal items above, triggers on them and a template dashboard.

To open the dashboard: *Monitoring → Hosts*, find `Zabbix server`, click *Dashboards* in its row and pick *Zabbix server health*. It shows the values per second, the queue, the cache usage and the busy percentage of every process type on one page.

Some of the template's triggers, as they appear in the lab:

| Trigger | Expression (simplified) | Severity |
|---|---|---|
| Utilization of poller processes is high | `avg(/Zabbix server/zabbix[process,poller,avg,busy],10m)>75`, recovers below 65 | Average |
| More than 100 items have been missing data for over 10 minutes | `min(/Zabbix server/zabbix[queue,10m],10m)>100` | Warning |
| Excessive configuration cache usage | `max(/Zabbix server/zabbix[rcache,buffer,pused],10m)>75` | Average |
| Zabbix value cache working in low-memory mode | `last(/Zabbix server/zabbix[vcache,cache,mode])=1` | High |

The thresholds are macros on the template: `{$ZABBIX.SERVER.UTIL.MAX}` (75), `{$ZABBIX.SERVER.UTIL.MIN}` (65) and a context macro `{$ZABBIX.SERVER.UTIL.MAX:"value cache"}` (95). Override them on the host, not in the template, so the next template upgrade doesn't overwrite your change.

Proxies have matching templates (*Zabbix proxy health*, *Remote Zabbix proxy health*). Link one to each proxy host you run (module 09).

[↑ Back to TOC](#table-of-contents)

### The queue

*Administration → Queue* lists items that should have been collected and weren't. It has three views, chosen from the drop-down at the top left:

- **Queue overview**: late items per item type, in columns for items waiting 5-10 seconds, 10-30 seconds, 30-60 seconds, 1-5 minutes, 5-10 minutes and more than 10 minutes.
- **Queue overview by proxy**: the same, per proxy. A single proxy with a long queue points at that proxy or its network, not at the server.
- **Queue details**: the individual late items with host, item name and how late they are. This is where you find the culprit.

A short queue that comes and goes is normal right after a restart or a configuration change. A queue that grows and stays is a capacity or reachability problem.

[↑ Back to TOC](#table-of-contents)

### Runtime control

The server accepts commands while it runs. In the lab the server runs in the container `zbx-server`, so you send them with `podman exec`:

```bash
podman exec zbx-server zabbix_server -R <command>
```

| Command | Use it to |
|---|---|
| `config_cache_reload` | Load configuration changes now instead of waiting for the next cache update (the lab sets 10 seconds). |
| `diaginfo` | Print diagnostic information about the history cache, value cache, preprocessing, LLD, alerting, connectors and locks. Add `=historycache`, `=valuecache`, `=preprocessing`, `=lld`, `=alerting`, `=connector` or `=locks` for one section. |
| `housekeeper_execute` | Start the housekeeper now. |
| `log_level_increase=<target>` / `log_level_decrease=<target>` | Raise or lower the log level of one process type (`poller`), one process (`poller,2`) or one process ID. |
| `ha_status` | Show the high availability cluster state. |
| `proxy_config_cache_reload[=<proxy>]` | Push configuration to all proxies, or to one. |
| `secrets_reload` | Reload secrets from a vault. |
| `snmp_cache_reload` | Drop the SNMP cache. |
| `prof_enable` / `prof_disable` | Turn profiling on or off for a process type. |

In 8.0, `supervisor` is a new target for the log level and profiling commands, and the old `discovery worker` and `preprocessing worker` targets were removed.

Most commands answer `Runtime control command was forwarded successfully` and write their result to the server log, which you read with `podman logs zbx-server`. `diaginfo` and `ha_status` print their result directly.

[↑ Back to TOC](#table-of-contents)

### Tuning the server with a Quadlet drop-in

The official server image turns environment variables into configuration lines: `ZBX_STARTPOLLERS` becomes `StartPollers`, `ZBX_CACHESIZE` becomes `CacheSize`, and so on. Common ones:

| Variable | Server parameter | Image default |
|---|---|---|
| `ZBX_STARTPOLLERS` | `StartPollers` | 5 |
| `ZBX_STARTAGENTPOLLERS` | `StartAgentPollers` (asynchronous agent checks) | 1 |
| `ZBX_STARTHTTPAGENTPOLLERS` | `StartHTTPAgentPollers` | 1 |
| `ZBX_STARTPOLLERSUNREACHABLE` | `StartPollersUnreachable` | 1 |
| `ZBX_STARTPREPROCESSORS` | `StartPreprocessors` | 16 |
| `ZBX_STARTDBSYNCERS` | `StartDBSyncers` | 4 |
| `ZBX_CACHESIZE` | `CacheSize` (configuration cache) | 32M |
| `ZBX_HISTORYCACHESIZE` | `HistoryCacheSize` | 16M |
| `ZBX_VALUECACHESIZE` | `ValueCacheSize` | 8M |
| `ZBX_TIMEOUT` | `Timeout` (default for checks) | 3 |
| `ZBX_HOUSEKEEPINGFREQUENCY` | `HousekeepingFrequency` (hours) | 1 |
| `ZBX_MAXHOUSEKEEPERDELETE` | `MaxHousekeeperDelete` | 5000 |

Don't edit `quadlet/zbx-server.container` in the repo for a local tuning experiment, and don't edit the installed copy either: `scripts/install.sh` overwrites it. A **drop-in** is a separate file that systemd and Quadlet merge into the unit. The installed units live in `~/.config/containers/systemd/course-zabbix/`, so the drop-in for `zbx-server.container` goes in the folder `zbx-server.container.d/` next to it:

```ini
# ~/.config/containers/systemd/course-zabbix/zbx-server.container.d/50-tuning.conf
[Container]
Environment=ZBX_STARTPOLLERS=8
```

Then reload and restart only the server:

```bash
systemctl --user daemon-reload
systemctl --user restart zbx-server.service
```

The drop-in survives `scripts/install.sh`. To undo it, delete the folder and do the same reload and restart. In production, a tuning change that you keep belongs in the repo's unit file, with a commit message that says why.

Tuning is the last step, not the first. More pollers don't help if each check waits on a host that never answers. Fix the cause first, then size for the real load.

[↑ Back to TOC](#table-of-contents)

### Housekeeping, history and trends

Every item stores two kinds of data:

- **History**: every collected value, kept for the item's *History* period (for example `7d`).
- **Trends**: one row per hour with the minimum, average and maximum, kept for the *Trends* period (for example `365d`). Only numeric items have trends. `0` means no trends.

History is what makes a database big. An item polled every 10 seconds writes 8640 rows a day. Polled every minute and kept 7 days, the same item needs 60 times fewer rows than at 10 seconds for 7 days, and its trends still cover a year at the cost of 24 rows a day. Store raw values only as long as someone actually looks at them.

The **housekeeper** is the server process that deletes old data. Its settings are in *Administration → Housekeeping*:

- Separate sections for events and alerts, services, user sessions, history and trends. Audit log housekeeping is configured separately, under *Administration → Audit log*.
- *Override item history period* and *Override item trend period*: one global retention for all items, ignoring the per-item settings. Useful when the database has to shrink now.
- The lab runs the defaults: trigger events and services kept 365 days, user sessions 31 days, and the per-item history and trend periods apply (the override boxes are off).

The housekeeper runs every `HousekeepingFrequency` hours and deletes at most `MaxHousekeeperDelete` rows per item in one run. Very large deletes can slow the database; on big installations, partitioning or TimescaleDB replaces row-by-row deletion.

[↑ Back to TOC](#table-of-contents)

### Preprocessing cost and throttling

Every value goes through preprocessing before it is stored: regular expressions, JSONPath, JavaScript, change per second and so on. Preprocessing workers do this work, and their busy percentage is on the health dashboard.

Two habits keep it cheap:

- **Collect once, split locally.** One master item that returns JSON, plus dependent items with JSONPath, is far cheaper than ten separate checks against the same endpoint.
- **Throttle unchanged values.** In the item's *Preprocessing* tab, add a last step:
  - *Discard unchanged*: stores a value only when it differs from the previous one.
  - *Discard unchanged with heartbeat* (parameter, for example `1h`): stores a value when it changes, and at least once per heartbeat period even if it doesn't.

  An item can have only one throttling step. Prefer the heartbeat version: with plain *Discard unchanged*, `nodata()` triggers fire on a value that simply never changes. Set the heartbeat shorter than the `nodata()` window of any trigger that uses the item.

Throttling saves history rows, value cache memory and trigger evaluations. It doesn't save the cost of collecting the value.

[↑ Back to TOC](#table-of-contents)

### Unsupported items

An item becomes **Not supported** when the server can't get or process a value: a wrong key, a missing permission, a preprocessing step that fails, or a process type with no processes started. The server keeps retrying it at its normal interval, which uses pollers and fills the log with the same error.

Find them in *Data collection → Hosts → Items* (or *Data collection → Templates → Items*): open the filter, set *State* to *Not supported* and *Apply*. The *Info* column shows a red icon; hover over it for the error text.

The lab already has some on the host `Zabbix server`: the health template has items for process types the lab doesn't run, such as `zabbix[process,ipmi poller,avg,busy]` with the error `No "ipmi poller" processes started.`. Those are expected. Disable them on the host if you want a clean count, or leave them and know why they are there.

[↑ Back to TOC](#table-of-contents)

### Where history can live in 8.0

By default history and trends are stored in the Zabbix database (MariaDB here). Zabbix 8.0 adds a general **history provider** setting (`HistoryProvider` in the server configuration, `$HISTORY_PROVIDERS` in the frontend). It replaces the older Elasticsearch-only settings and can point history at:

- the SQL database (the default),
- **Elasticsearch** (8.0.0 or newer; an older version stops the server from starting),
- **ClickHouse**, a column store built for large amounts of time series data, also used by 8.0 for APM telemetry.

Moving history out of the relational database helps when history tables dominate its size and write load. It also adds another system to run, back up and upgrade. This course keeps history in MariaDB; read the ClickHouse setup page in Further Reading before you plan a move.

[↑ Back to TOC](#table-of-contents)

## Lab

### Part 1: Baseline the server's health

1. Check layer 1 first, for the whole stack:

   ```bash
   scripts/status.sh
   podman ps --filter pod=zbx-core --format '{{.Names}} {{.Status}}'
   ```

   Every container should be `Up`, the ones with health checks `(healthy)`.
2. Open *Monitoring → Hosts*, find `Zabbix server`, click *Dashboards* and open *Zabbix server health*. Note these values in a text file; they are your baseline:
   - values per second (*Number of processed values per second*, key `zabbix[wcache,values]`),
   - queue (`zabbix[queue]`),
   - poller utilization (`zabbix[process,poller,avg,busy]`),
   - configuration cache usage (`zabbix[rcache,buffer,pused]`).
3. Read the same values through the API, so you can script the check later:

   ```bash
   scripts/toolbox.sh zapi item.get '{"output":["key_","lastvalue"],"filter":{"host":"Zabbix server","key_":["zabbix[process,poller,avg,busy]","zabbix[queue]","zabbix[queue,10m]","zabbix[rcache,buffer,pused]","zabbix[wcache,values]"]}}' \
     | jq -r '.result[] | "\(.key_)  \(.lastvalue)"'
   ```

   Expected on an idle lab: poller busy low, both queues `0`, configuration cache around 15%, a few values per second.
4. Open *Administration → Queue*. *Queue overview* should be all zeros.

[↑ Back to TOC](#table-of-contents)

### Part 2: The aggressive interval drill

You will create a template whose author thought "every second is better": 20 TCP checks at a 1 second interval against an address that never answers (`192.0.2.10` is a reserved documentation address). Each check waits for the timeout, so the pollers spend all their time waiting.

1. Create the template group, the host group, the template with a macro and 20 simple check items, and a host that uses it. Run this from the repo root:

   ```bash
   scripts/toolbox.sh bash -s <<'EOF'
   set -euo pipefail
   tgid=$(zapi templategroup.create '{"name":"Course/Drills"}' | jq -r '.result.groupids[0]')
   hgid=$(zapi hostgroup.create '{"name":"Course/Drill hosts"}' | jq -r '.result.groupids[0]')
   tid=$(zapi template.create "{\"host\":\"Course drill 1s polling\",\"groups\":[{\"groupid\":\"$tgid\"}],
     \"macros\":[{\"macro\":\"{\$DRILL.TARGET}\",\"value\":\"192.0.2.10\"}]}" | jq -r '.result.templateids[0]')
   for p in $(seq 8001 8020); do
     zapi item.create "{\"hostid\":\"$tid\",\"name\":\"Drill port $p\",
       \"key_\":\"net.tcp.service[tcp,{\$DRILL.TARGET},$p]\",\"type\":3,\"value_type\":3,
       \"delay\":\"1s\",\"history\":\"1d\",\"trends\":\"0\"}" >/dev/null
   done
   zapi host.create "{\"host\":\"drill-host\",\"groups\":[{\"groupid\":\"$hgid\"}],
     \"templates\":[{\"templateid\":\"$tid\"}]}" | jq -c .result
   echo "template $tid in group $tgid, host group $hgid"
   EOF
   ```

   Expected output (IDs differ):

   ```text
   {"hostids":["10828"]}
   template 10827 in group 26, host group 27
   ```

   Item type `3` is *Simple check*: the server's own pollers run it, no agent is involved.
2. Note the time (`date -u '+%Y-%m-%d %H:%M:%S'`) and wait 3 minutes. Then read the health values again (the `item.get` command from Part 1, step 3). Expected:

   ```text
   zabbix[process,poller,avg,busy]  100
   zabbix[queue]  7
   zabbix[queue,10m]  0
   ```

   The poller sits at 100% and the queue is no longer zero. The exact queue number moves around.
3. Open *Administration → Queue → Queue details*. The late items are the `Drill port …` items on `drill-host`. *Queue overview* shows them in the *Simple check* row.
4. Open *Monitoring → Latest data*, filter *Hosts* = `drill-host`. The items show `0` (port down), but the *Last check* times are several seconds apart, not one second: the pollers can't keep up with what was asked of them.
5. Wait for the health trigger. After the poller has averaged above 75% for 10 minutes, *Monitoring → Problems* shows **Zabbix server: Utilization of poller processes is high** (Average). Only if your queue grows past 100 items late by 10 minutes do you also see the Warning trigger about missing data.

[↑ Back to TOC](#table-of-contents)

### Part 3: Fix the cause, then look at capacity

1. The cause is the interval, and the fix belongs in the template, so every host that uses it is fixed at once. Set every item of the template to `1m`:

   ```bash
   scripts/toolbox.sh bash -s <<'EOF'
   set -euo pipefail
   tid=$(zapi template.get '{"output":["templateid"],"filter":{"host":"Course drill 1s polling"}}' | jq -r '.result[0].templateid')
   for id in $(zapi item.get "{\"templateids\":[\"$tid\"],\"output\":[\"itemid\"]}" | jq -r '.result[].itemid'); do
     zapi item.update "{\"itemid\":\"$id\",\"delay\":\"1m\"}" >/dev/null
   done
   echo "template $tid: $(zapi item.get "{\"templateids\":[\"$tid\"],\"output\":[\"delay\"]}" | jq -r '[.result[].delay]|unique|join(",")')"
   EOF
   ```

   Expected: `template 10827: 1m` (your ID).
2. Wait 3 minutes and read the health values again. Expected: poller busy drops to about `20` (20 checks a minute that each wait for the timeout still cost something) and `zabbix[queue]` is back to `0`. The poller problem resolves once the 10 minute average falls below 65%.
3. Now the capacity question: what if the load had been real? Add a drop-in that raises the number of pollers from 5 to 8:

   ```bash
   mkdir -p ~/.config/containers/systemd/course-zabbix/zbx-server.container.d
   printf '[Container]\nEnvironment=ZBX_STARTPOLLERS=8\n' \
     > ~/.config/containers/systemd/course-zabbix/zbx-server.container.d/50-tuning.conf
   systemctl --user daemon-reload
   systemctl --user restart zbx-server.service
   ```

4. Confirm the change reached the container and the server:

   ```bash
   podman exec zbx-server printenv ZBX_STARTPOLLERS
   podman logs zbx-server 2>&1 | grep -c 'started \[poller #'
   ```

   Expected: `8`, then `8`. Before the drop-in, the second command counts `5`. `systemctl --user status zbx-server.service` shows `Loaded: … zbx-server.container; generated`, and the drop-in is merged into that generated unit.
5. Do the arithmetic for the original drill: 20 checks per second that each wait up to 3 seconds (the default timeout) need about 60 busy pollers. Eight pollers would not have fixed it. Write this down for your note.
6. Remove the drop-in so the lab is back to its defaults:

   ```bash
   rm -rf ~/.config/containers/systemd/course-zabbix/zbx-server.container.d
   systemctl --user daemon-reload
   systemctl --user restart zbx-server.service
   ```

   `podman exec zbx-server printenv ZBX_STARTPOLLERS` now prints nothing and exits with code 1.

[↑ Back to TOC](#table-of-contents)

### Part 4: Runtime control

1. Print the diagnostic information for the history cache:

   ```bash
   podman exec zbx-server zabbix_server -R diaginfo=historycache
   ```

   The output lists the items with the most values waiting in the history cache and the cache memory in use. On a healthy lab the cache is nearly empty.
2. Reload the configuration cache and confirm in the log:

   ```bash
   podman exec zbx-server zabbix_server -R config_cache_reload
   podman logs --since 1m zbx-server 2>&1 | grep 'forced reloading'
   ```

   Expected: `Runtime control command was forwarded successfully`, then a line ending in `finished forced reloading of the configuration cache`.
3. Run the housekeeper now and read what it deleted:

   ```bash
   podman exec zbx-server zabbix_server -R housekeeper_execute
   podman logs --since 1m zbx-server 2>&1 | grep housekeeper
   ```

   Expected, among others: `forced execution of the housekeeper`, then a summary like `housekeeper [deleted 0 hist/trends, 0 events, 0 problems, 0 sessions, 0 alarms, 0 audit, … in 0.005614 sec, idle for 1 hour(s)]`. A young lab has little to delete.
4. Raise the log level of the pollers for a moment, then lower it again:

   ```bash
   podman exec zbx-server zabbix_server -R log_level_increase=poller
   sleep 20
   podman logs --since 30s zbx-server 2>&1 | tail -n 5
   podman exec zbx-server zabbix_server -R log_level_decrease=poller
   ```

   You see more detailed poller lines while the level is raised. The last command logs `log level has been decreased to 3 (warning)` for each poller. Always lower the level again: debug logging on a busy server fills the log fast.
5. Check the high availability state (the lab runs one standalone node):

   ```bash
   podman exec zbx-server zabbix_server -R ha_status
   ```

   Expected: `Failover delay: 60 seconds` and a table with one node.

[↑ Back to TOC](#table-of-contents)

### Part 5: The noisy neighbour

All containers share the host's kernel and CPUs. A target that burns CPU can make every check slower, including the server's own work.

1. Start a 5 minute CPU load inside `zbx-target-c` only:

   ```bash
   podman exec -d zbx-target-c stress-ng --cpu 2 --timeout 300s
   ```

2. Open *Monitoring → Latest data* and compare *CPU load (1 min)* on `zbx-target-a`, `zbx-target-b`, `zbx-target-c` and `Zabbix server`. They all rise together (module 04 explains why: the load average comes from the shared kernel).
3. Zabbix sees that the machine is busy but not who is causing it. Find the container with Podman:

   ```bash
   podman stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}}' | sort -k2 -rn | head -5
   ```

   Expected: `zbx-target-c` at the top, well ahead of `zbx-mariadb` and the rest.
4. Look at the health dashboard: on a host with several CPUs the server's busy percentages barely move. On a small host they would rise. Note in your troubleshooting note which of the two you saw and why.
5. Stop the load early if you don't want to wait:

   ```bash
   podman exec zbx-target-c pkill stress-ng
   ```

[↑ Back to TOC](#table-of-contents)

### Part 6: Unsupported items and throttling

1. Open *Data collection → Hosts*, click *Items* for `Zabbix server`, open the filter, set *State* to *Not supported* and *Apply*. Hover over the red *Info* icons. Expected errors such as `No "ipmi poller" processes started.` and `No "vmware collector" processes started.`.
2. List the same through the API, with the error text:

   ```bash
   scripts/toolbox.sh zapi item.get '{"output":["key_","error"],"filter":{"state":"1"},"selectHosts":["host"]}' \
     | jq -r '.result[] | "\(.hosts[0].host)  \(.key_)  \(.error)"'
   ```

3. Decide for each: fix (wrong key, missing permission) or disable (the feature isn't used here). Disable the IPMI and VMware items on the host `Zabbix server` only: select them in the item list and click *Disable*. The template stays unchanged.
4. Add throttling to an item that rarely changes. On a template of your own (for example *Course Linux baseline* from module 05) open a text item such as the agent version, tab *Preprocessing*, *Add* → *Discard unchanged with heartbeat*, parameter `1d`. Click *Update*.
5. In *Monitoring → Latest data* the item still shows its value, but *History* gains a row only once a day or when the value changes.

[↑ Back to TOC](#table-of-contents)

### Part 7: Write the troubleshooting note

Write a note for the drill in Part 2, as if for a colleague who wasn't there. Use this template:

```text
Title:        Poller saturation on zbx-core
Detected:     yyyy-MM-dd HH:mm:ss UTC   (what alerted, or who noticed)
Resolved:     yyyy-MM-dd HH:mm:ss UTC
Impact:       which hosts or items had late or missing data, for how long

Layer checks:
  1. Containers/services:  <result>
  2. Network:              <result>
  3. Server processes:     <busy %, queue, caches: before and after>
  4. Item state:           <late or unsupported items found>
  5. Trigger logic:        <did the right triggers fire?>

Cause:        one sentence
Fix:          what was changed, where (template, drop-in, unit), by whom
Verification: which values showed it worked, and when
Prevention:   what stops it from happening again (review rule, interval limit, alert)
```

All times in UTC, in the format `yyyy-MM-dd HH:mm:ss`. Keep the note in your own notes; it is part of the capstone evidence in module 12.

[↑ Back to TOC](#table-of-contents)

### Part 8: Clean up

Delete the drill host, template and groups (hosts first, then the template, then the groups):

```bash
scripts/toolbox.sh bash -s <<'EOF'
set -euo pipefail
hid=$(zapi host.get '{"output":["hostid"],"filter":{"host":"drill-host"}}' | jq -r '.result[0].hostid')
tid=$(zapi template.get '{"output":["templateid"],"filter":{"host":"Course drill 1s polling"}}' | jq -r '.result[0].templateid')
zapi host.delete "[\"$hid\"]" | jq -c .result
zapi template.delete "[\"$tid\"]" | jq -c .result
zapi hostgroup.delete "[$(zapi hostgroup.get '{"output":["groupid"],"filter":{"name":"Course/Drill hosts"}}' | jq '.result[0].groupid')]" | jq -c .result
zapi templategroup.delete "[$(zapi templategroup.get '{"output":["groupid"],"filter":{"name":"Course/Drills"}}' | jq '.result[0].groupid')]" | jq -c .result
EOF
```

Expected: four lines with the deleted IDs, for example `{"hostids":["10828"]}`. Confirm that the drop-in folder from Part 3 is gone:

```bash
ls -d ~/.config/containers/systemd/course-zabbix/zbx-server.container.d 2>/dev/null || echo "no server drop-in"
```

Expected: `no server drop-in`. Other drop-in folders you may see there belong to other modules (for example a PSK drop-in for `zbx-target-c` from module 07, or the upgrade rehearsal's `zbx-upg-*.container.d` from module 11); leave those alone.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- You recorded a baseline of the server's health and can find it again on the *Zabbix server health* dashboard.
- The drill drove poller utilization to 100% and filled the queue; *Queue details* named `drill-host`.
- Changing the template interval to `1m` brought the queue back to `0` and poller utilization down, and you can explain why more pollers alone would not have been enough.
- A Quadlet drop-in changed `StartPollers` to 8 without touching the repo, and removing it restored the default of 5.
- You ran `diaginfo`, `config_cache_reload`, `housekeeper_execute` and a temporary log level change, and found each result.
- `podman stats` identified `zbx-target-c` as the noisy neighbour.
- You listed the unsupported items with their reasons and added a throttling step to one item.
- Your troubleshooting note follows the template, with UTC times.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Health dashboard missing | *Data collection → Hosts → Zabbix server*: is *Zabbix server health* linked? | Link the template to the host `Zabbix server` |
| Busy % or queue unchanged right after a change | The values are one-minute averages, collected every minute | Wait 2 to 3 minutes before judging; triggers use 10 minute windows |
| Drill doesn't load the pollers | `Latest data` for `drill-host`: are the items enabled, interval `1s`? | Check `{$DRILL.TARGET}` on the template; a reachable address answers too fast to load anything |
| `zabbix_server: command not found` | Did you run it inside the container? | Use `podman exec zbx-server zabbix_server -R …` |
| `Runtime control … cannot connect` or no effect | `podman logs --tail 20 zbx-server`: is the server running and not still starting? | Wait for `server #0 started`, then retry |
| Drop-in has no effect | `/usr/lib/systemd/system-generators/podman-system-generator --user --dryrun 2>/dev/null \| grep STARTPOLLERS` | Folder name must be `zbx-server.container.d`, section `[Container]`; run `systemctl --user daemon-reload` before the restart |
| Server won't start after a tuning change | `podman logs zbx-server` shows a configuration error | Fix or delete the drop-in, `daemon-reload`, restart |
| `podman stats` shows no CPU values | First sample after start can be empty | Run it again, or run `podman stats` without `--no-stream` for a few seconds |
| `stress-ng` still running after Part 5 | `podman exec zbx-target-c ps` | `systemctl --user restart zbx-target-c.service` returns the container to a clean state |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can name the five troubleshooting layers in order and the main tool for each.
- You can find the busy percentage of any process type and the queue length, in the frontend and through the API.
- You can explain why lowering an interval can hurt more than it helps.
- You can tune a server parameter with a drop-in and prove it took effect.
- You know the difference between history and trends and where retention is set.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why check the container and the network before you look at a trigger expression?
2. What does `zabbix[process,poller,avg,busy]` at 100% tell you, and what doesn't it tell you?
3. What is the difference between `zabbix[queue]` and `zabbix[queue,10m]`, and which one deserves an alert?
4. Why is a Quadlet drop-in better than editing the installed unit file for a tuning experiment?
5. An item is polled every 10 seconds and kept for 90 days. What would you change, and how does that affect trends?
6. Why is *Discard unchanged with heartbeat* safer than *Discard unchanged* for an item used by a `nodata()` trigger?
7. When would moving history to ClickHouse be worth the extra system to operate?
8. A single proxy shows a long queue in *Queue overview by proxy* while the server's own queue is empty. Where do you look next?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Server](https://www.zabbix.com/documentation/8.0/en/manual/concepts/server) (runtime control)
- [Zabbix 8.0: Configuration parameters of the server](https://www.zabbix.com/documentation/8.0/en/manual/appendix/config/zabbix_server)
- [Zabbix 8.0: Internal items](https://www.zabbix.com/documentation/8.0/en/manual/config/items/itemtypes/internal)
- [Zabbix 8.0: Zabbix server and proxy health templates](https://www.zabbix.com/documentation/8.0/en/manual/config/templates_out_of_the_box/zabbix_server_proxy_health)
- [Zabbix 8.0: Administration → Queue](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/administration/queue)
- [Zabbix 8.0: Administration → Housekeeping](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/administration/housekeeping)
- [Zabbix 8.0: History and trends](https://www.zabbix.com/documentation/8.0/en/manual/config/items/history_and_trends)
- [Zabbix 8.0: Item value preprocessing](https://www.zabbix.com/documentation/8.0/en/manual/config/items/preprocessing)
- [Zabbix 8.0: Simple checks](https://www.zabbix.com/documentation/8.0/en/manual/config/items/itemtypes/simple_checks)
- [Zabbix 8.0: ClickHouse setup](https://www.zabbix.com/documentation/8.0/en/manual/appendix/install/clickhouse_setup)
- [Zabbix 8.0: Installation from containers](https://www.zabbix.com/documentation/8.0/en/manual/installation/install/containers) (environment variables of the images)
- [Podman: Quadlet unit files and drop-ins](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
