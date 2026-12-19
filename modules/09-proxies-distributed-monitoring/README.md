# Module 09: Proxies and Distributed Monitoring

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Table of Contents

- [Objectives](#objectives)
- [Prerequisites](#prerequisites)
- [Lesson](#lesson)
  - [What a proxy does and does not do](#what-a-proxy-does-and-does-not-do)
  - [When to use a proxy](#when-to-use-a-proxy)
  - [Active and passive proxies](#active-and-passive-proxies)
  - [Proxy groups: load balancing and failover](#proxy-groups-load-balancing-and-failover)
  - [Buffering when the server is away](#buffering-when-the-server-is-away)
  - [Monitoring the proxies themselves](#monitoring-the-proxies-themselves)
  - [Versions and upgrades](#versions-and-upgrades)
- [Lab](#lab)
  - [Part 1: Start the proxies](#part-1-start-the-proxies)
  - [Part 2: Register the proxies](#part-2-register-the-proxies)
  - [Part 3: Create the proxy group](#part-3-create-the-proxy-group)
  - [Part 4: Move zbx-target-b behind the group](#part-4-move-zbx-target-b-behind-the-group)
  - [Part 5: Watch the proxies from the server](#part-5-watch-the-proxies-from-the-server)
  - [Part 6: Failover](#part-6-failover)
  - [Part 7: Offline buffering](#part-7-offline-buffering)
  - [Part 8: Clean up](#part-8-clean-up)
- [Expected Result](#expected-result)
- [Troubleshooting](#troubleshooting)
- [Checkpoint](#checkpoint)
- [Review Questions](#review-questions)
- [Further Reading](#further-reading)

## Objectives

- Explain what a proxy collects, what it never does, and when it is worth running one.
- Choose between active and passive proxy mode.
- Build a proxy group with two proxies in the frontend and through the API.
- Put a host behind the group, then prove failover and offline buffering.
- Monitor proxies with server-side internal items, and know why those items fail on proxy-monitored hosts in 8.0.
- Plan the proxy part of an upgrade to 8.0.

[↑ Back to TOC](#table-of-contents)

## Prerequisites

- [Module 08](../08-discovery-lld-api/README.md) completed. The host `zbx-target-b` exists with a *DNS* interface `zbx-target-b`, port `10050`.
- An API token in `ZBX_TOKEN` (module 08, Prerequisites). All `zapi` calls below use it.
- The proxy lab units are installed by `scripts/install.sh`. The details of the two containers are in [labs/proxy](../../labs/proxy/README.md).

[↑ Back to TOC](#table-of-contents)

## Lesson

### What a proxy does and does not do

A Zabbix proxy collects data for the server. It polls agents, SNMP devices, HTTP endpoints and so on, stores the values in its own small database, and forwards them to the server. It receives its configuration from the server.

A proxy does **not** evaluate triggers, create events, send alerts or run actions. All of that stays on the server. If the server is gone, the proxy keeps collecting, but nobody is told about problems until the server is back.

```mermaid
flowchart LR
    subgraph remote [Remote site]
        A1[zbx-target-b agent]
        A2[Other devices]
        P[zbx-proxy-a<br/>local SQLite buffer]
    end
    subgraph core [Core]
        S[zbx-server<br/>triggers, events, actions]
        DB[(MariaDB)]
        W[zbx-web]
    end
    P -->|polls| A1
    P -->|polls| A2
    P ==>|one TCP connection<br/>port 10051| S
    S --> DB
    W --> DB
```

[↑ Back to TOC](#table-of-contents)

### When to use a proxy

- **Remote sites and branch offices**: one outbound connection from the site instead of opening every agent to the central server.
- **Network segmentation**: a DMZ or customer network the server must not reach directly.
- **Load**: the proxy does the polling; the server only receives the values.
- **Unreliable links**: data is buffered during an outage and sent when the link returns.
- **Many devices**: discovery, SNMP and ICMP checks run close to the targets.

You do not need a proxy for a handful of hosts on the server's own network.

[↑ Back to TOC](#table-of-contents)

### Active and passive proxies

| | Active proxy | Passive proxy |
|---|---|---|
| Who opens the connection | Proxy → server | Server → proxy |
| Configuration | Proxy asks for it (`ProxyConfigFrequency`) | Server pushes it (`ProxyConfigFrequency` on the server) |
| Data | Proxy sends it | Server fetches it (`ProxyDataFrequency`) |
| Firewall | Outbound from the site only | Inbound to the proxy |
| Proxy name | Must equal the proxy's `Hostname` | Server needs the proxy's address |

Active is the usual choice: remote sites rarely allow inbound connections. Passive helps when the proxy sits in a network that must not open outbound connections. Both lab proxies are active.

[↑ Back to TOC](#table-of-contents)

### Proxy groups: load balancing and failover

A **proxy group** (*Administration → Proxy groups*) lets hosts be *monitored by* a group instead of a single proxy. The server spreads the hosts over the online proxies of the group and moves them when one fails.

- **Failover period** (default `1m`, range 10 seconds to 15 minutes): how long a proxy may be silent before its hosts are moved.
- **Minimum number of proxies** (default `1`): below this number the group is *offline*.
- Group states: unknown, offline, recovering, online, degrading.
- Rebalancing: when a proxy comes back, hosts do not move back at once. The server rebalances only if the imbalance is large (at least 10 hosts and a factor of two) and has lasted for ten failover periods. In a small lab you will usually not see it.
- Each proxy in a group needs an **Address for active agents** (`local_address`), so active agents can be told where to send their data.
- Agents doing passive checks must allow **every** proxy of the group in `Server=`. Agents 7.0 or later doing active checks are redirected to the assigned proxy automatically.
- Host redistribution needs the proxies to run the same version as the server.

```mermaid
sequenceDiagram
    participant S as zbx-server
    participant PA as zbx-proxy-a
    participant PB as zbx-proxy-b
    participant T as zbx-target-b
    S->>PA: config: monitor zbx-target-b
    PA->>T: passive checks
    PA->>S: values
    Note over PA: container stopped
    S--xPA: no heartbeat
    Note over S: failover period (1m) passes
    S->>PB: config: monitor zbx-target-b
    PB->>T: passive checks
    PB->>S: values continue
```

In 8.0 a user group's *Proxy access list* can also restrict which proxies and proxy groups its members may pick when they configure hosts.

[↑ Back to TOC](#table-of-contents)

### Buffering when the server is away

Every proxy keeps collected values in its local database:

- `ProxyLocalBuffer` (hours): keep data even after it was sent, for example to resend after a server-side restore. Default `0`.
- `ProxyOfflineBuffer` (hours): keep data that could not be sent. Default `1`. Older data is dropped.

When the server returns, the proxy sends the backlog with the original timestamps. Graphs have no gap, but triggers based on that data fire late. Size the offline buffer for the longest outage you expect, and remember the proxy's disk.

[↑ Back to TOC](#table-of-contents)

### Monitoring the proxies themselves

The server knows when it last heard from each proxy. Internal items expose that:

| Key | Returns |
|---|---|
| `zabbix[proxy,<name>,lastaccess]` | Unix time of the last contact |
| `zabbix[proxy,<name>,delay]` | How late the proxy's data is, in seconds |
| `zabbix[proxy,discovery]` | JSON list of proxies, for LLD |
| `zabbix[proxy group,<name>,state]` | `0` unknown, `1` offline, `2` recovering, `3` online, `4` degrading |
| `zabbix[proxy group,<name>,available]` / `pavailable` | Online proxies as a count / as a percentage |
| `zabbix[proxy group,<name>,proxies]` | JSON list of the group's proxies |

**In 8.0 these items only work on hosts monitored by the server.** Put them on the `Zabbix server` host (or another server-monitored host). On a host monitored by a proxy or a proxy group they become *Not supported* with the message `Can be monitored only by server.`

The `Zabbix server health` template on the `Zabbix server` host already contains `zabbix[proxy,discovery]` and `zabbix[proxy group,discovery]` LLD rules, which create per-proxy and per-group items for you. Build one item by hand first, so you know what the template does.

A typical trigger uses `fuzzytime()`, which is true while a timestamp is close to the current time:

```text
fuzzytime(/Zabbix server/zabbix[proxy,zbx-proxy-a,lastaccess],180)=0
```

[↑ Back to TOC](#table-of-contents)

### Versions and upgrades

- An 8.0 server fully supports 8.0 proxies.
- 7.0, 7.2 and 7.4 proxies are **outdated**: they still send data and run tasks, but they receive no configuration changes. Anything you change for their hosts does not arrive until the proxy is upgraded.
- Proxies older than 7.0 are **unsupported**.
- Proxy group redistribution needs matching versions.

So the upgrade order is: server and frontend first, then every proxy as soon as possible. Plan the proxy upgrades into the same maintenance window. *Administration → Proxies* shows each proxy's version and marks outdated ones.

[↑ Back to TOC](#table-of-contents)

## Lab

UI paths refer to the frontend at <http://127.0.0.1:12200>. Commands run from the repo root with `ZBX_TOKEN` exported.

### Part 1: Start the proxies

```bash
scripts/start.sh --with proxy
systemctl --user is-active zbx-proxy-a.service zbx-proxy-b.service
podman logs zbx-proxy-a 2>&1 | tail -n 5
```

Expected: `active` twice. Until the proxies are registered, the log repeats `cannot send proxy data to server at "zbx-server": proxy "zbx-proxy-a" not found`. That is normal.

Both proxies use SQLite inside their container, `ZBX_PROXYMODE=0` (active), `ZBX_PROXYCONFIGFREQUENCY=10` (new configuration every 10 seconds, so classroom changes show up quickly) and `ZBX_PROXYOFFLINEBUFFER=1`.

[↑ Back to TOC](#table-of-contents)

### Part 2: Register the proxies

1. *Administration → Proxies → Create proxy*:
   - *Proxy name* `zbx-proxy-a`. It must match the container's `ZBX_HOSTNAME` exactly.
   - *Proxy mode* **Active**.
   - Click *Add*.
2. Create `zbx-proxy-b` the same way.
3. Refresh the list after about 10 seconds.

Expected: both proxies show *State* **Online** and *Version* `8.0.0`. The proxy log shows `received configuration data from server at "zbx-server"`.

Through the API, register `zbx-proxy-b` like this:

```bash
scripts/toolbox.sh zapi proxy.create '{"name":"zbx-proxy-b","operating_mode":0}'
scripts/toolbox.sh zapi proxy.get '{"output":["proxyid","name","state","version","lastaccess"]}'
```

`operating_mode` `0` is active, `1` passive. In `proxy.get`, `state` `2` is online and `1` offline.

[↑ Back to TOC](#table-of-contents)

### Part 3: Create the proxy group

In the frontend:

1. *Administration → Proxy groups → Create proxy group*: *Name* `Lab proxies`, *Failover period* `1m`, *Minimum number of proxies* `1`. Click *Add*.
2. *Administration → Proxies → zbx-proxy-a*: *Proxy group* `Lab proxies`, *Address for active agents* `zbx-proxy-a`, port `10051`. Click *Update*.
3. Do the same for `zbx-proxy-b` with address `zbx-proxy-b`.

Or with the API. `proxygroup.create` takes no list of proxies; membership is set on each proxy with `proxy.update`:

```bash
scripts/toolbox.sh zapi proxygroup.create '{"name":"Lab proxies","failover_delay":"1m","min_online":"1"}'
scripts/toolbox.sh zapi proxy.update '{"proxyid":"<id of zbx-proxy-a>","proxy_groupid":"<proxy_groupid>","local_address":"zbx-proxy-a","local_port":"10051"}'
scripts/toolbox.sh zapi proxy.update '{"proxyid":"<id of zbx-proxy-b>","proxy_groupid":"<proxy_groupid>","local_address":"zbx-proxy-b","local_port":"10051"}'
scripts/toolbox.sh zapi proxygroup.get '{"output":["name","state"],"selectProxies":["name"]}'
```

Expected: `{"name":"Lab proxies","state":"3","proxies":[{"name":"zbx-proxy-a"},{"name":"zbx-proxy-b"}]}`. State `3` is online.

`local_address` is tied to group membership. A proxy in a group must have one (`cannot be empty`), and a proxy outside a group must not (`value must be empty`). Taking a proxy out of the group clears it, so set it again when the proxy rejoins.

[↑ Back to TOC](#table-of-contents)

### Part 4: Move zbx-target-b behind the group

1. *Data collection → Hosts → zbx-target-b*: *Monitored by* **Proxy group**, select `Lab proxies`. Leave the interface as it is: *DNS* `zbx-target-b`, port `10050`. Click *Update*.
2. The targets accept passive checks from the whole `10.89.120.0/24` lab subnet, so either proxy may poll them. In production you list every proxy of the group in the agent's `Server=`.

The same through the API. `monitored_by` is `0` server, `1` proxy, `2` proxy group:

```bash
scripts/toolbox.sh zapi host.get '{"filter":{"host":["zbx-target-b"]},"output":["hostid"]}'
scripts/toolbox.sh zapi host.update '{"hostid":"<hostid>","monitored_by":2,"proxy_groupid":"<proxy_groupid>"}'
```

3. After about a minute:

   ```bash
   scripts/toolbox.sh zapi host.get '{"filter":{"host":["zbx-target-b"]},"output":["host","monitored_by","proxy_groupid","assigned_proxyid"]}'
   ```

   Expected: `"monitored_by":"2"` and an `assigned_proxyid` that is one of your two proxies. In the frontend the host list shows the proxy group and the assigned proxy next to the host name, and *Monitoring → Latest data* has fresh values for `zbx-target-b`.

[↑ Back to TOC](#table-of-contents)

### Part 5: Watch the proxies from the server

1. *Data collection → Hosts → Zabbix server → Items → Create item*:
   - *Name* `Proxy zbx-proxy-a last seen`, *Type* **Zabbix internal**, *Key* `zabbix[proxy,zbx-proxy-a,lastaccess]`, *Type of information* **Numeric (unsigned)**, *Units* `unixtime`, *Update interval* `1m`. Click *Add*.
2. Add a second item: *Name* `Proxy group Lab proxies state`, *Key* `zabbix[proxy group,Lab proxies,state]`, *Numeric (unsigned)*, `1m`.
3. Add a trigger on `Zabbix server`: *Name* `Proxy zbx-proxy-a has not been seen for 3 minutes`, *Severity* **Average**, *Expression* `fuzzytime(/Zabbix server/zabbix[proxy,zbx-proxy-a,lastaccess],180)=0`.
4. Now the mistake to avoid. Add the same `lastaccess` item to `zbx-target-b` (monitored by the proxy group). After a minute, its *Info* icon shows **Not supported**: `Can be monitored only by server.` Delete that item.
5. Check the values:

   ```bash
   scripts/toolbox.sh zapi item.get '{"host":"Zabbix server","search":{"key_":"zabbix[proxy"},"output":["key_","lastvalue","state","error"]}'
   ```

   Expected: `lastaccess` is a recent Unix time and the group `state` is `3`. The two `discovery` rules from the server health template appear too.

[↑ Back to TOC](#table-of-contents)

### Part 6: Failover

1. Note the assigned proxy:

   ```bash
   scripts/toolbox.sh zapi host.get '{"filter":{"host":["zbx-target-b"]},"output":["assigned_proxyid"]}'
   ```

2. Stop that proxy. If `assigned_proxyid` belongs to `zbx-proxy-b`, stop `zbx-proxy-b` instead:

   ```bash
   systemctl --user stop zbx-proxy-a.service
   ```

3. Repeat the `host.get` from step 1 every 15 seconds. After the failover period, `assigned_proxyid` changes to the other proxy. In the reference runs it took 75 seconds and 150 seconds. Expect 1 to 3 minutes.
4. Meanwhile:
   - *Administration → Proxies* shows the stopped proxy as **Offline**.
   - The group stays **Online** (`state` `3`), because one online proxy meets *Minimum number of proxies* `1`.
   - *Monitoring → Latest data* for `zbx-target-b` keeps getting values from the surviving proxy.
   - Your Part 5 trigger fires 3 minutes after the stop.
5. Start the proxy again:

   ```bash
   systemctl --user start zbx-proxy-a.service
   ```

   It returns to **Online**. The host stays where it is. Rebalancing only happens for large imbalances, so in a two-proxy, one-host lab nothing moves back.

[↑ Back to TOC](#table-of-contents)

### Part 7: Offline buffering

1. Note the time (`date '+%F %T'`), then stop the server:

   ```bash
   systemctl --user stop zbx-server.service
   ```

2. Wait two minutes. The proxy keeps polling:

   ```bash
   podman logs --since 2m zbx-proxy-b 2>&1 | tail -n 5
   ```

   Expected: repeated `Unable to connect to [zbx-server]:10051` messages. Use the proxy that monitors `zbx-target-b`.

3. Start the server again:

   ```bash
   systemctl --user start zbx-server.service
   ```

   The proxy log shows `Connection restored.` and then `received configuration data from server at "zbx-server"`.
4. Open *Monitoring → Latest data*, filter on `zbx-target-b`, and click *History* for *Agent ping*. There are values with timestamps from inside the outage, with no gap. They arrived late, with their original times.

In the reference run, a 120-second server outage left no gap in the history of `zbx-target-b`.

[↑ Back to TOC](#table-of-contents)

### Part 8: Clean up

The later modules do not need the proxies. To return to the plain core lab:

1. Set `zbx-target-b` back to *Monitored by* **Server**:

   ```bash
   scripts/toolbox.sh zapi host.update '{"hostid":"<hostid>","monitored_by":0}'
   ```

2. Delete the proxy items and trigger on `Zabbix server`, then the proxies and the group in *Administration*.
3. Stop the proxy containers:

   ```bash
   systemctl --user stop zbx-proxy-a.service zbx-proxy-b.service
   ```

`scripts/stop.sh` and `scripts/uninstall.sh` also handle the proxy units. The proxies keep their SQLite data inside the container, so a recreated proxy starts empty and pulls its configuration again.

[↑ Back to TOC](#table-of-contents)

## Expected Result

- Two active proxies, both **Online** with version `8.0.0`, members of `Lab proxies`.
- `zbx-target-b` monitored by the group, with an assigned proxy and current data.
- Server-side items for the proxy's last access and the group's state, plus a `fuzzytime()` trigger. The same item on `zbx-target-b` is *Not supported*.
- After stopping the assigned proxy, the host moved to the other proxy within a few minutes, with no gap in its data.
- After a two-minute server outage, the proxy delivered the buffered values with their original timestamps.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| Proxy log: `proxy "zbx-proxy-a" not found` | *Administration → Proxies* | The proxy name must equal `ZBX_HOSTNAME` (`zbx-proxy-a` / `zbx-proxy-b`), mode *Active*. |
| Proxy stays *Offline* | `podman logs zbx-proxy-a` | Is the core pod running? `systemctl --user is-active zbx-core-pod.service`. |
| `local_address ... cannot be empty` | `proxy.update` parameters | A proxy in a group needs `local_address` and `local_port`. |
| `local_address ... value must be empty` | `proxy.create` without a group | Leave `local_address` out unless `proxy_groupid` is set. |
| Host unavailable behind the group | Poller errors in the proxy log | The agent must allow every proxy (`Server=`); the interface must be DNS `zbx-target-b`. |
| `assigned_proxyid` stays `0` | Group state | At least *Minimum number of proxies* must be online; wait one configuration cycle. |
| No failover after several minutes | Failover period; other proxy online? | Failover needs a second online proxy of the **same version** as the server. |
| `zabbix[proxy,...]` item *Not supported* | Which host is it on? | In 8.0 these items must be on a server-monitored host. |
| Proxy shows *Outdated* | Proxy version | Upgrade the proxy; outdated proxies get no configuration changes. |
| Gap in data after a server outage | Outage length vs `ProxyOfflineBuffer` | Data older than the offline buffer is dropped. Raise it for longer outages. |

[↑ Back to TOC](#table-of-contents)

## Checkpoint

- You can explain why triggers still need the server when hosts are monitored by a proxy.
- You can set up a proxy group from scratch, in the frontend or through the API, including `local_address`.
- You saw a host fail over and know roughly how long it takes with a `1m` failover period.
- You know where proxy health items must live in 8.0, and what to upgrade first when moving to 8.0.

[↑ Back to TOC](#table-of-contents)

## Review Questions

1. Name three things a proxy never does.
2. When would you choose a passive proxy over an active one?
3. What do *Failover period* and *Minimum number of proxies* control?
4. Why must a passively polled agent list every proxy of its group in `Server=`?
5. What happens to values collected during a server outage that lasts longer than `ProxyOfflineBuffer`?
6. Why does `zabbix[proxy,zbx-proxy-a,lastaccess]` fail on `zbx-target-b` but work on `Zabbix server`?
7. After upgrading the server to 8.0, what can a 7.4 proxy still do, and what can it not?

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Zabbix 8.0: Proxies](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy)
- [Zabbix 8.0: Proxy load balancing and high availability](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy/ha)
- [Zabbix 8.0: Distributed monitoring](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy/distributed_monitoring)
- [Zabbix 8.0: Proxy configuration synchronisation](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy/sync)
- [Zabbix 8.0: Administration → Proxies](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/administration/proxies)
- [Zabbix 8.0: Administration → Proxy groups](https://www.zabbix.com/documentation/8.0/en/manual/web_interface/frontend_sections/administration/proxy_groups)
- [Zabbix 8.0: Internal items](https://www.zabbix.com/documentation/8.0/en/manual/config/items/itemtypes/internal)
- [Zabbix 8.0: Proxy API](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/proxy)
- [Zabbix 8.0: Proxy group API](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/proxygroup)
- [Zabbix 8.0: Version compatibility](https://www.zabbix.com/documentation/8.0/en/manual/appendix/compatibility)
- [Lab: proxy containers](../../labs/proxy/README.md)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
