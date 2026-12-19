# Proxy Lab

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](../../LICENSE)
[![Zabbix 8.0 LTS](https://img.shields.io/badge/Zabbix-8.0%20LTS-d40000.svg)](https://www.zabbix.com/documentation/8.0/en/manual)
[![MariaDB 11.8 LTS](https://img.shields.io/badge/MariaDB-11.8%20LTS-003545.svg)](https://mariadb.org/)
[![Podman Quadlet](https://img.shields.io/badge/Podman-Quadlet-892CA0.svg)](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

Two active Zabbix 8.0 proxies (`zbx-proxy-a`, `zbx-proxy-b`) for module 09. They join `zbx-net`, connect to the server as `zbx-server:10051` and form a proxy group, so you can watch a host fail over from one proxy to the other and see a proxy buffer data while the server is down.

## Table of Contents

- [Topology](#topology)
- [Start the Proxies](#start-the-proxies)
- [Register the Proxies](#register-the-proxies)
- [Create the Proxy Group](#create-the-proxy-group)
- [Move a Target Behind the Group](#move-a-target-behind-the-group)
- [Failover Exercise](#failover-exercise)
- [Buffering Exercise](#buffering-exercise)
- [Clean Up](#clean-up)
- [Troubleshooting](#troubleshooting)
- [Further Reading](#further-reading)

## Topology

```mermaid
flowchart LR
  subgraph net["zbx-net 10.89.120.0/24"]
    server["zbx-server :10051 (pod zbx-core)"]
    subgraph group["Proxy group: Lab proxies"]
      pa["zbx-proxy-a (active, SQLite)"]
      pb["zbx-proxy-b (active, SQLite)"]
    end
    tb["zbx-target-b :10050"]
  end
  pa -- "config + data" --> server
  pb -- "config + data" --> server
  pa -. "passive checks (assigned proxy)" .-> tb
  pb -. "takes over on failover" .-> tb
```

| Unit | Container | Key settings |
|---|---|---|
| `labs/proxy/quadlet/zbx-proxy-a.container` | `zbx-proxy-a` | `ZBX_PROXYMODE=0` (active), `ZBX_HOSTNAME=zbx-proxy-a`, `ZBX_SERVER_HOST=zbx-server` |
| `labs/proxy/quadlet/zbx-proxy-b.container` | `zbx-proxy-b` | same, `ZBX_HOSTNAME=zbx-proxy-b` |

Both use `ZBX_PROXYCONFIGFREQUENCY=10` (configuration every 10 seconds, so changes arrive quickly in class) and `ZBX_PROXYOFFLINEBUFFER=1` (keep one hour of data when the server is away). The proxy database is SQLite inside the container, so it is recreated whenever the container is.

[↑ Back to TOC](#table-of-contents)

## Start the Proxies

The core lab must be installed (`scripts/install.sh` also installs these units). Then:

```bash
scripts/start.sh --with proxy
podman logs zbx-proxy-a | tail -n 5
```

Until you register them, the proxy logs say the server does not know the proxy. That is expected.

[↑ Back to TOC](#table-of-contents)

## Register the Proxies

In *Administration → Proxies → Create proxy*, for each proxy:

| Field | Value |
|---|---|
| Proxy name | `zbx-proxy-a` (then `zbx-proxy-b`), must equal `ZBX_HOSTNAME` |
| Proxy mode | **Active** |

Within about 10 seconds both show **Online** with version `8.0.0` in the proxy list.

The same with the API:

```bash
scripts/toolbox.sh zapi proxy.create '{"name":"zbx-proxy-a","operating_mode":0}'
scripts/toolbox.sh zapi proxy.create '{"name":"zbx-proxy-b","operating_mode":0}'
scripts/toolbox.sh zapi proxy.get '{"output":["name","state","version","lastaccess"]}'
```

`state` `2` means online, `1` offline.

[↑ Back to TOC](#table-of-contents)

## Create the Proxy Group

1. *Administration → Proxy groups → Create proxy group*: name `Lab proxies`, *Failover period* `1m`, *Minimum number of proxies* `1`.
2. Open each proxy, set *Proxy group* to `Lab proxies` and *Address for active agents* to its own name (`zbx-proxy-a` / `zbx-proxy-b`), port `10051`.

With the API (use the IDs returned by the previous calls):

```bash
scripts/toolbox.sh zapi proxygroup.create '{"name":"Lab proxies","failover_delay":"1m","min_online":"1"}'
scripts/toolbox.sh zapi proxy.update '{"proxyid":"1","proxy_groupid":"1","local_address":"zbx-proxy-a","local_port":"10051"}'
scripts/toolbox.sh zapi proxy.update '{"proxyid":"2","proxy_groupid":"1","local_address":"zbx-proxy-b","local_port":"10051"}'
```

Proxies are attached to a group through `proxy.update`; `proxygroup.create` does not take a proxy list.

[↑ Back to TOC](#table-of-contents)

## Move a Target Behind the Group

Create (or edit) the host `zbx-target-b` and set *Monitored by* to **Proxy group** `Lab proxies`. The interface stays *DNS* `zbx-target-b`, port `10050`. The targets accept passive checks from the whole `10.89.120.0/24` subnet, so either proxy can poll them.

```bash
scripts/toolbox.sh zapi host.create '{
  "host": "zbx-target-b",
  "groups": [{"groupid": "2"}],
  "monitored_by": 2,
  "proxy_groupid": "1",
  "interfaces": [{"type": 1, "main": 1, "useip": 0, "ip": "", "dns": "zbx-target-b", "port": "10050"}],
  "templates": [{"templateid": "10001"}]
}'
scripts/toolbox.sh zapi host.get '{"filter":{"host":"zbx-target-b"},"output":["host","assigned_proxyid"]}'
```

`monitored_by` is `0` for the server, `1` for a single proxy and `2` for a proxy group. After about a minute `assigned_proxyid` shows which proxy got the host, and *Monitoring → Latest data* has fresh values.

[↑ Back to TOC](#table-of-contents)

## Failover Exercise

1. Note the assigned proxy (say `zbx-proxy-a`, proxy ID `1`).
2. Stop it:

   ```bash
   systemctl --user stop zbx-proxy-a
   ```

3. Watch *Administration → Proxies*: the proxy goes **Offline** after its heartbeat is missed. After the failover period (`1m`) the host is reassigned:

   ```bash
   scripts/toolbox.sh zapi host.get '{"filter":{"host":"zbx-target-b"},"output":["assigned_proxyid"]}'
   ```

   In the reference run, two and a half minutes after the stop, `assigned_proxyid` had changed from `1` to `2` and `agent.ping` values were still arriving.
4. Start the proxy again with `systemctl --user start zbx-proxy-a`. The group rebalances hosts over time; hosts do not jump back at once.

[↑ Back to TOC](#table-of-contents)

## Buffering Exercise

1. Note the time, then stop the server: `systemctl --user stop zbx-server`.
2. Wait two minutes. `podman logs zbx-proxy-b` shows the proxy cannot reach the server; it keeps collecting.
3. Start the server: `systemctl --user start zbx-server`. The proxy log shows `Connection restored.`
4. In *Monitoring → Latest data → History* for `zbx-target-b` / `Zabbix agent ping`, the values collected while the server was down are there with their original timestamps.

In the reference run, a 120-second server outage left no gap: values stamped during the outage were delivered after the restart.

[↑ Back to TOC](#table-of-contents)

## Clean Up

```bash
systemctl --user stop zbx-proxy-a zbx-proxy-b
```

Delete the hosts, proxies and the group in the frontend if you want to return to the plain core lab. `scripts/stop.sh` and `scripts/uninstall.sh` also handle the proxies.

[↑ Back to TOC](#table-of-contents)

## Troubleshooting

| Symptom | Fix |
|---|---|
| Proxy log: "proxy ... not found" | Proxy name in the frontend must equal `zbx-proxy-a` / `zbx-proxy-b` exactly, mode Active. |
| Proxy stays offline | `podman exec zbx-proxy-a nc -zv zbx-server 10051` must succeed; is the core pod running? |
| Host unavailable behind the proxy | Interface must be DNS `zbx-target-b`; check `podman logs zbx-proxy-a` for the poller error. |
| Active checks of the host fail after the move | The server redirects the agent to the assigned proxy; give it one refresh period (10 s in this lab). |

[↑ Back to TOC](#table-of-contents)

## Further Reading

- [Proxies](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy)
- [Proxy load balancing and high availability](https://www.zabbix.com/documentation/8.0/en/manual/concepts/proxy/ha)
- [Proxy API](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/proxy)
- [Proxy group API](https://www.zabbix.com/documentation/8.0/en/manual/api/reference/proxygroup)

[↑ Back to TOC](#table-of-contents)

---

© 2026 UncleJS — Licensed under [AGPL-3.0-or-later](https://www.gnu.org/licenses/agpl-3.0.txt)
