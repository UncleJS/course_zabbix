# Module 03: Lab Environment

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Quadlet and systemd user services](#quadlet-and-systemd-user-services)
  - [The debugging order](#the-debugging-order)
- [Lab](#lab)
  - [Part 1: Install and start](#part-1-install-and-start)
  - [Part 2: Verify the stack](#part-2-verify-the-stack)
  - [Part 3: First login](#part-3-first-login)
  - [Part 4: Stop, start, restart and uninstall](#part-4-stop-start-restart-and-uninstall)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Install and start the core lab with the repository scripts.
- Verify every layer: systemd units, pod, containers, logs and health checks.
- Log in to the Zabbix 8.0 frontend, change the default password and confirm the server monitors itself.
- Know the stop/start/restart/uninstall options and which of them keep your data.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 00](../00-foundations/README.md) checks passed: rootless Podman, systemd user session, linger.
- You are in a clone of this repository. All scripts work from any directory, but examples use paths relative to the repo root.
- Host ports 12200, 12202 and 12209 are free.

[↑ Back to TOC](#table-of-contents)

## Lesson

### Quadlet and systemd user services

The lab is defined by **Quadlet** unit files in `quadlet/` (`.pod`, `.container`, `.network`, `.volume`). `scripts/install.sh` copies them to `~/.config/containers/systemd/` and runs `systemctl --user daemon-reload`, and systemd's Quadlet generator turns them into ordinary services:

| Unit you wrote | Service you control |
|---|---|
| `zbx-core.pod` | `zbx-core-pod.service` |
| `zbx-mariadb.container` | `zbx-mariadb.service` |
| `zbx-server.container` | `zbx-server.service` |
| `zbx-web.container` | `zbx-web.service` |
| `zbx-agent.container` | `zbx-agent.service` |
| `zbx-webhook-sink.container` | `zbx-webhook-sink.service` |
| `zbx-target-a/b/c.container` | `zbx-target-a.service` and so on |

Data lives in **named volumes** (`zbx-mariadb-data`, `zbx-backup`), never in bind mounts. Database passwords are Podman **secrets** created by the installer; they are not in the repo or in the unit files. The database port is not published; you reach the database only from inside the pod, through `scripts/toolbox.sh`.

[↑ Back to TOC](#table-of-contents)

### The debugging order

Use the same sequence every time something looks wrong:

```mermaid
flowchart LR
    A[systemd unit<br/>active?] --> B[Container<br/>running and healthy?]
    B --> C[Logs<br/>errors?]
    C --> D[Network<br/>reachable?]
    D --> E[Zabbix item state<br/>and trigger logic]
```

[↑ Back to TOC](#table-of-contents)

## Lab

### Part 1: Install and start

1. Read the scripts' help before running them:

   ```bash
   scripts/install.sh --help
   ```

2. Install. This builds the local images, pulls the pinned upstream images, creates secrets and volumes, copies the Quadlet units and reloads systemd. The first run downloads several hundred MB:

   ```bash
   scripts/install.sh
   ```

3. Start the core pod and the targets:

   ```bash
   scripts/start.sh
   ```

   The script prints the frontend URL when the services are up. The very first start takes a minute or two because the server creates the database schema.

4. Show a summary:

   ```bash
   scripts/status.sh
   ```

[↑ Back to TOC](#table-of-contents)

### Part 2: Verify the stack

1. Check the pod service and then the per-container services:

   ```bash
   systemctl --user status zbx-core-pod.service
   systemctl --user status zbx-mariadb.service zbx-server.service zbx-web.service zbx-agent.service zbx-webhook-sink.service
   systemctl --user status zbx-target-a.service zbx-target-b.service zbx-target-c.service
   ```

   Each should be `active (running)`.

2. List pods and containers:

   ```bash
   podman pod ps
   podman ps --pod --format 'table {{.Names}}\t{{.PodName}}\t{{.Status}}\t{{.Ports}}'
   ```

   Five containers belong to pod `zbx-core`; the three targets show no pod. Only ports 12200, 12202 and 12209 appear, and nothing for 3306.

3. Read the server log. A healthy first start shows the database being prepared, the schema created, then the server's processes starting:

   ```bash
   podman logs zbx-server
   ```

   Look for lines like these (exact wording and numbers vary):

   ```text
   ** Preparing database
   ** Creating 'zabbix' schema in MySQL
   ** Database schema successfully created!
   ...
   zabbix_server [1]: Starting Zabbix Server. Zabbix 8.0.0
   ...
   [1] server #0 started [main process]
   [8] server #1 started [service manager #1]
   [9] server #2 started [configuration syncer #1]
   ```

   On later starts the schema creation lines are absent, because the schema already exists in the `zbx-mariadb-data` volume.

4. Check the database came up cleanly, then the frontend:

   ```bash
   podman logs --tail 20 zbx-mariadb
   podman logs --tail 20 zbx-web
   ```

   MariaDB should end with "ready for connections". The web log shows nginx and php-fpm starting.

5. Run the container health checks (these exit 0 when healthy):

   ```bash
   podman healthcheck run zbx-mariadb && echo mariadb healthy
   podman healthcheck run zbx-server && echo server healthy
   podman healthcheck run zbx-web && echo web healthy
   ```

   If a container has no health check defined, Podman says so; rely on the logs and `podman ps` status instead.

6. Check what the database looks like, from inside the pod only:

   ```bash
   scripts/toolbox.sh
   ```

   In the toolbox shell the database is on `127.0.0.1:3306`; exit with `exit`. Do not look for it on the host.

[↑ Back to TOC](#table-of-contents)

### Part 3: First login

1. Open http://127.0.0.1:12200 in your browser.
2. Log in as **Admin** with password **zabbix**.
3. Change the password straight away. In Zabbix 8.0 click the user icon near the bottom of the left menu, choose *User settings → Profile*, click *Change password*, enter the old password and the new password twice, then click *Update*. Zabbix logs you out of all sessions after a password change, so log in again with the new password. Store the new password in a password manager, not in your runbook.
4. Open *Reports → System information*. Confirm:
   - *Zabbix server is running* = Yes, at `127.0.0.1:10051` (the frontend reaches the server inside the pod),
   - *Zabbix server version* is 8.0.x,
   - *Number of hosts* shows at least one enabled host,
   - there are no database-version warnings (MariaDB 11.8 is inside the supported 10.11–13.0 range).
5. Open *Data collection → Hosts*. The default host **Zabbix server** should show the **ZBX** availability icon in green. It is monitored through `zbx-agent`, whose configured host name is `Zabbix server`, so the default host works unchanged.
6. Open *Monitoring → Latest data*, filter on host *Zabbix server*, and confirm items have recent values.

   If ZBX is grey or red, wait one or two minutes first: the server needs to refresh its configuration cache and make the first poll.

[↑ Back to TOC](#table-of-contents)

### Part 4: Stop, start, restart and uninstall

1. Stop everything without removing anything:

   ```bash
   scripts/stop.sh
   podman ps -a
   ```

2. Start again and confirm your data survived (the Admin password you changed still works):

   ```bash
   scripts/start.sh
   ```

3. Restart (stop then start):

   ```bash
   scripts/restart.sh
   ```

4. Restart one service only, for example the frontend, and watch it return:

   ```bash
   systemctl --user restart zbx-web.service
   systemctl --user status zbx-web.service
   ```

5. Know the uninstall options. **Do not run the destructive ones now**:

   | Command | Effect |
   |---|---|
   | `scripts/uninstall.sh` | Removes containers, pod, built images, images the lab pulled itself, and the network. **Keeps volumes, the database secrets that belong to them, and Quadlet units.** |
   | `scripts/uninstall.sh --purge` | Also deletes the volumes and the database secrets, so the database and all your configuration are gone |
   | `scripts/uninstall.sh --remove-quadlets` | Also removes the unit files from `~/.config/containers/systemd/` |
   | `scripts/uninstall.sh --purge --remove-quadlets` | Leaves the host as if the lab never existed; ends by listing leftovers |

   Run `scripts/uninstall.sh --help` to read the exact text.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- `zbx-core-pod.service`, all component services and the three target services are `active (running)`.
- `podman logs zbx-server` shows the schema creation (first start only) and `server #0 started`.
- The frontend loads at http://127.0.0.1:12200 and your new Admin password works.
- *Reports → System information* says the server is running, version 8.0.x.
- Host *Zabbix server* has a green **ZBX** icon and fresh Latest data.
- Stop/start keeps your changed password, because data is in the named volume.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| `scripts/install.sh` complains about prerequisites | Its message; re-run module 00 checks | Fix rootless Podman or the systemd user session |
| Unit `not found` | `ls ~/.config/containers/systemd/` | Re-run `scripts/install.sh`; it copies units and runs `daemon-reload` |
| Port already in use | `podman ps -a`; `ss -ltn` for 12200/12202/12209 | Stop the other program or fix the leftover container; do not change the port ad hoc |
| `zbx-server` keeps restarting | `podman logs zbx-server` | Usually the DB is not ready yet; wait for `zbx-mariadb` to be healthy, or read the database error |
| Server log: "cannot connect to database" / access denied | Secrets exist? `podman secret ls` | Re-run `scripts/install.sh`; if the volume predates the secrets, use `scripts/uninstall.sh --purge` and reinstall |
| Frontend shows "Zabbix server is not running" | `systemctl --user status zbx-server.service`; `podman logs zbx-server` | Start the server; confirm the frontend and server share the pod |
| Frontend page blank or 502 | `podman logs zbx-web` | Wait for the first-start DB init, then restart `zbx-web.service` |
| ZBX icon stays grey | Wait 2 minutes; `podman logs zbx-agent` | Confirm the host's agent interface and that `zbx-agent` runs |
| Time looks wrong in the UI | *User settings → Profile*, *Time zone* | Frontend uses UTC; set your own zone in your profile if you prefer local time |
| Cannot reach the database from the host | Expected | The DB is never published; use `scripts/toolbox.sh` |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- The whole stack is running and verified at the unit, container, log and frontend levels.
- You changed the Admin password and logged in with the new one.
- The *Zabbix server* host is green, and you know the difference between `scripts/stop.sh` (keeps everything) and `uninstall.sh --purge` (deletes data).
- You can say why the database is not reachable from your host.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. What is the first thing to check when a container will not start?
2. Why does the lab use named volumes instead of bind mounts?
3. What is the difference between `systemctl --user stop zbx-server.service` and `scripts/uninstall.sh`?
4. Why does `podman logs zbx-server` show schema creation only on the first start?
5. Where do the database passwords come from, and why are they not in the repo?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Container images](https://www.zabbix.com/documentation/8.0/en/manual/installation/containers)
- [Zabbix 8.0: Requirements](https://www.zabbix.com/documentation/8.0/en/manual/installation/requirements)
- [Zabbix 8.0: Login and configuring user](https://www.zabbix.com/documentation/8.0/en/manual/installation/guides/basic_config/login)
- [Zabbix 8.0: System information](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/reports/status_of_zabbix)
- [Podman: podman-systemd.unit (Quadlet)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
