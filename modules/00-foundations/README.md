# Module 00: Foundations

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [How the course works](#how-the-course-works)
  - [The lab in one picture](#the-lab-in-one-picture)
  - [Ports overview](#ports-overview)
  - [The runbook habit](#the-runbook-habit)
- [Lab](#lab)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Understand how the course is structured and what "done" means for each module.
- Prepare a Linux workstation for rootless Podman and systemd user services.
- Know the lab's fixed names and ports so you never have to guess.
- Start a notes/runbook habit that you will keep for all 13 modules.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- Basic Linux shell navigation (files, processes, `less`, `grep`).
- A Linux workstation with a systemd user session (Fedora, RHEL/Alma/Rocky, Debian, Ubuntu and similar).
- Rootless `podman` installed. You do **not** need root, `sudo` or Docker.
- About 4 GB of free RAM and 10 GB of free disk for the core lab. Later labs (proxies, upgrade rehearsal) add a little more.
- A web browser for the Zabbix frontend.

[↑ Back to TOC](#table-of-contents)

## Lesson

### How the course works

The course targets **Zabbix 8.0 LTS** and is built around one repeatable lab. Every module follows the same shape:

| Section | What it gives you |
|---|---|
| Objectives / Prerequisites | What you will be able to do, and what must already work |
| Lesson | The concepts, with the operational reason behind each |
| Lab | Numbered steps with exact UI paths, commands, keys and expressions |
| Expected Result | What you should see if the lab worked |
| Troubleshooting | Symptom → check → fix, in the order you should investigate |
| Checkpoint | A pass/fail list; do not continue until every line is true |
| Review Questions | Short questions to answer in your own notes |

Treat the course as an operations environment, not a quiz bank. When something fails, inspect the stack in order: **container health → network reachability → server processing → item state → trigger logic**. Module 03 turns that order into a habit.

Everything is done with three kinds of command only: `podman`, `systemctl --user`, and the scripts in `scripts/`. Nothing is installed on the host and nothing needs `sudo`.

```mermaid
flowchart LR
    M0[00-03 Foundations<br/>and lab] --> M1[04-06 Core usage<br/>hosts, templates, alerts]
    M1 --> M2[07-09 Scaling<br/>agents, discovery, proxies]
    M2 --> M3[10-12 Operations<br/>performance, upgrade, capstone]
```

[↑ Back to TOC](#table-of-contents)

### The lab in one picture

The core lab is one Podman **pod** (`zbx-core`) holding the database, the Zabbix server, the web frontend, a local agent and a webhook sink. Three small **target** containers (agent 2) live next to it on a private network and play the role of monitored servers.

```mermaid
flowchart TB
    subgraph pod[Pod zbx-core]
        DB[(zbx-mariadb)]
        SRV[zbx-server]
        WEB[zbx-web]
        AG[zbx-agent]
        SINK[zbx-webhook-sink]
        SRV --- DB
        WEB --- DB
        SRV --- AG
        SRV --> SINK
    end
    subgraph net[Network zbx-net 10.89.120.0/24]
        A[zbx-target-a]
        B[zbx-target-b]
        C[zbx-target-c]
    end
    SRV -- 10050 --> A
    SRV -- 10050 --> B
    SRV -- 10050 --> C
    You[Browser] -- 12200 --> WEB
```

Containers in one pod share a network namespace, so inside the pod everything reaches everything on `127.0.0.1`. The database port is never published to your host.

[↑ Back to TOC](#table-of-contents)

### Ports overview

All host ports sit in the reserved range **12200–12220**. The ones you will use in modules 00–06:

| Host port | Goes to | Used for |
|---|---|---|
| 12200 | `zbx-web` 8080 | Frontend: http://127.0.0.1:12200 |
| 12202 | `zbx-server` 10051 | `zabbix_sender` and external active agents |
| 12209 | `zbx-webhook-sink` 8090 | View webhook payloads: http://127.0.0.1:12209/ |

Port **12203** (the old MySQL port) is retired: the database is never published. If you need to look inside it, use `scripts/toolbox.sh`, which runs a client container inside the pod. Targets have no host ports at all; the server reaches them by DNS name on port 10050.

Changing ports ad hoc during a lab breaks later modules, which assume this map. If you must change one, change it in `scripts/common.sh` and the Quadlet units together, and write it in your runbook.

[↑ Back to TOC](#table-of-contents)

### The runbook habit

Keep a plain-text or Markdown file called `runbook.md` **outside** the repo checkout (or in a private branch of your own). For each module note:

- what you changed (host names, item keys, trigger expressions, macro values),
- the commands you ran and what they printed,
- anything that surprised you, and how you found the cause.

Write timestamps as `yyyy-MM-dd HH:mm:ss` in UTC (the frontend in this lab is set to UTC, so what you see matches your notes). A good entry lets you rebuild the lab state from nothing, which is exactly what you will do during the upgrade module.

[↑ Back to TOC](#table-of-contents)

## Lab

1. Check the Podman version and that it runs rootless:

   ```bash
   podman --version
   podman info --format '{{.Host.Security.Rootless}}'
   ```

   The second command must print `true`.

2. Check the storage locations are under your home directory:

   ```bash
   podman info --format '{{.Store.GraphRoot}}'
   podman info --format '{{.Store.RunRoot}}'
   ```

   `GraphRoot` should be like `/home/<you>/.local/share/containers/storage`.

3. Check the systemd **user** session works:

   ```bash
   systemctl --user status
   ```

   You should see `State: running` (or `degraded`, which is fine as long as it is not `offline`). If the command reports it cannot connect to the bus, log in again through a normal login session (not `su`).

4. Let your user services start at boot and keep running after you log out:

   ```bash
   loginctl enable-linger "$USER"
   loginctl show-user "$USER" --property=Linger
   ```

   Expect `Linger=yes`.

5. Confirm rootless networking prerequisites are present by running a throw-away container (this pulls a tiny image into your user storage):

   ```bash
   podman run --rm docker.io/library/alpine:3 echo "podman works"
   ```

6. Read the port plan in [docs/PORT_MAP.md](../../docs/PORT_MAP.md) and the topology in [docs/LAB_ARCHITECTURE.md](../../docs/LAB_ARCHITECTURE.md).
7. Create your `runbook.md` and add the first entry: the date (`yyyy-MM-dd HH:mm:ss`), your Podman version, and the output of step 2.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- `podman info` reports rootless mode and user-level storage.
- `systemctl --user status` shows a running user manager and `Linger=yes` is set.
- The alpine test container prints `podman works` and is gone afterwards (`podman ps -a` shows nothing left).
- You have a runbook file with one entry.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| `Rootless` prints `false` | Did you run as root or with `sudo`? | Run as your normal user; never use `sudo podman` |
| `Failed to connect to bus` for `systemctl --user` | `echo $XDG_RUNTIME_DIR` is empty? | Log in via a normal session (console or SSH), not `su` or `sudo -u` |
| `Linger=no` after the command | `loginctl enable-linger` error text | Run it as your own user; some hardened hosts need an administrator to allow it |
| `cannot find UID/GID mappings` | `grep "$USER" /etc/subuid /etc/subgid` | Ask your administrator to add subordinate ID ranges; this is one of the few host changes the course needs |
| Image pull fails | DNS/proxy/registry reachability | Fix network access; the lab pulls from `docker.io` |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can explain the difference between course content, lab assets and instructor material.
- You can say what host ports 12200, 12202 and 12209 are for, and why 12203 is gone.
- Rootless Podman, a working systemd user session and linger are confirmed.
- You are ready to create the lab without changing its design.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why does this course keep the early topology simple?
2. What is the operational risk of changing ports ad hoc during a lab?
3. Why is repeatability more valuable than novelty in a training environment?
4. Why is the database port not published, and how do you inspect the database anyway?
5. What does `loginctl enable-linger` change for a user service?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0 manual](https://www.zabbix.com/documentation/8.0/en/manual)
- [What's new in Zabbix 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)
- [Podman rootless tutorial](https://github.com/containers/podman/blob/main/docs/tutorials/rootless_tutorial.md)
- [Podman Quadlet reference](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
