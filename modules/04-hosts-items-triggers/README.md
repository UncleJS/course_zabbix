# Module 04: Hosts, Items, and Triggers

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [Hosts, interfaces and groups](#hosts-interfaces-and-groups)
  - [Items and keys](#items-and-keys)
  - [Triggers: from value to problem](#triggers-from-value-to-problem)
  - [Hysteresis and dependencies](#hysteresis-and-dependencies)
- [Lab](#lab)
  - [Part 1: Host group and hosts](#part-1-host-group-and-hosts)
  - [Part 2: Items](#part-2-items)
  - [Part 3: Triggers](#part-3-triggers)
  - [Part 4: Simulate failures](#part-4-simulate-failures)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Add monitored hosts cleanly, with the right interface, group and naming.
- Create items with purpose: passive and active, with sensible intervals and retention.
- Write trigger expressions in the current syntax and give them readable names, severities and dependencies.
- Use recovery expressions to avoid flapping.
- Simulate failures and follow problem, event and recovery in the frontend.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 03](../03-lab-environment/README.md) completed; the lab is running and you can log in.
- Containers `zbx-target-a`, `zbx-target-b` and `zbx-target-c` are running (`podman ps`).

[↑ Back to TOC](#table-of-contents)

## Lesson

### Hosts, interfaces and groups

A **host** binds together interfaces, templates, macros, inventory, tags and the data collected for one monitored thing. An **interface** says how the server reaches it (agent, SNMP, IPMI, JMX). Every host belongs to at least one **host group**; groups drive permissions, action conditions and dashboard filters, so design them before you have fifty hosts.

Prefer a **DNS name** over an IP for the agent interface when addresses can change. In this lab containers get addresses from a fixed subnet but the names `zbx-target-a/b/c` are the stable identifiers.

Two names matter and are often confused:

| Field | Meaning |
|---|---|
| *Host name* | The technical, unique identifier. Active agents must send exactly this. Used in trigger expressions. |
| *Visible name* | Optional friendly name shown in the UI |

[↑ Back to TOC](#table-of-contents)

### Items and keys

An item defines **what** to collect: a key, a type, an interval and what to keep. Decide the failure you care about first, then choose the least data that detects it. The keys used here:

| Key | Returns | Type |
|---|---|---|
| `agent.ping` | `1` if the agent answers, otherwise no data | Zabbix agent |
| `system.cpu.load[all,avg1]` | 1-minute load average (`all` is the raw value; `percpu` would divide by CPU count). In this lab it is the **host's** load, see below | Zabbix agent |
| `vm.memory.size[pavailable]` | Available memory in percent | Zabbix agent |
| `vfs.fs.size[/,pused]` | Used space of `/` in percent | Zabbix agent |
| `proc.num[]` | Number of processes the agent can see. In a container that is only the container's own processes | Zabbix agent |
| `agent.version` | Agent version string, used for the active example | Zabbix agent (active) |

**A lab quirk worth learning from.** The three targets are containers on one machine. Each has its own PID namespace, so `proc.num[]` counts only that container's processes and is a true per-target signal. Load average is different: `/proc/loadavg` is not namespaced, so `system.cpu.load` returns the **same host-wide value** on all three targets. Busy work in one container raises the "load" of all of them. `vm.memory.size` behaves the same way, because `/proc/meminfo` also shows the host's memory. The same happens on real hosts that share a kernel (containers, some VPS types). This module therefore collects load as a shared-host metric for graphs, and uses the process count for the per-target failure lab.

Passive items are polled by the server on the interval. **Active** items are fetched by the agent after it asks the server for its checks; the agent finds its checks by sending its **configured host name**, which must equal the *Host name* in the frontend. If they differ, the host has no active checks and shows no data.

Retention: *History storage period* keeps raw values; *Trend storage period* keeps hourly min/avg/max. For numeric data, short history (for example 7 to 30 days) plus long trends is usually enough.

[↑ Back to TOC](#table-of-contents)

### Triggers: from value to problem

A trigger is a boolean expression over item data. Zabbix 8.0 uses the syntax `function(/host/key,parameter)`:

| Expression | Meaning |
|---|---|
| `nodata(/zbx-target-a/agent.ping,3m)=1` | No value received for 3 minutes |
| `last(/zbx-target-a/agent.ping)=0` | Last value was 0 (not useful for `agent.ping`, which never returns 0 when the agent is gone) |
| `min(/zbx-target-a/proc.num[],3m)>{$PROC.NUM.MAX}` | Process count stayed above the limit for the whole 3 minutes |
| `avg(/zbx-target-a/system.cpu.load[all,avg1],15m)>2*avg(/zbx-target-a/system.cpu.load[all,avg1],15m:now-1d)` | Load in the last 15 minutes is more than twice the same window yesterday (time shift) |
| `max(/zbx-target-a/vfs.fs.size[/,pused],10m)>90` | Disk above 90% at any point in 10 minutes |

Use `nodata()` for "agent unreachable": `agent.ping` does not return `0` when the agent is down, it simply stops producing values. `min()` over a window means *every* sample exceeded the limit, which ignores spikes. Use `max()` for "ever above" and `avg()` for smoothing. A second parameter of the form `15m:now-1d` shifts the window back in time, which lets a trigger compare "now" with "the same time yesterday".

Name triggers for the human under pressure: *"Agent on {HOST.NAME} is unreachable"*, not `nodata(...)`. Choose severity by impact: Information, Warning, Average, High, Disaster. Put the first diagnostic step in the **Description**; use `{TRIGGER.DESCRIPTION}` in messages (module 06).

[↑ Back to TOC](#table-of-contents)

### Hysteresis and dependencies

If a value hovers around a limit, a plain trigger flaps between problem and recovery. Set *OK event generation* to **Recovery expression** and use a stricter condition to recover:

```text
Problem:   min(/zbx-target-c/proc.num[],2m)>{$PROC.NUM.MAX}
Recovery:  max(/zbx-target-c/proc.num[],2m)<={$PROC.NUM.MAX}-10
```

It becomes a problem when the process count stays above the limit for 2 minutes, and recovers only when it has stayed at least 10 below the limit for 2 minutes. While the value sits between the two lines, the problem simply stays open. The recovery expression is only checked while the problem is open; it never creates a problem by itself.

**Dependencies** say "do not raise this problem while that one is active". If an agent is unreachable, every other trigger on it is meaningless; make them depend on the unreachable trigger so operators see one problem, not ten.

```mermaid
flowchart TD
    U[Agent unreachable<br/>High] --> C[Too many processes<br/>Warning]
    U --> D[Disk almost full<br/>Warning]
    U --> M[Low memory<br/>Warning]
```

Arrows read "suppresses": the children depend on the parent.

[↑ Back to TOC](#table-of-contents)

## Lab

### Part 1: Host group and hosts

1. Open *Data collection → Host groups* and click *Create host group*. Name it `Course/Linux targets`. Click *Add*.
2. Open *Data collection → Hosts → Create host* and fill in:
   - *Host name*: `zbx-target-a`
   - *Templates*: leave empty (we build our own in module 05)
   - *Host groups*: `Course/Linux targets`
   - *Interfaces → Add → Agent*: *Connect to* = **DNS**, *DNS name* = `zbx-target-a`, *Port* = `10050` (clear the IP field or leave `127.0.0.1`; it is ignored when DNS is selected).
3. Click *Add*. Repeat for `zbx-target-b` and `zbx-target-c`.
4. In *Data collection → Hosts*, after a minute the **ZBX** icons should turn green. Grey means not checked yet; red means unreachable (see Troubleshooting).
5. Add a host macro to each target now (module 05 moves it into a template). Open each host, tab *Macros*, add `{$PROC.NUM.MAX}` = `20`.

[↑ Back to TOC](#table-of-contents)

### Part 2: Items

Create the following on **zbx-target-a** first (*Data collection → Hosts → zbx-target-a → Items → Create item*).

1. `Agent ping`: type *Zabbix agent*, key `agent.ping`, *Update interval* `30s`, *History* `7d`. Add.
2. `CPU load (1 min)`: key `system.cpu.load[all,avg1]`, type *Numeric (float)*, interval `1m`, history `7d`, trends `365d`.
3. `Memory available %`: key `vm.memory.size[pavailable]`, *Numeric (float)*, units `%`, interval `1m`.
4. `Disk / used %`: key `vfs.fs.size[/,pused]`, *Numeric (float)*, units `%`, interval `5m`.
5. `Processes`: key `proc.num[]`, *Numeric (unsigned)*, interval `1m`.
6. `Agent version (active)`: *Type* **Zabbix agent (active)**, key `agent.version`, *Type of information* *Text*, interval `1h`. This item is fetched by the agent. It needs the agent to have the correct host name and server address configured; see Troubleshooting if it stays empty.
7. Before saving item 5, click *Test* at the bottom of the item form. In the test window click *Get value* to fetch a live value from the agent (you can test before the item exists). Note the value: it is this container's process count, normally well under 10.
8. Clone the items to the other hosts: in the item list tick all six, click *Copy*, choose *Hosts*, select `zbx-target-b` and `zbx-target-c`, and *Copy*.
9. Open *Monitoring → Latest data*, filter *Host groups* = `Course/Linux targets`, *Apply*. After a few minutes every item has a value. Click a value's *Graph* link to see it plotted.

[↑ Back to TOC](#table-of-contents)

### Part 3: Triggers

On **zbx-target-a** (*Triggers → Create trigger*):

1. Name `Agent on {HOST.NAME} is unreachable`, severity **High**, expression:

   ```text
   nodata(/zbx-target-a/agent.ping,3m)=1
   ```

   Description: `Check the container and network: podman ps; systemctl --user status {HOST.NAME}.service`.

2. Name `Too many processes on {HOST.NAME}`, severity **Warning**, expression:

   ```text
   min(/zbx-target-a/proc.num[],2m)>{$PROC.NUM.MAX}
   ```

   *OK event generation*: **Recovery expression**:

   ```text
   max(/zbx-target-a/proc.num[],2m)<={$PROC.NUM.MAX}-10
   ```

   *Dependencies* tab: *Add*, pick host `zbx-target-a` and the trigger `Agent on {HOST.NAME} is unreachable`.

   There is deliberately no CPU load trigger: the load value is shared by all targets (see the lesson), so one busy container would raise the same problem on all three.

3. Name `Disk / is almost full on {HOST.NAME}`, severity **Average**, expression `max(/zbx-target-a/vfs.fs.size[/,pused],10m)>90`, with the same dependency.
4. Copy the three triggers to `zbx-target-b` and `zbx-target-c` (*Triggers →* tick *→ Copy*). Check that the copied expressions now refer to the new host name.
5. Open *Monitoring → Problems*. With a healthy lab there should be no problems for these hosts.

[↑ Back to TOC](#table-of-contents)

### Part 4: Simulate failures

**Failure 1: agent unreachable.**

1. Stop target a:

   ```bash
   systemctl --user stop zbx-target-a.service
   ```

2. Open *Monitoring → Problems*. After about 3 minutes (the `nodata` window) a High problem *Agent on zbx-target-a is unreachable* appears. The host's ZBX icon in *Data collection → Hosts* turns red after a few failed polls.
3. Click the problem's time to open the event details; note the event ID and the time the problem started.
4. Start it again and watch the recovery:

   ```bash
   systemctl --user start zbx-target-a.service
   ```

   The problem turns green and moves to *Resolved* within a minute or two of the first new value.

**Failure 2: a per-target fault with hysteresis.**

1. Read the baseline of *Processes* for all three targets in *Latest data*. Expect a very small number on each, often just `1` (only the agent runs in the container); it is counted per container.
2. Start 30 idle `sleep` processes inside target-c only. They use no CPU and run in the background in the container:

   ```bash
   podman exec -d zbx-target-c sh -c 'for i in $(seq 30); do sleep 3600 & done; wait'
   podman exec zbx-target-c sh -c 'ls /proc | grep -c "^[0-9]"'
   ```

   The second command is a rough cross-check of what the agent sees.
3. Within about 3 minutes *Processes* on target-c jumps by about 30 while a and b stay at baseline, and a Warning problem *Too many processes on zbx-target-c* appears. Only target-c is affected, because the signal is per container.
4. Now enter the hysteresis band: stop 18 of the 30 sleeps, leaving the count below the limit of 20 but above the recovery line of 10:

   ```bash
   podman exec zbx-target-c sh -c 'for i in $(seq 18); do pkill -n sleep; done'
   ```

   Wait 3 minutes. The problem stays open even though the problem expression is now false. That is the hysteresis working.
5. Stop the rest:

   ```bash
   podman exec zbx-target-c pkill sleep
   ```

   Once the count has been at or below 10 for 2 minutes, the problem resolves. If anything is left over, `systemctl --user restart zbx-target-c.service` returns the container to a clean state.
6. Optional, to see the shared-load effect: run `podman exec zbx-target-c stress-ng --cpu 1 --timeout 300s` (the target-c image includes `stress-ng`). The *CPU load (1 min)* graphs of **all three** targets rise together, which is why load is not used for per-target alerts here.

**Failure 3: dependency.**

1. Stop target-b: `systemctl --user stop zbx-target-b.service`.
2. After 3 minutes only the *unreachable* problem is raised for it; check *Monitoring → Problems* shows one problem for target-b. The process and disk triggers lose their data too. Without fresh values their functions cannot be evaluated, and even if they could, the dependency would hold them back while the parent problem is open. Open *Data collection → Hosts → zbx-target-b → Triggers* and look at the *Depends on* line under each trigger name to see the chain.
3. Start it again: `systemctl --user start zbx-target-b.service`.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Three hosts in group `Course/Linux targets`, each with green ZBX.
- Six items per host, with values in *Latest data*.
- Three triggers per host with readable names.
- Stopping target a produced one High problem after about 3 minutes and a recovery after restart.
- The process trigger fired on target-c only, stayed open inside the hysteresis band, and recovered only after the count dropped to the recovery line.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| ZBX icon red immediately | Hover over the icon for the error | Wrong DNS name or port; confirm `Connect to` is DNS and the name is exact |
| "Connection refused" or timeout | `podman ps` shows the target running? `systemctl --user status zbx-target-a.service` | Start it; confirm it is on network `zbx-net` |
| "Cannot resolve hostname" | The server is in the pod, the targets on `zbx-net` | Check `podman network inspect zbx-net`; restart the pod and targets with `scripts/restart.sh` |
| Item is *Not supported* | Item list shows the error text | Fix the key spelling or the permission; use *Test* |
| Active item has no data | Is the agent's configured host name equal to the *Host name*? `podman exec zbx-target-a env` | Align names exactly; the active checks refresh about every 2 minutes |
| Trigger never fires | *Monitoring → Latest data* has fresh values? Expression shows the right host/key? | Fix the host or key in the expression; check the window length |
| CPU load looks the same on all hosts | Containers share the host kernel's `/proc/loadavg` | Expected; alert on per-container signals such as `proc.num[]` instead |
| Process count did not rise | Did `podman exec -d` start? `podman exec zbx-target-c ps` | Re-run the command; make sure you used target-c |
| Problem will not recover | Recovery expression is stricter than the problem | Stop the remaining `sleep` processes, or restart `zbx-target-c.service` |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- Each target host appears in the frontend with a green ZBX icon.
- At least one item per host has incoming values, including one active item.
- You saw a trigger fire and recover, and you can explain every step in the event details.
- Your trigger names are readable without seeing the expression.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why should trigger names be readable by a human under pressure?
2. When should a value be graphed but not alerted on?
3. What problem does trigger dependency solve?
4. Why is `nodata()` better than `last()=0` for detecting a dead agent?
5. What must match for an active item to work?
6. What does a recovery expression prevent?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Hosts and host groups](https://www.zabbix.com/documentation/8.0/en/manual/config/hosts)
- [Zabbix 8.0: Items](https://www.zabbix.com/documentation/8.0/en/manual/config/items)
- [Zabbix 8.0: Zabbix agent item keys](https://www.zabbix.com/documentation/8.0/en/manual/config/items/itemtypes/zabbix_agent)
- [Zabbix 8.0: Triggers and expressions](https://www.zabbix.com/documentation/8.0/en/manual/config/triggers/expression)
- [Zabbix 8.0: Trigger dependencies](https://www.zabbix.com/documentation/8.0/en/manual/config/triggers/best_practices/dependencies)
- [Zabbix 8.0: Testing items](https://www.zabbix.com/documentation/8.0/en/manual/config/items/item#item-testing)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
