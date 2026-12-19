# Module 02: Zabbix Architecture

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [The components](#the-components)
  - [Passive versus active checks](#passive-versus-active-checks)
  - [Server processes](#server-processes)
  - [Data flow: item to action](#data-flow-item-to-action)
  - [How the lab maps onto it](#how-the-lab-maps-onto-it)
  - [New in 8.0, conceptually](#new-in-80-conceptually)
- [Lab](#lab)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Name every Zabbix component and what it is responsible for.
- Explain passive versus active checks and when each is the right choice.
- Trace a value from collection to notification and say which process handles each step.
- Map the lab containers onto the architecture.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 01](../01-monitoring-fundamentals/README.md) completed.
- The lab need not be running yet; the lab section here can be done on paper, or after module 03.

[↑ Back to TOC](#table-of-contents)

## Lesson

### The components

| Component | Role |
|---|---|
| **Zabbix server** | The brain: schedules checks, receives data, evaluates triggers, creates events, runs actions. Listens on 10051. |
| **Database** | Stores configuration, history, trends and events. MariaDB/MySQL or PostgreSQL. Oracle support was removed in 7.2. |
| **Frontend** | PHP web UI and API. Talks to the database directly for most reads and to the server for a few operations. |
| **Agent / Agent 2** | Software on a monitored host. Agent 2 (Go) is the modern one with plugins and its own concurrency. Listens on 10050 for passive checks. |
| **Proxy** | Collects data near remote hosts and forwards it to the server. Covered in module 09. |
| **Java gateway** | Lets the server monitor JMX endpoints (optional). |
| **Web service** | Renders scheduled PDF reports (optional). |

The server never needs to log into your hosts. Data arrives either because the server asks (passive/simple/SNMP checks) or because the agent sends it (active, traps, HTTP push).

[↑ Back to TOC](#table-of-contents)

### Passive versus active checks

```mermaid
sequenceDiagram
    participant S as Zabbix server
    participant A as Agent
    Note over S,A: Passive check (server initiates)
    S->>A: connect :10050, "system.cpu.load[all,avg1]"
    A-->>S: value
    Note over S,A: Active check (agent initiates)
    A->>S: connect :10051, "give me my active checks" (host name)
    S-->>A: item list + intervals
    loop each interval
        A->>S: send collected values
    end
```

- **Passive**: simple, easy to test (`zabbix_get`), good when the server can reach every host. Needs an inbound firewall rule to the host.
- **Active**: the agent opens the connection, so it works through NAT and strict inbound firewalls, buffers values when the server is unreachable, and scales better because the server does not poll. It identifies itself by **host name**, which must match the *Host name* of the host in the frontend exactly.

Many production setups use both: passive for "is the agent alive" and active for bulk data and log files.

[↑ Back to TOC](#table-of-contents)

### Server processes

The server is one binary forking many specialised processes. Knowing their names makes the internal metrics and logs readable.

| Process | Job |
|---|---|
| Configuration syncer | Keeps configuration cached in memory |
| Pollers (agent pollers, HTTP agent pollers, SNMP pollers, plain pollers, unreachable pollers) | Server-initiated checks. Since 7.0, passive agent, HTTP agent and SNMP checks run in asynchronous pollers that keep many checks in flight at once |
| Trappers | Receive pushed data: active agents, `zabbix_sender`, proxies |
| Preprocessing manager and workers | Apply preprocessing steps (regex, JSONPath, delta) |
| History syncers | Write values to the database (and cache) and recalculate the triggers that use them |
| Timer | Starts and ends maintenance periods |
| CEP manager and workers | Complex event processing rules (new in 8.0) |
| Escalator | Runs action escalation steps and recoveries |
| Alert manager and alerters | Queue and send messages (email, webhook, script) through media types |
| Housekeeper | Deletes history and events past their retention |

If a graph of *Utilization of ... processes* shows a type near 100%, that is the bottleneck: add more of that process or reduce the load. Module 10 covers this tuning.

[↑ Back to TOC](#table-of-contents)

### Data flow: item to action

```mermaid
flowchart LR
    I[Item collected] --> PP[Preprocessing]
    PP --> HS[History syncer]
    HS --> H[(History / trends)]
    HS --> TR{Trigger evaluates}
    TR -- state change --> EV[Event]
    EV --> PR[Problem shown in UI]
    EV --> AC{Action conditions match?}
    AC -- yes --> OP[Operations: escalator]
    OP --> AL[Alerter: media type]
    AL --> NOTE[Message or webhook]
```

Each box is a place where the data can be lost or filtered, which gives you a debugging order: was the item collected (Latest data)? Did preprocessing keep it? Did the trigger evaluate (trigger status, expression)? Did the event match an action's conditions? Did the media type send it (Action log)?

[↑ Back to TOC](#table-of-contents)

### How the lab maps onto it

| Architecture piece | Lab container |
|---|---|
| Database | `zbx-mariadb` (in pod, never published) |
| Server | `zbx-server` |
| Frontend | `zbx-web` (http://127.0.0.1:12200) |
| Local agent for the server's own host | `zbx-agent` |
| Monitored servers | `zbx-target-a`, `zbx-target-b`, `zbx-target-c` (agent 2, on `zbx-net`) |
| Notification receiver | `zbx-webhook-sink` (http://127.0.0.1:12209/) |
| Proxy (module 09) | `zbx-proxy-a`, `zbx-proxy-b` |
| Java gateway (optional) | `zbx-java-gateway` |

The pod gives the server, frontend, database and sink a shared network namespace, which is why the server can call the sink on `127.0.0.1:8090`. The targets sit outside the pod on `zbx-net` and are reached by DNS name.

[↑ Back to TOC](#table-of-contents)

### New in 8.0, conceptually

These are named here so you recognise them; none are required for modules 00–06.

- **ClickHouse history backend**: history can be stored in ClickHouse instead of the SQL database, useful at very high volume.
- **APM / OpenTelemetry**: Zabbix can receive OpenTelemetry (OTLP) traces and metrics, via proxies, into ClickHouse.
- **MCP server**: a Model Context Protocol server lets AI agents query Zabbix through the API in a controlled way.
- Other 8.0 items appear where relevant: dashboard export/import, a Scatter plot widget, complex event processing and a mobile adapter.

See the [What's new in 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800) page for the full list.

[↑ Back to TOC](#table-of-contents)

## Lab

1. On paper, redraw the data-flow diagram and annotate each arrow with the server process that handles it.
2. Decide for each of these whether you would use passive or active, and why:
   - a database server behind a NAT where only outbound traffic is allowed,
   - a lab VM you want to debug with `zabbix_get`,
   - a laptop that is often offline.
3. (After module 03) list the lab's containers and match each to a row of the mapping table:

   ```bash
   podman ps --pod --format 'table {{.Names}}\t{{.PodName}}\t{{.Status}}'
   ```

4. (After module 03) check which ports the pod publishes. Only 12200, 12202 and 12209 should appear:

   ```bash
   podman port --all
   ```

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Your annotated diagram names trappers, preprocessing, history syncers, escalator and alerter in the right order.
- Your passive/active choices: NAT host → active; debug VM → passive; offline laptop → active (it buffers).
- The lab listing shows the database inside the pod and no `3306` port mapping.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Active agent never gets items | Host name in agent config vs frontend | Make them identical, including case |
| Passive check times out | Firewall/network to port 10050 | Open the path, or switch the item to active |
| Values arrive but triggers never fire | Trigger expression and host/item key spelling | Check the expression in the trigger form; module 04 |
| A process type is at 100% busy | *Monitoring → Latest data* for host *Zabbix server*, items named *Utilization of ...* (`zabbix[process,<type>,avg,busy]`) | Raise the matching `Start*` parameter (module 10) |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can name the component responsible for each step from item to notification.
- You can explain why active checks need a matching host name.
- You can map every lab container to an architecture role.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Why does this lab separate the pod from the target containers?
2. What breaks if the active agent's host name differs from the frontend host name?
3. Which process writes history to the database, and which sends alerts?
4. When would you choose a proxy rather than just active agents?
5. Which 8.0 feature would you consider for very high history volume?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Definitions and architecture](https://www.zabbix.com/documentation/8.0/en/manual/introduction/about)
- [Zabbix 8.0: Agent (passive and active checks)](https://www.zabbix.com/documentation/8.0/en/manual/concepts/agent)
- [Zabbix 8.0: Server and its processes](https://www.zabbix.com/documentation/8.0/en/manual/concepts/server)
- [What's new in Zabbix 8.0](https://www.zabbix.com/documentation/8.0/en/manual/introduction/whatsnew800)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
